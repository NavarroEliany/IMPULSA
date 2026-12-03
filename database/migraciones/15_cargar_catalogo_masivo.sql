-- Carga el catálogo de demostración ampliado (database/seed/catalogo_masivo.json).
-- Crea los negocios nuevos con su dueño y expande cada tipo de producto en sus variantes y colores.
-- Cada variante se publica en hasta dos negocios de la categoría, con precio distinto.
create or replace function public.cargar_catalogo_masivo(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n jsonb; u uuid; v_slug text; correo text; i int := 0; nuevos int := 0; prods int := 0;
begin
  -- 1. Negocios nuevos
  for n in select * from jsonb_array_elements(p->'negocios') loop
    i := i + 1;
    v_slug := trim(both '-' from regexp_replace(lower(public.f_unaccent(n->>'nombre')), '[^a-z0-9]+', '-', 'g'));
    continue when exists (select 1 from public.emprendimientos e where e.slug = v_slug);
    correo := v_slug || '@impulsa.demo';
    select id into u from auth.users where email = correo;
    if u is null then
      u := public.registrar_usuario(correo, encode(extensions.gen_random_bytes(18), 'base64'), 'emprendedor',
             n->>'dn', n->>'da', null, '{}'::jsonb);
    end if;
    insert into public.emprendimientos (propietario_id, nombre, slug, descripcion, categoria_id, subcategorias, color, tiene_local,
      barrio, ciudad, dias_atencion, abre, cierra, whatsapp, mensaje_whatsapp, medios_pago, formas_entrega, costo_domicilio,
      tiempo_entrega, verificado, desde_anio, activo)
    values (u, n->>'nombre', v_slug, n->>'desc', (n->>'cat')::int, '{}', n->>'color', true,
      n->>'barrio', 'Ocaña', array['L','M','X','J','V','S'], '08:00', '19:00', '573005560' || lpad(i::text, 3, '0'),
      '¡Hola! Te vi en Impulsa y me interesa {producto}. ¿Está disponible?', array['Nequi','Daviplata','Efectivo'],
      array['Domicilio en Ocaña','Recoger en el local'], 4000, '30 a 60 minutos', i % 3 = 0, 2015 + i % 10, true);
    nuevos := nuevos + 1;
  end loop;

  -- 2. Productos
  with it as (
    select x, (x->>'cat')::int cat, x->>'base' base, (x->>'pmin')::int pmin, (x->>'pmax')::int pmax, x->>'img' img,
           x->>'tipo' tipo, x->>'frase' frase,
           array(select jsonb_array_elements_text(x->'tags')) tags,
           array(select jsonb_array_elements_text(x->'ocs')) ocs,
           array(select jsonb_array_elements_text(x->'colores')) colores
    from jsonb_array_elements(p->'items') x
  ), var as (
    select it.*, m.mod, c.k,
           case when cardinality(it.colores) > 0
                then it.colores[1 + (abs(hashtext(it.base || m.mod)::bigint) + c.k * 5) % cardinality(it.colores)] end color
    from it
    cross join lateral jsonb_array_elements_text(it.x->'mods') m(mod)
    cross join lateral generate_series(1, case when cardinality(it.colores) > 0 then 3 else 1 end) c(k)
  ), neg as (
    select e.id, e.nombre, e.categoria_id, row_number() over (partition by e.categoria_id order by e.creado_en, e.id) - 1 pos,
           count(*) over (partition by e.categoria_id) total
    from public.emprendimientos e where e.activo
  ), filas as (
    select v.*, ng.id emp, ng.nombre negocio, cp.copia,
           v.base || ' ' || v.mod || coalesce(' ' || v.color, '') nombre,
           abs(hashtext(v.base || v.mod || coalesce(v.color, '') || cp.copia::text)::bigint) h
    from var v
    cross join lateral generate_series(0, least(2, (select max(total) from neg where categoria_id = v.cat)) - 1) cp(copia)
    join neg ng on ng.categoria_id = v.cat
      and ng.pos = (abs(hashtext(v.base || v.mod || coalesce(v.color, ''))::bigint) + cp.copia) % ng.total
  ), ins as (
    insert into public.productos (emprendimiento_id, categoria_id, tipo, nombre, descripcion, precio, precio_antes, stock, stock_minimo,
      por_encargo, ocasiones, etiquetas, imagenes, activo, destacado)
    select f.emp, f.cat, f.tipo, f.nombre,
      f.nombre || '. ' || f.frase || ' ' || (case when f.tipo = 'servicio'
        then (array['Agenda tu cita por WhatsApp.','Atendemos de lunes a sábado.','Cupos limitados cada semana.','Pagas con Nequi, Daviplata o efectivo.'])[1 + f.h % 4]
        else (array['Pregunta por disponibilidad por WhatsApp.','Hacemos domicilios en Ocaña.','Puedes recogerlo en el local.','Pagas con Nequi, Daviplata o efectivo.'])[1 + f.h % 4] end),
      greatest(0, round((f.pmin + (f.h % 1000) / 1000.0 * (f.pmax - f.pmin)) / 1000.0) * 1000)::int,
      case when f.h % 7 = 0 then (round((f.pmin + (f.h % 1000) / 1000.0 * (f.pmax - f.pmin)) * 1.25 / 1000.0) * 1000)::int end,
      case when f.tipo = 'servicio' then 30 else 3 + f.h % 38 end, 3,
      f.cat in (3, 24) or f.base in ('Torta', 'Ramo', 'Desayuno sorpresa'),
      f.ocs,
      array(select distinct w from unnest(f.tags || regexp_split_to_array(lower(f.mod), '[^a-záéíóúñü0-9]+') || coalesce(f.color, '')) w
            where length(w) > 2 and w not in ('con','para','del','las','los','por','tipo','sin','una','uno')),
      array['https://loremflickr.com/480/440/' || f.img || '?lock=' || (1 + f.h % 90000)],
      true, f.h % 23 = 0
    from filas f
    where not exists (select 1 from public.productos q where q.emprendimiento_id = f.emp and q.nombre = f.nombre)
    returning 1
  )
  select count(*) into prods from ins;
  return jsonb_build_object('negocios_nuevos', nuevos, 'productos_nuevos', prods);
end $$;
revoke all on function public.cargar_catalogo_masivo(jsonb) from public, anon, authenticated;

-- Más trabajadores calculando vectores mientras se pone al día el catálogo nuevo (4 productos por llamada).
create or replace function public.reindexar_vectores() returns void language plpgsql security definer set search_path = '' as $$
declare n integer; partes integer; i integer;
begin
  select count(*) into n from public.productos where vector is null;
  if n = 0 then return; end if;
  partes := least(6, greatest(1, ceil(n / 4.0)::int));
  for i in 0 .. partes - 1 loop
    perform net.http_post('https://jiwzobnrcztxthtiydin.supabase.co/functions/v1/ia-impulsa',
      jsonb_build_object('reindexar', true, 'parte', i, 'partes', partes, 'limite', 4), '{}'::jsonb,
      '{"Content-Type": "application/json"}'::jsonb, 120000);
  end loop;
end $$;
revoke all on function public.reindexar_vectores() from public, anon, authenticated;

-- El cron corre cada 20 segundos mientras haya productos sin vector (la función de Edge solo aguanta 4 por llamada).
select cron.unschedule(jobid) from cron.job where jobname = 'reindexar_vectores';
select cron.schedule('reindexar_vectores', '20 seconds', 'select public.reindexar_vectores()');
