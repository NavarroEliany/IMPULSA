"""Catálogo de demostración ampliado de Impulsa.

Genera database/seed/catalogo_masivo.json. La función SQL public.cargar_catalogo_masivo(jsonb)
lo expande en miles de productos: cada tipo de producto se combina con sus variantes y, en la ropa,
con dos colores. Las fotos son de referencia (LoremFlickr, fotos Creative Commons por palabra clave);
cada emprendedor puede reemplazarlas por las suyas desde su panel.
"""
import json, pathlib

C, M, P, A, N, G, AN, CO, H = 'Cumpleaños', 'Día de la Madre', 'Día del Padre', 'Amor y Amistad', 'Navidad', 'Grados', 'Aniversario', 'Regalo corporativo', 'Halloween'
ELLA, EL = 'Para ella', 'Para él'

# (categoría, tipo, género para el color, precio mín, precio máx, etiquetas, ocasiones, palabra de la foto, producto/servicio, frase, variantes)
I = [
 # ---------------- Ropa y accesorios (9)
 (9, 'Blusa', 'f', 39000, 95000, ['blusa', 'ropa', 'mujer', 'moda'], [ELLA, C, M, A], 'blouse', 'p', 'Fresca y fácil de combinar, pensada para el clima de Ocaña.',
  ['de lino', 'estampada', 'manga larga', 'con boleros', 'off shoulder', 'de seda', 'de encaje', 'básica de algodón', 'cruzada', 'campesina', 'con lazo', 'oversize']),
 (9, 'Camisa', 'f', 49000, 110000, ['camisa', 'ropa', 'hombre', 'moda'], [EL, C, P, G], 'shirt', 'p', 'Corte clásico que sirve para la oficina o para salir.',
  ['manga larga', 'manga corta', 'de lino', 'a cuadros', 'tipo guayabera', 'slim fit', 'de jean', 'estampada', 'formal', 'de oxford']),
 (9, 'Camiseta', 'f', 25000, 55000, ['camiseta', 'ropa', 'unisex', 'casual'], [C, A], 'tshirt', 'p', 'Algodón suave que aguanta muchas lavadas.',
  ['básica', 'estampada', 'tipo polo', 'oversize', 'cuello en V', 'de algodón peinado', 'con frase', 'deportiva', 'manga larga', 'crop']),
 (9, 'Pantalón', 'm', 59000, 130000, ['pantalon', 'ropa', 'moda'], [C, M, P], 'trousers', 'p', 'Tela con buena caída y tallaje colombiano.',
  ['palazzo', 'de lino', 'drill para hombre', 'cargo', 'de vestir', 'jogger', 'bota recta', 'culotte', 'tiro alto', 'de pana']),
 (9, 'Jean', 'm', 69000, 140000, ['jean', 'pantalon', 'ropa', 'denim', 'moda'], [C, M, P, A], 'jeans', 'p', 'Denim colombiano con stretch que horma bien.',
  ['skinny', 'mom fit', 'bota ancha', 'levanta cola', 'clásico para hombre', 'roto', 'tiro alto', 'slim para hombre', 'flare', 'baggy']),
 (9, 'Short', 'm', 35000, 75000, ['short', 'ropa', 'verano'], [C, A], 'shorts', 'p', 'Ideal para los días calurosos de Ocaña.',
  ['de jean', 'de lino', 'deportivo', 'tiro alto', 'cargo para hombre', 'de playa', 'con cinturón', 'de algodón', 'bermuda', 'ciclista']),
 (9, 'Falda', 'f', 45000, 98000, ['falda', 'ropa', 'mujer', 'moda'], [ELLA, C, M], 'skirt', 'p', 'Cómoda y femenina, para el día o la noche.',
  ['midi plisada', 'de jean', 'larga floral', 'tubo', 'mini de cuero', 'de lino', 'cruzada', 'de satén', 'con abertura', 'de tul']),
 (9, 'Vestido', 'm', 79000, 190000, ['vestido', 'ropa', 'mujer', 'moda'], [ELLA, C, M, A, G, AN], 'dress', 'p', 'Un vestido que luce en cualquier reunión.',
  ['largo floral', 'de coctel', 'camisero', 'de lino', 'corto de fiesta', 'midi de satén', 'wrap cruzado', 'de verano', 'de encaje', 'tejido', 'strapless', 'para grado']),
 (9, 'Saco', 'm', 55000, 120000, ['saco', 'suéter', 'buzo', 'ropa', 'abrigo'], [C, M, P, N], 'sweater', 'p', 'Abriga en las noches frescas de Ocaña.',
  ['tejido', 'de lana', 'cuello tortuga', 'cárdigan', 'oversize', 'con capota', 'de hilo', 'navideño', 'cerrado', 'con botones']),
 (9, 'Chaqueta', 'f', 89000, 220000, ['chaqueta', 'ropa', 'abrigo', 'moda'], [C, P, M, N], 'jacket', 'p', 'Abrigo con estilo para el día a día.',
  ['de jean', 'de cuero sintético', 'bomber', 'impermeable', 'de pana', 'acolchada', 'blazer', 'deportiva', 'tipo aviador', 'rompevientos']),
 (9, 'Medias', 'fp', 9000, 28000, ['medias', 'calcetines', 'ropa'], [C, N, A], 'socks', 'p', 'Paquete cómodo que no se baja ni aprieta.',
  ['tobilleras x3', 'largas de algodón', 'deportivas x3', 'con estampado divertido', 'de compresión', 'térmicas', 'invisibles x5', 'navideñas', 'pantys veladas', 'de lana']),
 (9, 'Pijama', 'f', 49000, 95000, ['pijama', 'ropa de dormir', 'ropa'], [C, M, N, A], 'pajamas', 'p', 'Tela fresca para dormir bien.',
  ['de satén', 'short y blusa', 'pantalón largo', 'de algodón', 'enteriza', 'para hombre', 'de franela', 'de pareja', 'infantil', 'con estampado']),
 (9, 'Conjunto deportivo', 'm', 85000, 165000, ['conjunto', 'deportivo', 'ropa', 'gimnasio', 'sudadera'], [C, M, P], 'tracksuit', 'p', 'Tela que respira, para entrenar o andar cómoda.',
  ['de leggings y top', 'sudadera y buzo', 'de licra', 'short y top', 'para hombre', 'sin costuras', 'de algodón', 'de yoga']),
 (9, 'Leggings', 'mp', 39000, 79000, ['leggings', 'licra', 'ropa', 'deportivo'], [ELLA, C], 'leggings', 'p', 'Licra colombiana que levanta y no transparenta.',
  ['levanta cola', 'tiro alto', 'con bolsillo', 'de compresión', 'estampados', 'térmicos', 'tipo cuero', 'acampanados']),
 (9, 'Bolso', 'm', 59000, 160000, ['bolso', 'cartera', 'accesorios', 'moda'], [ELLA, C, M, A], 'handbag', 'p', 'Espacio para todo lo de tu día.',
  ['de mano', 'bandolera', 'tote de lona', 'de cuero', 'tejido en fique', 'mochila wayuu', 'tipo sobre', 'de playa', 'riñonera', 'mini']),
 (9, 'Gorra', 'f', 25000, 60000, ['gorra', 'accesorios', 'moda'], [EL, C, P], 'cap', 'p', 'Ajustable, protege del sol de Ocaña.',
  ['plana', 'curva', 'bordada', 'tipo trucker', 'de pescador', 'deportiva', 'con logo', 'de jean']),
 (9, 'Cinturón', 'm', 29000, 69000, ['cinturon', 'correa', 'accesorios'], [EL, P, C], 'belt', 'p', 'Hebilla resistente que dura años.',
  ['de cuero', 'reversible', 'tejido', 'para dama', 'de hebilla automática', 'trenzado']),
 (9, 'Bufanda', 'f', 25000, 55000, ['bufanda', 'accesorios', 'abrigo'], [ELLA, N, M], 'scarf', 'p', 'Suave y abrigadora.',
  ['tejida', 'de seda', 'pashmina', 'de lana', 'estampada', 'infinita']),

 # ---------------- Calzado (28)
 (28, 'Zapatos', 'mp', 89000, 210000, ['zapatos', 'calzado', 'moda', 'ropa'], [C, M, P, G], 'shoes', 'p', 'Cuero colombiano y suela cómoda para caminar Ocaña.',
  ['de cuero para hombre', 'mocasines', 'oxford', 'de tacón', 'baletas', 'casuales', 'de vestir', 'náuticos', 'plataforma', 'de charol']),
 (28, 'Tenis', 'mp', 99000, 230000, ['tenis', 'zapatillas', 'calzado', 'deportivo', 'ropa'], [C, G, A], 'sneakers', 'p', 'Livianos y con buen amortiguado.',
  ['blancos', 'para correr', 'de bota', 'plataforma', 'de lona', 'urbanos', 'para niño', 'de cuero', 'para gimnasio', 'retro']),
 (28, 'Sandalias', 'fp', 45000, 120000, ['sandalias', 'calzado', 'verano', 'ropa'], [ELLA, C, M], 'sandals', 'p', 'Frescas para el calor.',
  ['planas', 'de tiras', 'de plataforma', 'de cuero', 'con tacón corrido', 'tejidas', 'para hombre', 'de goma']),
 (28, 'Botas', 'fp', 120000, 260000, ['botas', 'botines', 'calzado', 'ropa'], [C, M, N], 'boots', 'p', 'Resistentes y con estilo.',
  ['texanas', 'botines de tacón', 'de trabajo', 'de caucho', 'altas', 'chelsea', 'para hombre', 'de gamuza']),
 (28, 'Chanclas', 'fp', 19000, 49000, ['chanclas', 'calzado', 'playa'], [C, A], 'flipflops', 'p', 'Para la casa o la piscina.',
  ['de baño', 'de goma', 'con plataforma', 'personalizadas', 'para hombre', 'ortopédicas']),

 # ---------------- Joyería (29)
 (29, 'Collar', 'm', 25000, 180000, ['collar', 'joyeria', 'bisuteria', 'accesorios'], [ELLA, C, M, A, AN, G], 'necklace', 'p', 'Hecho a mano y empacado para regalo.',
  ['de plata 925', 'con inicial', 'de perlas', 'de corazón', 'en oro laminado', 'con piedra natural', 'de chaquiras', 'personalizado con nombre', 'de mariposa', 'cadena fina']),
 (29, 'Aretes', 'mp', 18000, 120000, ['aretes', 'joyeria', 'bisuteria', 'accesorios'], [ELLA, C, M, A], 'earrings', 'p', 'Livianos y antialérgicos.',
  ['topos de plata', 'argollas doradas', 'largos', 'de perla', 'de filigrana', 'con flor', 'de cristal', 'en chaquira', 'de corazón', 'ear cuff']),
 (29, 'Pulsera', 'f', 15000, 150000, ['pulsera', 'manilla', 'joyeria', 'accesorios'], [C, M, A, AN], 'bracelet', 'p', 'Ajustable y para cualquier muñeca.',
  ['de plata', 'tejida', 'con dije', 'de pareja', 'en oro laminado', 'de piedras', 'de cuero para hombre', 'con nombre', 'de la suerte', 'esclava']),
 (29, 'Anillo', 'm', 25000, 220000, ['anillo', 'joyeria', 'accesorios'], [ELLA, AN, A, G], 'ring', 'p', 'Ajustable o por talla.',
  ['de plata', 'de compromiso', 'con piedra', 'de grado', 'minimalista', 'de pareja', 'en oro laminado', 'para hombre']),
 (29, 'Reloj', 'm', 79000, 350000, ['reloj', 'accesorios', 'joyeria'], [EL, ELLA, P, C, G], 'wristwatch', 'p', 'Con garantía y caja para regalo.',
  ['de cuero para hombre', 'dorado para dama', 'deportivo', 'inteligente', 'de acero', 'minimalista', 'clásico análogo', 'digital']),

 # ---------------- Perfumería (37)
 (37, 'Perfume', 'm', 59000, 320000, ['perfume', 'fragancia', 'loción', 'aroma'], [C, M, P, A, N, AN], 'perfume', 'p', 'Fragancia duradera en presentación de regalo.',
  ['floral para mujer', 'amaderado para hombre', 'cítrico unisex', 'dulce de vainilla', 'oriental', 'fresco de día', 'de noche', 'inspiración árabe', 'frutal', 'almizclado', 'de bolsillo', 'kit con crema']),
 (37, 'Body splash', 'm', 29000, 69000, ['body splash', 'fragancia', 'cuidado personal'], [ELLA, C, A], 'perfume', 'p', 'Aroma ligero para todo el día.',
  ['de coco', 'de vainilla', 'frutos rojos', 'de chocolate', 'floral', 'de durazno', 'kit x3']),
 (37, 'Crema corporal', 'f', 25000, 65000, ['crema', 'cuidado personal', 'piel'], [ELLA, M, C], 'cream', 'p', 'Hidratación profunda con aroma.',
  ['de karité', 'de almendras', 'aclarante', 'de manos', 'antiestrías', 'de café', 'de aloe']),

 # ---------------- Regalos y flores (1)
 (1, 'Ramo', 'm', 45000, 220000, ['ramo', 'flores', 'regalo', 'detalle'], [ELLA, M, A, AN, C, G], 'bouquet', 'p', 'Flores frescas, entregadas el mismo día en Ocaña.',
  ['de rosas rojas', 'de girasoles', 'de rosas y chocolates', 'buchón', 'de tulipanes', 'mixto', 'de lirios', 'con globo', 'de 50 rosas', 'eterno', 'de margaritas', 'de orquídeas']),
 (1, 'Desayuno sorpresa', 'm', 75000, 180000, ['desayuno sorpresa', 'regalo', 'detalle', 'sorpresa'], [M, P, C, A, AN], 'breakfast', 'p', 'Lo llevamos temprano con tarjeta personalizada.',
  ['clásico', 'con globos', 'para mamá', 'para papá', 'saludable', 'con cerveza artesanal', 'de cumpleaños', 'romántico', 'para niños', 'con vino']),
 (1, 'Caja de regalo', 'f', 49000, 160000, ['caja de regalo', 'ancheta', 'detalle', 'regalo'], [C, M, P, A, N, CO], 'giftbox', 'p', 'Armada a tu gusto y lista para entregar.',
  ['con chocolates', 'de spa', 'para hombre', 'con peluche', 'gourmet', 'de cumpleaños', 'con café', 'ejecutiva', 'navideña', 'para mamá']),
 (1, 'Arreglo floral', 'm', 59000, 200000, ['arreglo floral', 'flores', 'regalo'], [M, AN, C, A], 'flowers', 'p', 'Diseño floral hecho al momento.',
  ['en caja', 'en canasta', 'para mesa', 'de condolencia', 'con fresas', 'en jarrón', 'para oficina', 'tropical']),
 (1, 'Globos', 'mp', 15000, 85000, ['globos', 'decoracion', 'fiesta', 'detalle'], [C, A, G], 'balloons', 'p', 'Inflados con helio el mismo día.',
  ['con helio x6', 'metalizados', 'de número', 'personalizados', 'burbuja con regalo', 'arco de globos']),

 # ---------------- Dulces y snacks (2)
 (2, 'Chocolates', 'mp', 15000, 85000, ['chocolates', 'dulces', 'detalle'], [A, C, M, AN], 'chocolate', 'p', 'Chocolate colombiano hecho en pequeños lotes.',
  ['artesanales x12', 'rellenos', 'en caja de corazón', 'con almendras', 'amargos 70%', 'con nombre', 'Ferrero en ramo', 'de licor']),
 (2, 'Caja de dulces', 'f', 19000, 65000, ['dulces', 'golosinas', 'snack'], [C, A, H], 'candy', 'p', 'Variedad para compartir.',
  ['surtida', 'de gomitas', 'típicos colombianos', 'de bocadillo', 'para fiesta', 'sin azúcar', 'mexicanos']),
 (2, 'Snack', 'm', 6000, 28000, ['snack', 'pasabocas', 'dulces'], [C], 'snacks', 'p', 'Para picar a cualquier hora.',
  ['de maní', 'de plátano', 'mix de frutos secos', 'de mango biche', 'de chicharrón', 'de palomitas', 'de uvas pasas']),

 # ---------------- Repostería (3)
 (3, 'Torta', 'f', 45000, 180000, ['torta', 'pastel', 'reposteria', 'postre'], [C, M, P, A, G, AN], 'cake', 'p', 'Horneada por encargo con 24 horas de anticipación.',
  ['de chocolate', 'tres leches', 'de zanahoria', 'red velvet', 'de frutas', 'negra', 'de cumpleaños temática', 'de vainilla con arequipe', 'de limón', 'de queso', 'decorada con flores', 'de dos pisos']),
 (3, 'Cupcakes', 'mp', 25000, 70000, ['cupcakes', 'reposteria', 'postre'], [C, A, M], 'cupcake', 'p', 'Caja decorada lista para regalar.',
  ['x6 de chocolate', 'x12 surtidos', 'con nombre', 'de red velvet', 'de cumpleaños', 'románticos']),
 (3, 'Galletas', 'fp', 12000, 45000, ['galletas', 'reposteria', 'postre'], [C, N, A], 'cookies', 'p', 'Crocantes por fuera y suaves por dentro.',
  ['decoradas', 'con chips de chocolate', 'de avena', 'navideñas', 'personalizadas', 'de mantequilla']),
 (3, 'Postre', 'm', 9000, 45000, ['postre', 'reposteria', 'dulce'], [C, A], 'dessert', 'p', 'Porción individual o familiar.',
  ['de maracuyá', 'cheesecake', 'brownie con helado', 'de natas', 'tiramisú', 'de limón', 'merengón', 'en vaso']),

 # ---------------- Belleza y uñas (4) servicios
 (4, 'Manicure', 'm', 18000, 60000, ['uñas', 'manicure', 'belleza'], [ELLA, M, C], 'manicure', 's', 'Agenda tu cita y te atendemos puntual.',
  ['tradicional', 'semipermanente', 'en acrílico', 'en polygel', 'con diseño', 'francesa', 'de gel', 'spa de manos']),
 (4, 'Pedicure', 'm', 20000, 55000, ['pedicure', 'uñas', 'belleza'], [ELLA, M], 'pedicure', 's', 'Con exfoliación e hidratación.',
  ['tradicional', 'semipermanente', 'spa', 'con parafina']),
 (4, 'Tratamiento facial', 'm', 45000, 140000, ['facial', 'belleza', 'piel', 'spa'], [ELLA, M, C], 'facial', 's', 'Para una piel limpia y luminosa.',
  ['limpieza profunda', 'hidratante', 'antiacné', 'con dermaplaning', 'antiedad', 'con mascarilla de oro']),
 (4, 'Cejas y pestañas', 'fp', 25000, 90000, ['cejas', 'pestañas', 'belleza'], [ELLA, M], 'eyelashes', 's', 'Mirada definida y natural.',
  ['diseño de cejas', 'laminado de cejas', 'lifting de pestañas', 'extensiones pelo a pelo', 'tinte de cejas', 'microblading']),
 (4, 'Maquillaje', 'm', 60000, 180000, ['maquillaje', 'belleza', 'evento'], [ELLA, G, C], 'makeup', 's', 'Profesional y duradero.',
  ['social', 'para grado', 'de novia', 'para quinceañera', 'natural', 'artístico']),
 (4, 'Peinado', 'm', 35000, 120000, ['peinado', 'cabello', 'belleza', 'peluqueria'], [ELLA, G, C], 'hairstyle', 's', 'Peinados para cualquier evento.',
  ['recogido', 'con ondas', 'trenzas', 'alisado', 'keratina', 'tinte completo', 'mechas', 'corte para dama']),

 # ---------------- Artesanías (5)
 (5, 'Mochila', 'f', 69000, 240000, ['mochila', 'artesania', 'tejido', 'wayuu'], [ELLA, C, M], 'bag', 'p', 'Tejida a mano por artesanas de la región.',
  ['wayuu grande', 'wayuu mediana', 'arhuaca', 'de fique', 'en crochet', 'mini']),
 (5, 'Cerámica', 'f', 25000, 120000, ['ceramica', 'artesania', 'decoracion'], [M, C, A], 'pottery', 'p', 'Pieza única pintada a mano.',
  ['taza pintada', 'jarrón', 'plato decorativo', 'matera', 'set de pocillos', 'figura', 'porta incienso']),
 (5, 'Artesanía en madera', 'f', 20000, 150000, ['madera', 'artesania', 'decoracion'], [P, C, N], 'woodcraft', 'p', 'Tallada por artesanos de Ocaña.',
  ['tabla de picar', 'caja tallada', 'portarretrato', 'llavero', 'cuadro', 'reloj de pared', 'organizador']),
 (5, 'Hamaca', 'f', 90000, 280000, ['hamaca', 'chinchorro', 'artesania', 'hogar'], [P, C, N], 'hammock', 'p', 'Tejido tradicional resistente.',
  ['sencilla', 'doble', 'chinchorro wayuu', 'con flecos', 'para bebé']),
 (5, 'Sombrero', 'm', 45000, 250000, ['sombrero', 'artesania', 'accesorios'], [EL, P, C], 'hat', 'p', 'Tejido a mano.',
  ['vueltiao', 'de iraca', 'aguadeño', 'de playa', 'tipo panamá']),

 # ---------------- Hogar y deco (6)
 (6, 'Vela aromática', 'f', 15000, 65000, ['vela', 'aromatica', 'hogar', 'decoracion'], [ELLA, M, C, A, N], 'candle', 'p', 'Cera de soya con aroma que dura.',
  ['de vainilla', 'de lavanda', 'en vaso de vidrio', 'en lata', 'de coco', 'de canela', 'set x3', 'de eucalipto', 'navideña', 'personalizada']),
 (6, 'Cojín', 'm', 25000, 70000, ['cojin', 'hogar', 'decoracion'], [M, C, N], 'cushion', 'p', 'Relleno suave y funda lavable.',
  ['bordado', 'de terciopelo', 'con frase', 'tejido', 'personalizado con foto', 'navideño']),
 (6, 'Cuadro', 'm', 35000, 180000, ['cuadro', 'decoracion', 'hogar', 'arte'], [M, C, AN, A], 'painting', 'p', 'Listo para colgar.',
  ['personalizado', 'abstracto', 'de paisaje', 'con frase', 'triptico', 'de fotos', 'en lienzo', 'de mapa de estrellas']),
 (6, 'Difusor', 'm', 29000, 85000, ['difusor', 'aroma', 'hogar'], [M, C], 'diffuser', 'p', 'Aromatiza tu casa todo el día.',
  ['de varillas', 'ultrasónico', 'de lavanda', 'de bambú', 'con luz LED']),
 (6, 'Juego de toallas', 'm', 49000, 140000, ['toallas', 'hogar', 'baño'], [M, N, AN], 'towels', 'p', 'Algodón absorbente.',
  ['de baño', 'bordadas con nombre', 'de playa', 'de mano x3', 'para pareja']),
 (6, 'Lámpara', 'f', 45000, 180000, ['lampara', 'iluminacion', 'hogar', 'decoracion'], [C, N], 'lamp', 'p', 'Luz cálida para cualquier rincón.',
  ['de mesa', 'de luna', 'de sal', 'colgante', 'de pie', 'con fotos']),
 (6, 'Set de cocina', 'm', 35000, 160000, ['cocina', 'hogar', 'utensilios'], [M, N], 'kitchen', 'p', 'Para cocinar rico y bonito.',
  ['de ollas', 'de cuchillos', 'de vasos', 'de tazas', 'de recipientes', 'de utensilios de madera']),

 # ---------------- Peluches y tejidos (7)
 (7, 'Peluche', 'm', 25000, 150000, ['peluche', 'regalo', 'detalle'], [A, C, AN, ELLA], 'teddybear', 'p', 'Suave y con moño de regalo.',
  ['oso gigante', 'oso pequeño', 'de unicornio', 'de perrito', 'con corazón', 'de conejo', 'Stitch', 'de gato', 'con rosas', 'personalizado']),
 (7, 'Amigurumi', 'm', 30000, 90000, ['amigurumi', 'tejido', 'crochet', 'peluche'], [C, A], 'crochet', 'p', 'Tejido a mano en crochet.',
  ['de pulpo', 'de muñeca', 'de dinosaurio', 'personalizado', 'de flores', 'llavero']),
 (7, 'Cobija', 'f', 59000, 160000, ['cobija', 'manta', 'tejido', 'hogar'], [M, N, C], 'blanket', 'p', 'Tejida o en tela suave.',
  ['tejida a mano', 'de flannel', 'personalizada', 'para bebé', 'con capucha', 'de lana']),

 # ---------------- Café y bebidas (8)
 (8, 'Café', 'm', 18000, 65000, ['cafe', 'cafe de origen', 'bebida'], [P, M, C, CO, N], 'coffee', 'p', 'Café de origen de la región, tostado en Ocaña.',
  ['molido 500 g', 'en grano 500 g', 'especial de altura', 'orgánico', 'con notas de panela', 'en kit regalo', 'descafeinado', 'de 250 g']),
 (8, 'Bebida', 'f', 5000, 18000, ['bebida', 'jugo', 'refresco'], [C], 'smoothie', 'p', 'Hecha al momento.',
  ['limonada de coco', 'jugo natural', 'malteada', 'frappé', 'té helado', 'smoothie de frutos rojos', 'café helado', 'chocolate caliente']),
 (8, 'Kit cafetero', 'm', 45000, 150000, ['kit cafetero', 'cafe', 'regalo'], [P, C, CO, N], 'coffee', 'p', 'Para el que ama el café.',
  ['con prensa francesa', 'con taza', 'con greca', 'de catación', 'con chemex']),

 # ---------------- Barbería (10) servicios
 (10, 'Corte', 'm', 15000, 40000, ['corte', 'barberia', 'cabello', 'hombre'], [EL, P, C], 'barber', 's', 'Atención con o sin cita.',
  ['clásico', 'fade', 'degradado', 'con diseño', 'para niño', 'tijera', 'militar']),
 (10, 'Arreglo de barba', 'm', 12000, 35000, ['barba', 'barberia', 'hombre'], [EL, P], 'beard', 's', 'Con toalla caliente.',
  ['perfilado', 'con toalla caliente', 'completo', 'con tinte']),
 (10, 'Combo barbería', 'm', 30000, 70000, ['barberia', 'combo', 'hombre', 'cuidado'], [EL, P, C], 'barbershop', 's', 'Sal como nuevo.',
  ['corte y barba', 'corte y mascarilla', 'de papá e hijo', 'premium']),

 # ---------------- Mascotas (11)
 (11, 'Concentrado', 'm', 25000, 180000, ['concentrado', 'comida para perro', 'mascotas'], [], 'dogfood', 'p', 'Marcas reconocidas, despacho a domicilio.',
  ['para perro adulto 8 kg', 'para cachorro', 'para gato', 'raza pequeña', 'light', 'sin granos', 'para gato castrado']),
 (11, 'Accesorio para mascota', 'm', 15000, 120000, ['mascotas', 'perro', 'gato', 'accesorios'], [C], 'dog', 'p', 'Para consentir a tu mascota.',
  ['collar con placa', 'cama', 'pechera', 'juguete mordedor', 'rascador para gato', 'comedero', 'ropa para perro', 'transportador', 'arena para gato']),
 (11, 'Snack para mascota', 'm', 9000, 35000, ['snack', 'mascotas', 'perro', 'premio'], [C], 'puppy', 'p', 'Premios naturales.',
  ['galletas para perro', 'huesos', 'torta para perro', 'premios para gato', 'carnaza']),

 # ---------------- Comida casera (12)
 (12, 'Almuerzo', 'm', 12000, 22000, ['almuerzo', 'comida casera', 'corrientazo'], [], 'lunch', 'p', 'Sopa, seco y jugo como en casa.',
  ['ejecutivo', 'del día', 'con pollo', 'con carne asada', 'con pescado', 'vegetariano', 'con cerdo', 'familiar']),
 (12, 'Sopa', 'f', 10000, 22000, ['sopa', 'comida casera'], [], 'soup', 'p', 'Caliente y sustanciosa.',
  ['de mondongo', 'sancocho', 'ajiaco', 'de lentejas', 'mute', 'de pescado', 'de costilla']),

 # ---------------- Plantas (13)
 (13, 'Planta', 'f', 15000, 120000, ['planta', 'jardin', 'decoracion', 'naturaleza'], [M, C, A], 'plant', 'p', 'Con matera y guía de cuidado.',
  ['suculenta', 'cactus', 'monstera', 'orquídea', 'potus', 'helecho', 'lengua de suegra', 'bonsái', 'anturio', 'cuna de moisés', 'lavanda', 'kit de suculentas']),
 (13, 'Matera', 'f', 12000, 85000, ['matera', 'jardin', 'decoracion'], [M, C], 'flowerpot', 'p', 'Para darle vida a tu planta.',
  ['de barro', 'de cerámica pintada', 'colgante', 'de cemento', 'autorriego', 'de macramé']),

 # ---------------- Tecnología (14)
 (14, 'Audífonos', 'mp', 39000, 260000, ['audifonos', 'tecnologia', 'musica'], [C, G, P], 'headphones', 'p', 'Con garantía y factura.',
  ['bluetooth', 'diadema', 'deportivos', 'con cancelación de ruido', 'gamer', 'inalámbricos tipo pods']),
 (14, 'Celular', 'm', 450000, 1800000, ['celular', 'telefono', 'tecnologia'], [C, G, N], 'smartphone', 'p', 'Liberado, con garantía.',
  ['gama media', 'gama alta', 'Samsung', 'Xiaomi', 'Motorola', 'reacondicionado']),
 (14, 'Accesorio para celular', 'm', 12000, 90000, ['celular', 'accesorios', 'tecnologia'], [C], 'phonecase', 'p', 'Compatible con la mayoría de modelos.',
  ['forro personalizado', 'vidrio templado', 'cargador rápido', 'cable USB-C', 'power bank', 'soporte para carro', 'popsocket']),
 (14, 'Reloj inteligente', 'm', 89000, 450000, ['smartwatch', 'reloj', 'tecnologia'], [C, G, P, M], 'smartwatch', 'p', 'Mide pasos, sueño y ritmo cardiaco.',
  ['deportivo', 'para dama', 'para niños con GPS', 'con llamadas', 'banda fitness']),
 (14, 'Parlante', 'm', 49000, 380000, ['parlante', 'bafle', 'tecnologia', 'musica'], [C, P, G], 'speaker', 'p', 'Sonido potente.',
  ['bluetooth pequeño', 'con luces', 'resistente al agua', 'para fiesta', 'con micrófono karaoke']),
 (14, 'Reparación', 'f', 25000, 250000, ['reparacion', 'servicio tecnico', 'celular', 'tecnologia'], [], 'repair', 's', 'Diagnóstico gratis.',
  ['de pantalla de celular', 'de batería', 'de puerto de carga', 'de software', 'de consola']),

 # ---------------- Comidas rápidas (16)
 (16, 'Hamburguesa', 'f', 15000, 35000, ['hamburguesa', 'comida rapida'], [], 'burger', 'p', 'Pan artesanal y carne a la parrilla.',
  ['doble carne', 'con tocineta', 'de pollo', 'ranchera', 'vegetariana', 'hawaiana', 'mexicana', 'combo con papas']),
 (16, 'Perro caliente', 'm', 9000, 22000, ['perro caliente', 'comida rapida', 'hot dog'], [], 'hotdog', 'p', 'Con todas las salsas.',
  ['sencillo', 'americano', 'suizo', 'ranchero', 'con tocineta', 'combo']),
 (16, 'Pizza', 'f', 18000, 65000, ['pizza', 'comida rapida'], [C], 'pizza', 'p', 'Masa delgada horneada al momento.',
  ['hawaiana', 'pepperoni', 'mexicana', 'de pollo con champiñones', 'vegetariana', 'de la casa', 'personal', 'familiar']),
 (16, 'Salchipapa', 'f', 12000, 35000, ['salchipapa', 'comida rapida', 'papas'], [], 'fries', 'p', 'Papas crocantes y salsas.',
  ['sencilla', 'mixta', 'ranchera', 'familiar', 'con queso gratinado']),
 (16, 'Arepa rellena', 'f', 8000, 20000, ['arepa', 'comida rapida'], [], 'arepa', 'p', 'Arepa asada en el momento.',
  ['de pollo', 'de carne', 'mixta', 'de queso', 'reina pepiada', 'con chicharrón']),
 (16, 'Pollo', 'm', 15000, 55000, ['pollo', 'asadero', 'comida rapida'], [], 'friedchicken', 'p', 'Jugoso y bien sazonado.',
  ['asado entero', 'medio asado', 'apanado', 'alitas BBQ', 'broaster', 'nuggets']),
 (16, 'Sushi', 'm', 22000, 75000, ['sushi', 'comida japonesa', 'comida rapida'], [A, AN], 'sushi', 'p', 'Rollos preparados al momento.',
  ['roll California', 'roll de salmón', 'tabla para dos', 'tempura', 'roll acevichado']),

 # ---------------- Cervezas y licores (17)
 (17, 'Cerveza', 'f', 6000, 60000, ['cerveza', 'licor', 'bebida alcoholica'], [EL, P, C], 'beer', 'p', 'Solo para mayores de edad.',
  ['artesanal rubia', 'artesanal roja', 'negra', 'IPA', 'six pack', 'kit degustación', 'michelada']),
 (17, 'Licor', 'm', 45000, 250000, ['licor', 'bebida alcoholica', 'aguardiente', 'ron', 'vino'], [P, N, C, AN], 'wine', 'p', 'Solo para mayores de edad.',
  ['vino tinto', 'vino espumoso', 'aguardiente', 'ron añejo', 'whisky', 'tequila', 'crema de whisky', 'kit de vino con copas']),

 # ---------------- Panadería (18)
 (18, 'Pan', 'm', 1500, 18000, ['pan', 'panaderia'], [], 'bread', 'p', 'Horneado cada mañana.',
  ['de bono', 'de queso', 'aliñado', 'integral', 'croissant', 'mogolla', 'roscón de arequipe', 'pan francés', 'almojábana', 'buñuelos']),
 (18, 'Ancheta de panadería', 'f', 35000, 90000, ['ancheta', 'panaderia', 'regalo'], [N, M, P], 'pastry', 'p', 'Pan y amasijos para compartir.',
  ['navideña', 'de desayuno', 'de amasijos', 'con café']),

 # ---------------- Frutas y mercado (19)
 (19, 'Fruta', 'f', 3000, 25000, ['frutas', 'mercado', 'fresco'], [], 'fruit', 'p', 'Fresca del campo.',
  ['canasta mixta', 'fresas', 'mango', 'aguacate', 'banano', 'piña', 'maracuyá', 'mandarina', 'uvas']),
 (19, 'Mercado', 'm', 25000, 150000, ['mercado', 'verduras', 'canasta'], [], 'vegetables', 'p', 'Lo llevamos a tu casa.',
  ['de verduras', 'familiar', 'de la semana', 'orgánico', 'de granos']),
 (19, 'Ancheta de frutas', 'f', 45000, 120000, ['ancheta', 'frutas', 'regalo', 'saludable'], [M, C, A], 'fruitbasket', 'p', 'Canasta decorada para regalar.',
  ['tropical', 'con chocolates', 'con vino', 'saludable']),

 # ---------------- Heladería y postres (20)
 (20, 'Helado', 'm', 5000, 35000, ['helado', 'postre'], [C], 'icecream', 'p', 'Artesanal y cremoso.',
  ['de paleta', 'banana split', 'copa', 'litro', 'de yogur', 'en cono', 'de fresa', 'de chocolate']),
 (20, 'Fresas con crema', 'fp', 9000, 25000, ['fresas con crema', 'postre'], [A, C], 'strawberries', 'p', 'Fresas frescas y crema batida.',
  ['clásicas', 'con helado', 'con chocolate', 'grandes', 'con queso']),
 (20, 'Waffle', 'm', 12000, 28000, ['waffle', 'postre'], [A], 'waffle', 'p', 'Con frutas y salsas.',
  ['con helado', 'de Nutella', 'con frutas', 'salado']),

 # ---------------- Comida típica (21)
 (21, 'Plato típico', 'm', 12000, 40000, ['comida tipica', 'colombiana', 'plato'], [], 'colombianfood', 'p', 'Sabor tradicional de Norte de Santander.',
  ['bandeja paisa', 'mute santandereano', 'cabrito', 'tamal', 'arepa ocañera', 'pepitoria', 'sobrebarriga', 'chicharrón con yuca', 'empanadas x5', 'hayacas']),

 # ---------------- Deportes y gimnasio (22)
 (22, 'Plan de gimnasio', 'm', 50000, 300000, ['gimnasio', 'entrenamiento', 'deporte'], [C], 'gym', 's', 'Incluye valoración física.',
  ['mensual', 'trimestral', 'con entrenador personal', 'para pareja', 'día de prueba', 'estudiantil']),
 (22, 'Clase', 'f', 15000, 120000, ['clase', 'deporte', 'ejercicio'], [], 'yoga', 's', 'Grupos pequeños.',
  ['de yoga', 'de rumba', 'de spinning', 'de boxeo', 'de natación', 'de pilates', 'funcional']),
 (22, 'Implemento deportivo', 'm', 20000, 250000, ['deporte', 'implementos', 'gimnasio'], [C, P], 'dumbbells', 'p', 'Para entrenar en casa.',
  ['mancuernas', 'balón de fútbol', 'tapete de yoga', 'bandas elásticas', 'guantes de boxeo', 'lazo', 'balón de baloncesto']),

 # ---------------- Papelería (23)
 (23, 'Agenda', 'f', 18000, 65000, ['agenda', 'papeleria', 'cuaderno'], [C, G, CO], 'notebook', 'p', 'Personalizable con tu nombre.',
  ['2027', 'personalizada', 'ejecutiva', 'de pasta dura', 'planner semanal']),
 (23, 'Útiles', 'mp', 3000, 85000, ['utiles escolares', 'papeleria'], [], 'stationery', 'p', 'Para el colegio y la universidad.',
  ['kit escolar', 'colores x24', 'cuadernos x5', 'marcadores', 'resaltadores', 'calculadora científica']),
 (23, 'Impresión', 'f', 500, 60000, ['impresion', 'papeleria', 'copias'], [], 'printing', 's', 'Listas el mismo día.',
  ['a color', 'de fotos', 'de planos', 'de tarjetas', 'anillado', 'empastado']),

 # ---------------- Fotografía y eventos (24)
 (24, 'Sesión de fotos', 'f', 80000, 450000, ['fotografia', 'sesion de fotos', 'evento'], [C, G, AN, M], 'photographer', 's', 'Incluye fotos editadas en digital.',
  ['de pareja', 'familiar', 'de grado', 'de embarazo', 'de quinceañera', 'de producto', 'de mascota']),
 (24, 'Decoración de evento', 'f', 120000, 900000, ['decoracion', 'evento', 'fiesta'], [C, G, AN], 'party', 's', 'Montaje y desmontaje incluidos.',
  ['de cumpleaños', 'de baby shower', 'de grado', 'de boda', 'de primera comunión', 'temática infantil']),
 (24, 'Cubrimiento en video', 'm', 250000, 1200000, ['video', 'evento', 'filmacion'], [AN, G, C], 'videocamera', 's', 'Entrega editada en una semana.',
  ['de boda', 'de quinceañera', 'con dron', 'de grado']),

 # ---------------- Servicios del hogar (25)
 (25, 'Servicio', 'm', 30000, 250000, ['servicio', 'hogar', 'tecnico'], [], 'tools', 's', 'Técnicos de confianza en Ocaña.',
  ['de plomería', 'de electricidad', 'de pintura', 'de aseo por días', 'de mantenimiento de aire acondicionado', 'de cerrajería', 'de fumigación', 'de jardinería', 'de instalación de TV']),

 # ---------------- Salud y bienestar (26)
 (26, 'Masaje', 'm', 50000, 150000, ['masaje', 'spa', 'bienestar', 'relajacion'], [ELLA, M, C, AN], 'massage', 's', 'Sesión de 60 minutos.',
  ['relajante', 'con piedras calientes', 'descontracturante', 'reductor', 'para pareja', 'prenatal']),
 (26, 'Consulta', 'f', 40000, 120000, ['salud', 'consulta', 'bienestar'], [], 'doctor', 's', 'Agenda por WhatsApp.',
  ['de nutrición', 'de fisioterapia', 'de psicología', 'de odontología', 'de medicina general']),
 (26, 'Día de spa', 'm', 90000, 280000, ['spa', 'bienestar', 'regalo', 'relajacion'], [ELLA, M, C, A, AN], 'spa', 's', 'El regalo perfecto para consentir.',
  ['completo', 'para mamá', 'para pareja', 'express']),

 # ---------------- Juguetes y niños (27)
 (27, 'Juguete', 'm', 20000, 250000, ['juguete', 'niños', 'regalo'], [C, N], 'toys', 'p', 'Para jugar y aprender.',
  ['de armar', 'muñeca', 'carro a control remoto', 'didáctico de madera', 'rompecabezas', 'peluche interactivo', 'cocina de juguete', 'pista de carros', 'set de dinosaurios', 'juego de mesa']),
 (27, 'Ropa infantil', 'f', 25000, 90000, ['ropa infantil', 'niños', 'ropa'], [C, N], 'kids', 'p', 'Tallas de 2 a 12 años.',
  ['conjunto', 'vestido de niña', 'pijama', 'disfraz', 'camiseta estampada', 'sudadera']),

 # ---------------- Lavandería (30)
 (30, 'Lavado', 'm', 8000, 60000, ['lavanderia', 'lavado', 'ropa'], [], 'laundry', 's', 'Recogemos y entregamos.',
  ['por kilo', 'de edredón', 'en seco', 'de tenis', 'de cortinas', 'planchado por prenda']),

 # ---------------- Veterinaria (31)
 (31, 'Servicio veterinario', 'm', 25000, 200000, ['veterinaria', 'mascotas', 'salud animal'], [], 'veterinarian', 's', 'Médicos veterinarios titulados.',
  ['consulta', 'vacunación', 'baño y peluquería', 'esterilización', 'guardería por día', 'desparasitación', 'urgencias']),

 # ---------------- Computadores y oficina (32)
 (32, 'Portátil', 'm', 1200000, 3800000, ['portatil', 'computador', 'laptop', 'tecnologia'], [G, C], 'laptop', 'p', 'Con garantía y office.',
  ['para estudiante', 'gamer', 'Lenovo', 'HP', 'Asus', 'para diseño']),
 (32, 'Accesorio de computador', 'm', 15000, 350000, ['computador', 'accesorios', 'oficina', 'tecnologia'], [G], 'keyboard', 'p', 'Envío a domicilio.',
  ['mouse inalámbrico', 'teclado mecánico', 'monitor 24"', 'diadema con micrófono', 'cámara web', 'memoria USB', 'disco duro externo', 'base refrigerante']),
 (32, 'Silla de oficina', 'f', 250000, 900000, ['silla', 'oficina', 'muebles'], [], 'officechair', 'p', 'Ergonómica.',
  ['ergonómica', 'gamer', 'ejecutiva', 'de malla']),

 # ---------------- Motos y bicicletas (33)
 (33, 'Bicicleta', 'f', 450000, 2500000, ['bicicleta', 'ciclismo'], [C, N], 'bicycle', 'p', 'Revisada y lista para rodar.',
  ['de montaña', 'de ruta', 'urbana', 'eléctrica', 'para niño', 'plegable']),
 (33, 'Repuesto y accesorio', 'm', 15000, 380000, ['moto', 'bicicleta', 'repuestos', 'accesorios'], [], 'motorcycle', 'p', 'Originales y genéricos.',
  ['casco certificado', 'guantes', 'impermeable', 'luces LED', 'candado', 'llantas', 'kit de arrastre', 'aceite']),
 (33, 'Mantenimiento', 'm', 30000, 250000, ['taller', 'mantenimiento', 'moto', 'bicicleta'], [], 'mechanic', 's', 'Revisión completa.',
  ['de moto', 'de bicicleta', 'cambio de aceite', 'sincronización']),

 # ---------------- Mariscos (34)
 (34, 'Plato de mar', 'm', 25000, 85000, ['mariscos', 'pescado', 'comida de mar'], [AN, A], 'seafood', 'p', 'Pescado fresco traído de la costa.',
  ['mojarra frita', 'cazuela de mariscos', 'ceviche', 'arroz con camarones', 'filete de salmón', 'pargo rojo', 'camarones al ajillo']),

 # ---------------- Comida saludable (35)
 (35, 'Bowl', 'm', 16000, 32000, ['saludable', 'bowl', 'fit', 'ensalada'], [], 'salad', 'p', 'Ingredientes frescos y balanceados.',
  ['de pollo', 'poke de atún', 'de quinoa', 'vegano', 'açaí', 'ensalada césar', 'wrap integral', 'de salmón']),

 # ---------------- Comida mexicana (36)
 (36, 'Plato mexicano', 'm', 14000, 45000, ['comida mexicana', 'tacos', 'mexicana'], [], 'tacos', 'p', 'Sabor mexicano en Ocaña.',
  ['tacos al pastor', 'burrito', 'quesadilla', 'nachos', 'enchiladas', 'fajitas', 'tacos de birria']),

 # ---------------- Bebés y maternidad (38)
 (38, 'Artículo para bebé', 'm', 15000, 380000, ['bebe', 'maternidad', 'recien nacido'], [M, C], 'baby', 'p', 'Para los primeros meses.',
  ['ajuar', 'pañalera', 'body x3', 'cobija', 'tetero', 'coche', 'cuna', 'set de baño', 'mordedor', 'canasta baby shower']),

 # ---------------- Clases y cursos (39)
 (39, 'Curso', 'm', 60000, 450000, ['curso', 'clases', 'aprender'], [C, G], 'classroom', 's', 'Cupos limitados.',
  ['de inglés', 'de guitarra', 'de piano', 'de canto', 'de dibujo', 'de programación', 'de repostería', 'de maquillaje', 'de Excel', 'preicfes']),

 # ---------------- Navidad y decoración (40)
 (40, 'Decoración navideña', 'f', 10000, 350000, ['navidad', 'decoracion', 'diciembre'], [N], 'christmas', 'p', 'Para llenar tu casa de navidad.',
  ['árbol de 1.80 m', 'pesebre', 'luces LED', 'corona para puerta', 'bolas x12', 'calcetín personalizado', 'muñeco de nieve', 'mantel navideño']),

 # ---------------- Óptica (41)
 (41, 'Gafas', 'fp', 60000, 450000, ['gafas', 'lentes', 'optica'], [C], 'glasses', 'p', 'Montura y lentes formulados.',
  ['de sol', 'formuladas', 'con filtro azul', 'para niño', 'polarizadas', 'deportivas']),
 (41, 'Examen visual', 'm', 0, 40000, ['optometria', 'examen visual', 'optica'], [], 'optometry', 's', 'Con optómetra.',
  ['completo', 'para niños', 'de lentes de contacto']),

 # ---------------- Ferretería (42)
 (42, 'Herramienta', 'f', 15000, 450000, ['herramienta', 'ferreteria', 'construccion'], [P], 'hammer', 'p', 'Marcas de confianza.',
  ['taladro', 'juego de destornilladores', 'martillo', 'pulidora', 'caja de herramientas', 'escalera', 'flexómetro', 'llave inglesa']),
 (42, 'Material', 'm', 3000, 120000, ['material', 'ferreteria', 'construccion'], [], 'paint', 'p', 'Para tu obra o reparación.',
  ['pintura galón', 'cemento', 'tubería PVC', 'cable eléctrico', 'bombillos LED', 'silicona']),

 # ---------------- Muebles (43)
 (43, 'Mueble', 'm', 150000, 2500000, ['mueble', 'hogar', 'muebles'], [AN], 'furniture', 'p', 'Fabricado en madera local.',
  ['sofá', 'comedor', 'cama doble', 'escritorio', 'mesa de centro', 'repisa', 'clóset', 'silla mecedora', 'nochero']),

 # ---------------- Turismo (44)
 (44, 'Plan turístico', 'm', 50000, 900000, ['turismo', 'viaje', 'paseo'], [AN, C, A], 'travel', 's', 'Con guía local.',
  ['a la Playa de Belén', 'al Santuario de la Torcoroma', 'al Catatumbo', 'de fin de semana', 'para pareja', 'a Cúcuta', 'a la costa', 'de senderismo']),

 # ---------------- Diseño y marketing (45)
 (45, 'Servicio de diseño', 'm', 50000, 900000, ['diseño', 'marketing', 'publicidad', 'emprendedores'], [CO], 'design', 's', 'Para hacer crecer tu negocio.',
  ['de logo', 'de manejo de redes', 'de página web', 'de fotos de producto', 'de tarjetas de presentación', 'de video para redes']),

 # ---------------- Lavado de carros (46)
 (46, 'Lavado de vehículo', 'm', 12000, 120000, ['lavado', 'carro', 'moto', 'vehiculos'], [], 'carwash', 's', 'Atención rápida.',
  ['general de carro', 'de moto', 'tapicería', 'con polichada', 'de motor', 'cerámico']),
]

# Negocios nuevos: (categoría, nombre, barrio, color, nombre dueño, apellido, descripción)
NEG = [
 (9, 'Boutique Valentina', 'Centro', '#C2185B', 'Valentina', 'Quintero', 'Ropa femenina a la moda: blusas, vestidos, jeans y accesorios.'),
 (9, 'Moda Urbana Ocaña', 'La Primavera', '#37474F', 'Kevin', 'Ascanio', 'Ropa urbana para hombre y mujer: camisetas, jeans, chaquetas y gorras.'),
 (9, 'Tienda Mía Closet', 'Santa Clara', '#AD1457', 'Daniela', 'Pacheco', 'Prendas femeninas, pijamas y ropa deportiva.'),
 (9, 'Caballero Elegante', 'Centro', '#1A237E', 'Andrés', 'Ropero', 'Camisas, pantalones y accesorios para hombre.'),
 (9, 'Almacén El Regalo Fashion', 'El Carmen', '#6A1B9A', 'Yeimy', 'Carrascal', 'Ropa, bolsos y accesorios listos para regalar.'),
 (28, 'Calzado Paso Firme', 'Centro', '#5D4037', 'Hernán', 'Pérez', 'Zapatos, tenis y botas para toda la familia.'),
 (28, 'Tenis Club Ocaña', 'Cristo Rey', '#263238', 'Sebastián', 'Navarro', 'Tenis urbanos y deportivos.'),
 (29, 'Joyas Esmeralda', 'Centro', '#00695C', 'Natalia', 'Ascanio', 'Joyería en plata y oro laminado con empaque de regalo.'),
 (29, 'Detalles Brillantes', 'San Agustín', '#B8860B', 'Laura', 'Sanjuán', 'Bisutería artesanal y relojes.'),
 (37, 'Aromas del Mundo', 'Centro', '#4A148C', 'Camilo', 'Quintero', 'Perfumes, body splash y kits de regalo.'),
 (1, 'Detalles con Amor', 'La Ondina', '#D81B60', 'Mariana', 'Rizo', 'Desayunos sorpresa, cajas de regalo y globos.'),
 (1, 'Floristería Las Rosas', 'Centro', '#C62828', 'Gloria', 'Arévalo', 'Ramos y arreglos florales con entrega el mismo día.'),
 (2, 'Chocolatería Cacao Ocañero', 'El Tejarito', '#4E342E', 'Fernando', 'Torrado', 'Chocolates artesanales y cajas para regalar.'),
 (3, 'Tortas Mi Antojo', 'Santa Clara', '#F06292', 'Diana', 'Lobo', 'Tortas personalizadas, cupcakes y postres.'),
 (4, 'Glamour Spa de Uñas', 'Centro', '#EC407A', 'Paola', 'Barbosa', 'Uñas, cejas, pestañas y maquillaje.'),
 (4, 'Salón Bella Ocaña', 'La Piñuela', '#8E24AA', 'Liliana', 'Jácome', 'Peluquería, maquillaje y tratamientos faciales.'),
 (5, 'Manos Wayuu', 'Centro', '#E65100', 'Rosa', 'Epieyú', 'Mochilas y artesanías tejidas a mano.'),
 (6, 'Casa Bonita Deco', 'Villa Paraíso', '#795548', 'Andrea', 'Claro', 'Velas, cojines, cuadros y decoración para el hogar.'),
 (7, 'Ositos y Más', 'Centro', '#F48FB1', 'Lina', 'Vergel', 'Peluches, amigurumis y cobijas.'),
 (8, 'Tostadores de Ocaña', 'El Retiro', '#6D4C41', 'Julián', 'Sanguino', 'Café de origen y kits cafeteros.'),
 (10, 'Barbería Los Parceros', 'Cristo Rey', '#212121', 'Brayan', 'Ortega', 'Cortes, barba y combos para caballero.'),
 (11, 'Mundo Mascota', 'La Primavera', '#43A047', 'Tatiana', 'Durán', 'Concentrados, accesorios y snacks para mascotas.'),
 (13, 'Jardín Secreto', 'El Llanito', '#2E7D32', 'Marcela', 'Ibáñez', 'Plantas, suculentas y materas.'),
 (14, 'Digital Store Ocaña', 'Centro', '#1565C0', 'Esteban', 'Galvis', 'Celulares, audífonos, relojes inteligentes y accesorios.'),
 (16, 'La Esquina del Sabor', 'La Gloria', '#E53935', 'Jhon', 'Rincón', 'Hamburguesas, perros, pizzas y salchipapas.'),
 (16, 'Pizzería Bella Napoli', 'Centro', '#D84315', 'Mauricio', 'Peñaranda', 'Pizzas artesanales y comidas rápidas.'),
 (17, 'Licorera La 11', 'Centro', '#4E342E', 'Óscar', 'Pallares', 'Vinos, licores y cervezas. Venta solo a mayores de edad.'),
 (18, 'Panadería El Trigal', 'Santa Clara', '#A1887F', 'Ramiro', 'Quintana', 'Pan recién horneado todos los días.'),
 (19, 'Fruver La Cosecha', 'Mercado', '#558B2F', 'Edilma', 'Guerrero', 'Frutas, verduras y anchetas.'),
 (20, 'Helados La Fresa', 'Centro', '#EF5350', 'Karen', 'Contreras', 'Helados, fresas con crema y waffles.'),
 (22, 'Power Gym', 'La Primavera', '#FF6F00', 'Yesid', 'Carvajal', 'Gimnasio, clases grupales e implementos.'),
 (23, 'Papelería Creativa', 'Centro', '#3949AB', 'Sandra', 'Velásquez', 'Agendas, útiles e impresiones.'),
 (24, 'Eventos Mágicos', 'El Carmen', '#7B1FA2', 'Johana', 'Amaya', 'Decoración de eventos, fotografía y video.'),
 (26, 'Relax Spa Ocaña', 'Villa Paraíso', '#00897B', 'Claudia', 'Pinzón', 'Masajes, días de spa y bienestar.'),
 (27, 'Mundo Infantil', 'Centro', '#FBC02D', 'Viviana', 'Sarmiento', 'Juguetes y ropa para niños.'),
 (32, 'CompuOcaña', 'Centro', '#455A64', 'Ricardo', 'Manosalva', 'Portátiles, accesorios y sillas de oficina.'),
 (33, 'Moto Repuestos Ocaña', 'La Ondina', '#BF360C', 'Wilmer', 'Bayona', 'Repuestos, cascos y mantenimiento de motos y bicis.'),
 (38, 'Mi Bebé Feliz', 'Santa Clara', '#81D4FA', 'Yuliana', 'Trigos', 'Artículos para bebé y baby shower.'),
 (39, 'Centro de Formación Avanza', 'Centro', '#00838F', 'Mónica', 'Lázaro', 'Cursos de idiomas, música, programación y más.'),
 (41, 'Óptica Mirada', 'Centro', '#0277BD', 'Gustavo', 'Picón', 'Gafas, lentes y exámenes visuales.'),
 (42, 'Ferretería La Llave', 'El Tejarito', '#F57F17', 'Álvaro', 'Navarro', 'Herramientas y materiales de construcción.'),
 (43, 'Muebles La Ceiba', 'Las Llanadas', '#8D6E63', 'Héctor', 'Jaime', 'Muebles en madera hechos en Ocaña.'),
]

COLORES = {
 'f': ['negra', 'blanca', 'azul', 'beige', 'rosada', 'roja', 'verde', 'gris', 'vinotinto', 'café', 'lila', 'amarilla'],
 'm': ['negro', 'blanco', 'azul', 'beige', 'rosado', 'rojo', 'verde', 'gris', 'vinotinto', 'café', 'lila', 'amarillo'],
 'fp': ['negras', 'blancas', 'azules', 'beige', 'rosadas', 'rojas', 'verdes', 'grises', 'vinotinto', 'café', 'lila', 'amarillas'],
 'mp': ['negros', 'blancos', 'azules', 'beige', 'rosados', 'rojos', 'verdes', 'grises', 'vinotinto', 'café', 'lila', 'amarillos'],
}
CON_COLOR = {9, 28, 29}   # en estas categorías cada variante sale en dos colores

items = []
for (cat, base, gen, pmin, pmax, tags, ocs, img, tipo, frase, mods) in I:
    items.append({'cat': cat, 'base': base, 'pmin': pmin, 'pmax': pmax, 'tags': tags, 'ocs': ocs, 'img': img,
                  'tipo': 'servicio' if tipo == 's' else 'producto', 'frase': frase, 'mods': mods,
                  'colores': COLORES[gen] if cat in CON_COLOR else []})
negocios = [{'cat': c, 'nombre': n, 'barrio': b, 'color': col, 'dn': dn, 'da': da, 'desc': d} for (c, n, b, col, dn, da, d) in NEG]

if __name__ == '__main__':
    out = pathlib.Path(__file__).with_suffix('.json')
    out.write_text(json.dumps({'items': items, 'negocios': negocios}, ensure_ascii=False))
    n = sum(len(i['mods']) * (2 if i['colores'] else 1) for i in items)
    print(len(items), 'tipos de producto,', n, 'productos,', len(negocios), 'negocios nuevos ->', out)
