"""Catálogo público, búsqueda con IA y contacto por WhatsApp."""
from typing import Optional
from urllib.parse import quote

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel

from .. import ia, sb
from ..config import GEMINI_API_KEY

r = APIRouter(prefix="/api", tags=["Catálogo y búsqueda"])


class Busqueda(BaseModel):
    q: str = ""
    precio_min: Optional[int] = None
    precio_max: Optional[int] = None
    categoria: Optional[str] = None
    ocasion: Optional[str] = None
    tipo: Optional[str] = None
    solo_disponibles: bool = False
    limite: int = 24


class BusquedaFoto(BaseModel):
    imagen: str                      # data URL o base64 (JPEG, PNG o WebP, máximo ~2 MB)
    texto: str = ""                  # lo que el cliente quiera agregar: "pero en azul", "para 20 personas"


class Armador(BaseModel):
    presupuesto: int
    ocasion: Optional[str] = None
    para: Optional[str] = None
    gustos: str = ""
    semilla: int = 0                 # para pedir "otras ideas" con el mismo presupuesto


class Contacto(BaseModel):
    producto_id: Optional[str] = None
    emprendimiento_id: Optional[str] = None
    cantidad: int = 1
    origen: str = "perfil"
    nota: Optional[str] = None


@r.get("/salud", tags=["Sistema"], summary="Estado del servicio")
async def salud():
    estado_gemini = "activo" if ia.gemini_disponible() else ("sin cupo por hoy" if GEMINI_API_KEY else "sin clave")
    return {"ok": True, "servicio": "impulsa", "ia": "gemini" if ia.gemini_disponible() else "local",
            "busqueda_semantica": "gte-small (Supabase)", "gemini": estado_gemini, "modelo": ia.GEMINI_MODEL,
            "gemini_ultimo_error": ia.gemini_ultimo_error}


@r.get("/salud/gemini", summary="Prueba una consulta corta a Gemini (diagnóstico)")
async def salud_gemini(modelos: bool = False):
    if modelos:
        return {"modelos": await ia.modelos_gemini()}
    t = await ia._gemini("Responde solo con la palabra: listo", max_tokens=20)
    return {"respuesta": t, "error": ia.gemini_ultimo_error, "modelos_en_orden": ia._MODELOS}


@r.get("/inicio", summary="Datos de la página principal")
async def inicio(token: Optional[str] = Depends(sb.token_opcional)):
    return await sb.rpc("inicio_publico", token)


@r.get("/categorias", summary="Categorías")
async def categorias():
    return await sb.leer("categorias", order="orden")


@r.post("/buscar", summary="Búsqueda en lenguaje natural con IA")
async def buscar(d: Busqueda, token: Optional[str] = Depends(sb.token_opcional)):
    return await _buscar(d, token)


async def _buscar(d: Busqueda, token: Optional[str], f: Optional[dict] = None, registrar: Optional[str] = None):
    consulta = d.q.strip()[:200]
    if f is None:
        f = await ia.interpretar(consulta) if consulta else {"palabras": "", "precio_min": None, "precio_max": None,
                                                               "ocasion": None, "para": None, "solo_disponibles": False,
                                                               "motor": "local"}
    # Los filtros que el cliente mueve a mano mandan sobre lo que interpretó la IA.
    if d.precio_min is not None:
        f["precio_min"] = d.precio_min
    if d.precio_max is not None:
        f["precio_max"] = d.precio_max
    if d.ocasion:
        f["ocasion"] = d.ocasion
    f["solo_disponibles"] = bool(d.solo_disponibles or f.get("solo_disponibles"))

    async def consulta_bd(palabras: str, precio_max):
        return await sb.rpc("buscar_productos", token, p_q=palabras, p_precio_min=f["precio_min"], p_precio_max=precio_max,
                            p_categoria=d.categoria, p_ocasion=f["ocasion"], p_tipo=d.tipo,
                            p_solo_disponibles=f["solo_disponibles"], p_limite=150) or []

    resultados = await consulta_bd(f["palabras"], f["precio_max"])
    ampliada, sin_exacto, mensaje = False, False, None
    if f["palabras"]:
        # Lo que el cliente escribió con sus palabras (Gemini agrega sinónimos y eso no debe contar).
        nucleo = ia.interpretar_local(consulta)["palabras"] if consulta else f["palabras"]
        # La búsqueda por palabras trae coincidencias sueltas ("pan" en "pantalla", "esmaltado" en una taza).
        resultados = ia.filtrar_relevantes(resultados, nucleo, f["palabras"])
        # Si con las palabras exactas sale poco, se busca también con sus equivalentes
        # ("osito" encuentra "peluche", "chaqueta" encuentra "saco"), después de lo exacto.
        ampliadas = ia.ampliar_consulta(f["palabras"])
        if len(resultados) < 12 and ampliadas != f["palabras"]:
            vistos = {p["id"] for p in resultados}
            extra = ia.filtrar_relevantes(await consulta_bd(ampliadas, f["precio_max"]), nucleo, f["palabras"])
            resultados += [p for p in extra if p["id"] not in vistos]
        # Búsqueda por significado: entiende sinónimos y encuentra lo más parecido aunque no coincidan las palabras.
        vec = await ia.vector(f["palabras"])
        semantica = []
        if vec:
            try:
                semantica = await sb.rpc("buscar_semantico", token, p_vector=str(vec), p_precio_min=f["precio_min"],
                                         p_precio_max=f["precio_max"], p_categoria=d.categoria, p_ocasion=f["ocasion"],
                                         p_tipo=d.tipo, p_solo_disponibles=f["solo_disponibles"], p_limite=12) or []
            except HTTPException:
                semantica = []
        faltan = ia.terminos_faltantes(nucleo, resultados)
        significativas = [w for w in ia.terminos_faltantes(nucleo, [{"nombre": ""}])] or nucleo.split()
        if resultados and faltan and len(faltan) >= len(significativas):
            # Ninguna palabra importante aparece: lo encontrado por palabras es ruido.
            resultados = []
        # Para el aviso se usa la frase del cliente tal cual si es corta ("alquiler de vestidos de gala").
        frase = consulta.strip().rstrip("?.!").lower()
        termino = frase if len(frase) <= 40 else (nucleo if len(nucleo) <= 40 else "eso")
        if resultados and faltan:
            # Coincide solo en parte: la IA elige entre lo encontrado y lo parecido, y avisa qué no hay.
            sin_exacto = True
            candidatos = resultados + [p for p in semantica if p["id"] not in {x["id"] for x in resultados}]
            g = await ia.elegir_parecidos_gemini(consulta, termino, candidatos)
            if g and g[0]:
                resultados, mensaje = g
                f["motor"] = "gemini"
            else:
                mensaje = (f"Aún nadie vende {termino} dentro de Impulsa. Lo más cercano es {resultados[0]['nombre']} "
                           f"de {resultados[0]['emprendimiento']} ({ia.pesos(resultados[0]['precio'])}).")
        elif resultados:
            cat = resultados[0].get("categoria_id")
            vistos = {p["id"] for p in resultados}
            resultados += [p for p in semantica if p["id"] not in vistos and p["similitud"] >= ia.SIM_EXTRA
                           and p.get("categoria_id") == cat]
        elif semantica:
            sin_exacto = True
            g = await ia.elegir_parecidos_gemini(consulta, termino, semantica)
            if g:
                resultados, mensaje = g
                f["motor"] = "gemini"
            if not resultados:
                # Si Gemini no eligió ninguno (o no respondió), se muestran los parecidos del mismo rubro.
                resultados = ia.filtrar_parecidos(semantica, nucleo)
            mensaje = mensaje or ia.mensaje_sin_exacto(termino, resultados)
        if not resultados and not sin_exacto:
            # Sin vectores disponibles: se muestran las mejores opciones que cumplen el resto de filtros.
            resultados = await consulta_bd("", f["precio_max"])
            ampliada = True
    # Se piden más filas de las que se muestran y se mezclan los tipos de producto: "ropa" trae blusas,
    # jeans, sacos y medias, no 36 blusas seguidas.
    resultados = ia.variar(resultados)[:max(1, min(d.limite, 60))]
    if resultados and not sin_exacto:
        resultados[0]["razones"] = ia.razones(resultados[0], f)
    if consulta:
        try:
            # Las categorías de lo encontrado alimentan la afinidad del cliente (historial de búsquedas).
            f["categorias"] = list(dict.fromkeys(p.get("categoria_id") for p in resultados[:6] if p.get("categoria_id")))[:3] \
                if resultados and not sin_exacto else []
            await sb.crear("busquedas", {"cliente_id": sb.uid_opcional(token), "consulta": registrar or consulta, "filtros": f,
                                         "resultados": 0 if sin_exacto else len(resultados)}, token, devolver=False)
        except HTTPException:
            pass
    return {"consulta": consulta, "filtros": f, "chips": ia.chips(f), "mensaje": mensaje or ia.mensaje(resultados, f, ampliada),
            "sin_exacto": sin_exacto, "motor": f.get("motor", "local"), "resultados": resultados}


@r.get("/productos/{producto_id}", summary="Detalle de un producto")
async def producto(producto_id: str, token: Optional[str] = Depends(sb.token_opcional)):
    d = await sb.rpc("detalle_producto", token, p_id=producto_id)
    if not d:
        raise HTTPException(404, "Producto no encontrado")
    return d


@r.get("/negocios", summary="Directorio de emprendimientos")
async def negocios(categoria: Optional[str] = None, token: Optional[str] = Depends(sb.token_opcional)):
    params = {"activo": "eq.true", "order": "verificado.desc,num_resenas.desc"}
    if categoria:
        params["categoria_slug"] = f"eq.{categoria}"
    return await sb.leer("v_emprendimientos", token, **params)


@r.get("/negocios/{slug}", summary="Perfil público de un emprendimiento")
async def negocio(slug: str, token: Optional[str] = Depends(sb.token_opcional)):
    d = await sb.rpc("detalle_emprendimiento", token, p_slug=slug)
    if not d:
        raise HTTPException(404, "Emprendimiento no encontrado")
    e = d.get("emprendimiento") or {}
    if e.get("activo") is False:
        uid = sb.uid_opcional(token)
        puede = uid and (uid == e.get("propietario_id") or await sb.rpc("es_admin", token))
        if not puede:
            raise HTTPException(404, "Este emprendimiento no está disponible en este momento")
    d["catalogos"] = await sb.leer("catalogos", token, emprendimiento_id=f"eq.{e.get('id')}", order="orden.asc,creado_en.desc")
    uid = sb.uid_opcional(token)
    if uid:
        mia = await sb.leer("resenas", token, cliente_id=f"eq.{uid}", emprendimiento_id=f"eq.{e.get('id')}",
                            select="id,calificacion,comentario,producto_id", order="creado_en.desc", limit="1")
        d["mi_resena"] = mia[0] if mia else None
    return d


@r.post("/contactos", summary="Registrar el clic y obtener el enlace de WhatsApp")
async def contacto(d: Contacto, token: Optional[str] = Depends(sb.token_opcional)):
    prod = None
    if d.producto_id:
        prod = await sb.uno("productos", token, id=f"eq.{d.producto_id}", select="id,nombre,precio,emprendimiento_id")
    emp_id = prod["emprendimiento_id"] if prod else d.emprendimiento_id
    if not emp_id:
        raise HTTPException(400, "Falta el emprendimiento")
    emp = await sb.uno("emprendimientos", token, id=f"eq.{emp_id}", select="id,nombre,whatsapp,mensaje_whatsapp")
    if not emp:
        raise HTTPException(404, "Emprendimiento no encontrado")
    cantidad = max(1, min(d.cantidad, 50))
    origen = d.origen if d.origen in ("busqueda_ia", "para_ti", "calendario", "perfil", "promo") else "perfil"
    await sb.crear("pedidos", {"cliente_id": sb.uid_opcional(token), "emprendimiento_id": emp_id,
                               "producto_id": prod["id"] if prod else None, "cantidad": cantidad,
                               "total": (prod["precio"] * cantidad) if prod else 0, "origen": origen,
                               "nota": (d.nota or "")[:300] or None}, token, devolver=False)
    if prod:
        detalle = f"{prod['nombre']} ({ia.pesos(prod['precio'])})" + (f" x{cantidad}" if cantidad > 1 else "")
        plantilla = emp["mensaje_whatsapp"] or "¡Hola! Te vi en Impulsa y me interesa {producto}. ¿Está disponible?"
        texto = plantilla.replace("{producto}", detalle) if "{producto}" in plantilla else f"{plantilla} {detalle}"
        if d.nota:
            texto += f" {d.nota.strip()[:300]}"
    else:
        texto = f"¡Hola, {emp['nombre']}! Los vi en Impulsa y quiero más información."
    numero = "".join(c for c in emp["whatsapp"] if c.isdigit())
    return {"url": f"https://wa.me/{numero}?text={quote(texto)}", "mensaje": texto}


# ---------- buscar con una foto
_MIMES = {"image/jpeg", "image/png", "image/webp"}


@r.post("/buscar/foto", summary="Buscar con una foto: la IA mira la imagen y encuentra lo más parecido en Ocaña")
async def buscar_foto(d: BusquedaFoto, token: Optional[str] = Depends(sb.token_opcional)):
    datos, mime = d.imagen.strip(), "image/jpeg"
    if datos.startswith("data:"):
        cab, _, datos = datos.partition(",")
        mime = cab[5:].split(";")[0] or mime
    if mime not in _MIMES:
        raise HTTPException(400, "Sube una foto en JPG, PNG o WebP")
    if len(datos) > 2_800_000:
        raise HTTPException(400, "La foto es muy pesada. Prueba con una más pequeña.")
    if not ia.gemini_disponible():
        raise HTTPException(503, "La búsqueda por foto usa a Gemini y en este momento no está disponible. "
                                 "Escribe lo que buscas y la IA local te ayuda.")
    cats = [c["slug"] for c in await sb.leer("categorias", select="slug", order="orden")]
    vio = await ia.mirar_foto(mime, datos, cats, d.texto.strip()[:150])
    if not vio:
        raise HTTPException(503, "No pudimos analizar la foto ahora. Intenta en un momento o escribe lo que buscas.")
    if not vio.get("veo"):
        raise HTTPException(422, "No reconocimos algo que se pueda comprar en esa foto. Prueba con otra más clara.")
    consulta = " ".join(x for x in [vio["busqueda"], d.texto.strip()[:80]] if x)
    f = ia.interpretar_local(consulta)      # la foto ya gastó su consulta de Gemini
    f["palabras"] = vio["busqueda"] or f["palabras"]
    f["ocasion"] = f.get("ocasion") or vio.get("ocasion")
    f["motor"] = "gemini"
    res = await _buscar(Busqueda(q=consulta, limite=24), token, f=f, registrar=vio["busqueda"])
    if not res["resultados"] and vio.get("categoria"):
        res = await _buscar(Busqueda(q="", categoria=vio["categoria"], limite=24), token, f=dict(f, palabras=""))
        res["consulta"] = consulta
        res["sin_exacto"] = True
        res["mensaje"] = (f"Aún nadie vende {vio['busqueda'] or 'eso'} dentro de Impulsa. "
                          "Te muestro lo más parecido que hay en la misma categoría.")
    res["foto"] = vio
    return res


# ---------- armador de regalos
@r.post("/armador", summary="Arma combos de regalo con productos de varios negocios sin pasarse del presupuesto")
async def armador(d: Armador, token: Optional[str] = Depends(sb.token_opcional)):
    presupuesto = max(10000, min(d.presupuesto, 5_000_000))
    ocasion = d.ocasion if d.ocasion in ia.OCASIONES else None
    para, gustos = (d.para or "").strip()[:40] or None, d.gustos.strip()[:160]

    async def pedir(q: str, oca: Optional[str], limite: int = 40):
        return await sb.rpc("buscar_productos", token, p_q=q, p_precio_min=None, p_precio_max=presupuesto,
                            p_categoria=None, p_ocasion=oca, p_tipo=None, p_solo_disponibles=True, p_limite=limite) or []

    tag_para = ia.etiqueta_para(para)
    pool: dict = {}

    def sumar(lista, base, relevante):
        for p in lista:
            q = pool.setdefault(p["id"], dict(p, _puntaje=0, _rel=False))
            q["_rel"] = q["_rel"] or relevante
            ocas = p.get("ocasiones") or []
            q["_puntaje"] = max(q["_puntaje"], base + (p.get("match") or 50) * 0.6
                                + (15 if ocasion and ocasion in ocas else 0)
                                + (8 if tag_para and tag_para in ocas else 0)
                                + min(p.get("calificacion") or 0, 5) * 2)

    # 1) Cada gusto por separado. Solo cuenta lo que de verdad trae esas palabras (o un sinónimo del mismo
    #    rubro): así "café" no trae "Papa rellena" ni "perro" trae "Perro caliente".
    lista_gustos = ia.intereses(gustos)
    sinonimos = (await ia.interpretar(gustos))["palabras"] if gustos else ""
    sin_nada = []
    for interes in lista_gustos:
        nucleo = ia.interpretar_local(interes)["palabras"]
        if not nucleo:
            continue
        antes = sum(1 for q in pool.values() if q["_rel"])
        encontrados = ia.variar(ia.filtrar_relevantes(await pedir(f"{nucleo} {sinonimos}".strip(), None, 120),
                                                      nucleo, sinonimos))[:40]
        sumar(encontrados, 25, True)
        # La búsqueda por significado solo completa cuando las palabras dieron poco. Con suficientes
        # coincidencias exactas no se usa, porque trae parecidos de escritura ("ropa" ~ "cerveza roja").
        vec = await ia.vector(interes) if len(encontrados) < 6 else None
        if vec:
            try:
                sem = await sb.rpc("buscar_semantico", token, p_vector=str(vec), p_precio_max=presupuesto,
                                   p_solo_disponibles=True, p_limite=20) or []
                sumar([dict(p, match=round(p["similitud"] * 100)) for p in sem if p["similitud"] >= ia.SIM_MINIMA], 10, True)
            except HTTPException:
                pass
        if sum(1 for q in pool.values() if q["_rel"]) == antes:
            sin_nada.append(interes)
    # 2) La ocasión y el destinatario. Sin gustos, mandan ellos. Con gustos, los productos marcados para esa
    #    fecha o esa persona solo entran como acompañantes (flores, dulces, velas…) y suben en el orden.
    hay_gustos = any(ia.interpretar_local(x)["palabras"] for x in lista_gustos)
    for etiqueta, base in ((ocasion, 15), (tag_para, 10)):
        if not etiqueta:
            continue
        marcados = [p for p in await pedir("", etiqueta) if etiqueta in (p.get("ocasiones") or [])]
        if hay_gustos:
            marcados = [p for p in marcados if p.get("categoria_id") in ia.COMPLEMENTOS and p.get("tipo") == "producto"]
        sumar(marcados, base, not hay_gustos)
    # 3) Acompañantes: solo de categorías que sirven de regalo (flores, dulces, velas, peluches…).
    #    Si ningún negocio marcó productos para esa ocasión o esa persona y no hay gustos, igual se arma el
    #    regalo: los artículos de regalo pasan a ser la base del combo en vez de quedarse sin respuesta.
    sin_base = not any(q["_rel"] for q in pool.values())
    sumar([p for p in await pedir("", None, 80) if p.get("categoria_id") in ia.COMPLEMENTOS and p.get("tipo") == "producto"],
          0, sin_base and not hay_gustos)
    # Servicios (un corte, una consulta veterinaria) solo entran si encajan con lo pedido.
    candidatos = [p for p in pool.values() if p.get("tipo") == "producto" or (p["_rel"] and p["precio"] <= presupuesto * 0.7)]
    # Cervezas y licores solo cuando la persona los pidió en los gustos ("le gusta el vino", "cerveza").
    if not ia.pide_licor(gustos):
        candidatos = [p for p in candidatos if p.get("categoria_id") != ia.CAT_LICORES]
    if d.semilla:
        import random
        rnd = random.Random(d.semilla)
        for p in candidatos:
            p["_puntaje"] += rnd.uniform(0, 25)
    combos = ia.armar_combos(candidatos, presupuesto)
    textos, motor = await ia.textos_combos(combos, ocasion, para, gustos, presupuesto)
    for c, t in zip(combos, textos):
        c.update(t)
        for p in c["items"]:
            p.pop("_puntaje", None)
            p.pop("_rel", None)
        c.pop("puntaje", None)
    mensaje = ("Armé estas opciones con productos de distintos emprendimientos de Ocaña. Las sumas ya están hechas: "
               "ninguna se pasa de tu presupuesto." if combos else
               "No alcancé a armar un combo con ese presupuesto. Prueba subiéndolo un poco o cambiando los gustos.")
    if sin_nada and combos:
        mensaje += f" Aún nadie en Impulsa vende algo de «{', '.join(sin_nada)}», así que armé con lo demás."
    return {"presupuesto": presupuesto, "ocasion": ocasion, "para": para, "gustos": gustos, "motor": motor,
            "combos": combos, "sin_coincidencias": sin_nada, "mensaje": mensaje}
