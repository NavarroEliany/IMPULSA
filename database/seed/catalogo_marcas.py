"""Productos de marcas reconocidas: maquillaje y skin care (colombianas y coreanas), cuidado capilar y corporal,
y perfumería (árabes, de diseñador, de nicho y lociones 1.1 de inspiración).

Genera database/seed/catalogo_marcas.json con el mismo formato de catalogo_masivo.json, para cargarlo con
public.cargar_catalogo_masivo(jsonb). En `colores` van los tonos: cada producto sale en tres tonos distintos.
"""
import json, pathlib

C, M, P, A, N, AN, G = 'Cumpleaños', 'Día de la Madre', 'Día del Padre', 'Amor y Amistad', 'Navidad', 'Aniversario', 'Grados'
ELLA, EL = 'Para ella', 'Para él'
MQ = 47     # Maquillaje y skin care
PF = 37     # Perfumería

COL = ['Atenea', 'Purpure', 'Lluvia de Estrellas', 'Bloomshell', 'Girly', 'Kaba', 'Vogue', 'Samy']
INT = ["Maybelline", "L'Oréal", 'Revlon']
PIEL = ['tono porcelana', 'tono claro', 'tono beige', 'tono medio', 'tono canela', 'tono miel', 'tono trigueño', 'tono moreno']
LABIOS = ['rojo clásico', 'nude', 'rosa palo', 'vino', 'coral', 'fucsia', 'chocolate', 'malva']
MEJILLA = ['rosa', 'durazno', 'coral', 'terracota', 'malva', 'bronce']
UNAS = ['rojo', 'nude', 'blanco', 'negro', 'rosa', 'vinotinto', 'lila', 'dorado']
MAQ_OCS = [ELLA, C, M, A]

# (categoría, producto, precio mín, precio máx, etiquetas, ocasiones, foto, frase, marcas o variantes, tonos)
I = [
 # ---------- Maquillaje
 (MQ, 'Base líquida', 22000, 85000, ['base', 'base liquida', 'maquillaje', 'rostro'], MAQ_OCS, 'foundation', 'Cobertura media a alta, acabado natural.', COL + INT, PIEL),
 (MQ, 'Corrector', 15000, 55000, ['corrector', 'ojeras', 'maquillaje'], MAQ_OCS, 'concealer', 'Cubre ojeras y manchas sin cuartearse.', COL + INT, PIEL),
 (MQ, 'Polvo compacto', 18000, 60000, ['polvo', 'polvo compacto', 'maquillaje', 'sellar'], MAQ_OCS, 'makeup', 'Controla el brillo todo el día.', COL + INT, PIEL),
 (MQ, 'Labial mate', 12000, 48000, ['labial', 'labial mate', 'maquillaje', 'labios'], MAQ_OCS, 'lipstick', 'Larga duración, no reseca.', COL + INT, LABIOS),
 (MQ, 'Labial líquido', 14000, 52000, ['labial', 'labial liquido', 'maquillaje', 'labios'], MAQ_OCS, 'lipstick', 'Color intenso que dura hasta 12 horas.', COL + INT, LABIOS),
 (MQ, 'Brillo labial', 10000, 38000, ['gloss', 'brillo labial', 'maquillaje', 'labios'], MAQ_OCS, 'lipgloss', 'Efecto jugoso con aroma suave.', COL, LABIOS),
 (MQ, 'Tinta para labios', 12000, 35000, ['tinta', 'tint', 'labios', 'maquillaje'], MAQ_OCS, 'lipgloss', 'Color natural que se funde con tus labios.', ['Bioaqua', 'Girly', 'Kaba', 'Purpure', 'Bloomshell', 'Atenea'], LABIOS),
 (MQ, 'Pestañina', 15000, 65000, ['pestañina', 'mascara', 'pestañas', 'maquillaje'], MAQ_OCS, 'mascara', 'Alarga y da volumen sin grumos.', COL + INT + ['Atenea a prueba de agua', 'Lluvia de Estrellas volumen'], []),
 (MQ, 'Delineador', 10000, 42000, ['delineador', 'ojos', 'maquillaje'], MAQ_OCS, 'eyeliner', 'Trazo preciso a prueba de agua.', COL + INT, []),
 (MQ, 'Paleta de sombras', 25000, 120000, ['sombras', 'paleta', 'ojos', 'maquillaje'], MAQ_OCS, 'eyeshadow', 'Tonos mate y brillantes muy pigmentados.', COL + INT + ['Atenea nude', 'Purpure 18 tonos', 'Bloomshell tierra', 'Lluvia de Estrellas glitter'], []),
 (MQ, 'Rubor', 14000, 55000, ['rubor', 'mejillas', 'maquillaje'], MAQ_OCS, 'blush', 'Da color natural a las mejillas.', COL + INT, MEJILLA),
 (MQ, 'Iluminador', 15000, 58000, ['iluminador', 'glow', 'maquillaje'], MAQ_OCS, 'highlighter', 'Brillo luminoso para los pómulos.', COL, []),
 (MQ, 'Primer', 18000, 70000, ['primer', 'prebase', 'maquillaje'], MAQ_OCS, 'makeup', 'Prepara la piel para que el maquillaje dure más.', COL + INT, []),
 (MQ, 'Fijador de maquillaje', 18000, 65000, ['fijador', 'setting spray', 'maquillaje'], MAQ_OCS, 'makeup', 'Mantiene el maquillaje intacto todo el día.', COL + ['Bioaqua'], []),
 (MQ, 'Set de brochas', 25000, 110000, ['brochas', 'pinceles', 'maquillaje'], MAQ_OCS, 'makeupbrush', 'Cerdas suaves que no sueltan pelo.', ['Lluvia de Estrellas x12', 'Atenea x10', 'Girly x7', 'Bloomshell x15', 'Purpure profesional', 'Samy x5'], []),
 (MQ, 'Esponja de maquillaje', 6000, 25000, ['esponja', 'beauty blender', 'maquillaje'], MAQ_OCS, 'makeup', 'Difumina sin desperdiciar producto.', ['Lluvia de Estrellas', 'Girly', 'Atenea', 'Bloomshell', 'Kaba x3'], []),
 (MQ, 'Kit para cejas', 15000, 55000, ['cejas', 'gel de cejas', 'lapiz de cejas', 'maquillaje'], MAQ_OCS, 'eyebrow', 'Cejas definidas y peinadas todo el día.', COL + INT, []),
 (MQ, 'Kit de maquillaje', 60000, 250000, ['kit de maquillaje', 'maquillaje', 'regalo'], MAQ_OCS + [N, G], 'makeup', 'Todo lo necesario en una sola caja de regalo.', ['Atenea completo', 'Lluvia de Estrellas regalo', 'Purpure profesional', 'Girly juvenil', 'Bloomshell básico', 'Kaba día a día'], []),
 (MQ, 'Esmalte', 6000, 22000, ['esmalte', 'uñas', 'maquillaje'], MAQ_OCS, 'nailpolish', 'Color brillante de secado rápido.', ['Masglo', 'Vogue', 'Girly', 'Bloomshell', 'Anyeluz uñas'], UNAS),

 # ---------- Skin care (coreano y dermatológico)
 (MQ, 'Sérum', 22000, 120000, ['serum', 'skin care', 'skincare', 'rostro', 'piel'], MAQ_OCS, 'serum', 'Rutina de cuidado facial para todo tipo de piel.',
  ['Bioaqua ácido hialurónico', 'Bioaqua vitamina C', 'The Ordinary niacinamida', 'COSRX Snail 96', 'Some By Mi AHA BHA', 'Skin1004 centella', 'Beauty of Joseon arroz', 'Kaba vitamina C', 'Anyeluz facial', "L'Oréal Revitalift"], []),
 (MQ, 'Limpiador facial', 18000, 95000, ['limpiador', 'skin care', 'skincare', 'rostro'], MAQ_OCS, 'skincare', 'Limpia sin resecar la piel.',
  ['Cetaphil', 'CeraVe espumoso', 'COSRX Low pH', 'Bioaqua de arroz', 'Neutrogena', 'La Roche-Posay Effaclar', 'Kaba', 'Some By Mi'], []),
 (MQ, 'Protector solar', 25000, 120000, ['protector solar', 'bloqueador', 'skin care', 'skincare', 'sol'], MAQ_OCS, 'sunscreen', 'Protección alta contra el sol de Ocaña.',
  ['Isdin Fusion Water', 'La Roche-Posay Anthelios', 'Beauty of Joseon Relief Sun', 'Bioaqua SPF 50', 'Skin1004 centella', 'Neutrogena', 'Eucerin', 'Kaba con color'], []),
 (MQ, 'Crema hidratante facial', 20000, 110000, ['crema facial', 'hidratante', 'skin care', 'skincare'], MAQ_OCS, 'skincare', 'Hidratación ligera que no deja la piel grasosa.',
  ['CeraVe', 'Cetaphil', 'Neutrogena Hydro Boost', 'Bioaqua colágeno', 'Laneige Water Bank', 'COSRX Snail', 'Kaba', 'Anyeluz facial'], []),
 (MQ, 'Mascarilla facial', 5000, 45000, ['mascarilla', 'skin care', 'skincare', 'coreano'], MAQ_OCS, 'facemask', 'Piel suave y luminosa en 15 minutos.',
  ['Bioaqua de arroz', 'Bioaqua de aguacate', 'Bioaqua de colágeno x10', 'Some By Mi', 'Mediheal', 'Garnier', 'Laneige para labios', 'Bioaqua de carbón'], []),
 (MQ, 'Contorno de ojos', 18000, 85000, ['contorno de ojos', 'ojeras', 'skin care', 'skincare'], MAQ_OCS, 'skincare', 'Reduce ojeras y bolsas.',
  ['Bioaqua', 'The Ordinary cafeína', 'Kaba', 'Garnier', "L'Oréal", 'Beauty of Joseon'], []),
 (MQ, 'Tónico facial', 18000, 90000, ['tonico', 'skin care', 'skincare'], MAQ_OCS, 'skincare', 'Equilibra y prepara la piel.',
  ['COSRX AHA/BHA', 'Bioaqua', 'Skin1004 centella', 'Some By Mi', 'Thayers', 'The Ordinary glicólico'], []),
 (MQ, 'Parches para granitos', 8000, 35000, ['parches', 'acne', 'granitos', 'skin care'], MAQ_OCS, 'skincare', 'Secan los granitos durante la noche.', ['COSRX', 'Bioaqua', 'Some By Mi', 'Kaba'], []),
 (MQ, 'Kit de rutina coreana', 60000, 220000, ['rutina coreana', 'kit', 'skin care', 'skincare', 'coreano', 'regalo'], MAQ_OCS + [N], 'skincare', 'Pasos completos de la rutina coreana.',
  ['Bioaqua x5', 'COSRX mini', 'Some By Mi 30 días', 'Skin1004 viaje', 'Beauty of Joseon básico'], []),

 # ---------- Capilar
 (MQ, 'Shampoo', 15000, 75000, ['shampoo', 'cabello', 'capilar'], [ELLA, M], 'shampoo', 'Limpia y cuida tu cabello.',
  ['Anyeluz', 'Konzil', 'Savital', 'Nutrit', 'Tío Nacho', 'Kativa', 'Lissia', "L'Oréal Elvive", 'Bioaqua'], []),
 (MQ, 'Acondicionador', 15000, 75000, ['acondicionador', 'cabello', 'capilar'], [ELLA, M], 'haircare', 'Desenreda y deja el cabello suave.',
  ['Anyeluz', 'Konzil', 'Savital', 'Nutrit', 'Tío Nacho', 'Kativa', 'Lissia', "L'Oréal Elvive"], []),
 (MQ, 'Tratamiento capilar', 20000, 95000, ['tratamiento capilar', 'mascarilla capilar', 'cabello', 'capilar'], [ELLA, M], 'haircare', 'Repara el cabello maltratado.',
  ['Anyeluz', 'Konzil', 'Kativa keratina', 'Nutrit', 'Lissia', 'Savital', 'Bioaqua'], []),
 (MQ, 'Aceite capilar', 15000, 60000, ['aceite capilar', 'cabello', 'capilar'], [ELLA, M], 'haircare', 'Brillo y control del frizz.', ['Anyeluz', 'Kativa argán', 'Konzil', 'Lissia', 'Nutrit'], []),
 (MQ, 'Termoprotector', 18000, 65000, ['termoprotector', 'cabello', 'capilar', 'plancha'], [ELLA], 'haircare', 'Protege del calor de la plancha y el secador.', ['Anyeluz', 'Konzil', 'Kativa', 'Lissia'], []),
 (MQ, 'Kit capilar', 45000, 160000, ['kit capilar', 'cabello', 'capilar', 'regalo'], [ELLA, M, C], 'haircare', 'Shampoo, acondicionador y tratamiento.', ['Anyeluz', 'Konzil', 'Kativa', 'Nutrit', 'Savital'], []),

 # ---------- Corporal
 (MQ, 'Crema corporal', 12000, 65000, ['crema corporal', 'cuerpo', 'piel', 'corporal'], [ELLA, M, C], 'bodylotion', 'Hidratación profunda con aroma suave.',
  ['Nivea', 'Dove', 'Bioaqua', 'Vaseline', 'Kaba', 'Lubriderm', 'Lluvia de Estrellas', 'Anyeluz corporal'], []),
 (MQ, 'Exfoliante corporal', 15000, 55000, ['exfoliante', 'cuerpo', 'corporal'], [ELLA, M], 'bodylotion', 'Piel suave desde la primera vez.', ['Bioaqua de café', 'Kaba', 'Anyeluz', 'Dove', 'Lluvia de Estrellas'], []),
 (MQ, 'Body mist', 20000, 95000, ['body mist', 'body splash', 'fragancia', 'corporal'], [ELLA, C, A, M], 'perfume', 'Aroma fresco para todo el día.',
  ["Victoria's Secret Bare Vanilla", "Victoria's Secret Pure Seduction", 'Bioaqua', 'Lluvia de Estrellas', 'Girly', 'Kaba', 'Bath & Body Works'], []),

 # ---------- Perfumería
 (PF, 'Perfume árabe', 150000, 360000, ['perfume', 'perfume arabe', 'original', 'fragancia', 'loción'], [C, M, P, A, AN, N], 'perfume', 'Original, sellado y con garantía.',
  ['Lattafa Yara', 'Lattafa Khamrah', 'Lattafa Asad', 'Lattafa Badee Al Oud', 'Lattafa Fakhar', 'Armaf Club de Nuit Intense', 'Afnan 9PM', 'Rasasi Hawas', 'Al Haramain Amber Oud', 'Maison Alhambra Salvo', 'Ajmal Evoke', 'Lattafa Ana Abiyedh'], []),
 (PF, 'Perfume de diseñador', 330000, 780000, ['perfume', 'original', 'diseñador', 'fragancia', 'loción'], [C, M, P, A, AN, N, G], 'perfume', 'Original con factura y caja sellada.',
  ['Dior Sauvage', 'Chanel Bleu de Chanel', 'Carolina Herrera Good Girl', 'Paco Rabanne 1 Million', 'Versace Eros', 'Jean Paul Gaultier Le Male', 'Lancôme La Vie est Belle', 'Giorgio Armani Acqua di Giò', 'YSL Libre', 'Valentino Born in Roma', 'Carolina Herrera 212 VIP', 'Hugo Boss Bottled'], []),
 (PF, 'Perfume de nicho', 850000, 1900000, ['perfume', 'original', 'nicho', 'fragancia', 'loción'], [AN, C, A], 'perfume', 'Original de nicho, para quien busca algo exclusivo.',
  ['Creed Aventus', 'Maison Francis Kurkdjian Baccarat Rouge 540', 'Tom Ford Lost Cherry', 'Parfums de Marly Layton', 'Xerjoff Erba Pura', 'Initio Oud for Greatness', 'Le Labo Santal 33'], []),
 (PF, 'Loción 1.1', 55000, 120000, ['locion', 'loción 1.1', '1.1', 'inspiracion', 'replica', 'perfume'], [C, A, M, P], 'perfume', 'Versión de inspiración (1.1) de alta fijación. No es el perfume original de la marca.',
  ['inspirada en Baccarat Rouge 540', 'inspirada en Dior Sauvage', 'inspirada en Creed Aventus', 'inspirada en Good Girl', 'inspirada en 1 Million', 'inspirada en Le Male',
   'inspirada en La Vie est Belle', 'inspirada en Acqua di Giò', 'inspirada en Libre', 'inspirada en Born in Roma', 'inspirada en Lost Cherry', 'inspirada en Erba Pura',
   'inspirada en Invictus', 'inspirada en Eros', 'inspirada en Scandal', 'inspirada en Olympéa'], []),
 (PF, 'Decant', 30000, 95000, ['decant', 'perfume', 'muestra', 'original'], [C, A], 'perfume', 'Perfume original en frasco de 10 ml para probarlo antes de comprar el grande.',
  ['Lattafa Khamrah 10 ml', 'Dior Sauvage 10 ml', 'Baccarat Rouge 540 5 ml', 'Creed Aventus 5 ml', 'Lattafa Yara 10 ml', 'Le Male 10 ml', 'Good Girl 10 ml', 'Club de Nuit 10 ml'], []),
]

NEG = [
 (MQ, 'Lumina', 'Centro', '#C2185B', 'Eliany', 'Navarro', 'Maquillaje, skin care, productos capilares y corporales de marcas colombianas y coreanas: Atenea, Purpure, Lluvia de Estrellas, Bloomshell, Anyeluz, Girly, Kaba y Bioaqua.'),
 (MQ, 'Glow Beauty Store', 'La Primavera', '#AD1457', 'Natalia', 'Rizo', 'Maquillaje y skin care para el día a día.'),
 (MQ, 'K-Beauty Ocaña', 'Santa Clara', '#EC407A', 'Sofía', 'Ascanio', 'Skin care coreano original: COSRX, Some By Mi, Skin1004, Beauty of Joseon y Bioaqua.'),
 (PF, 'Oud & Esencias', 'Centro', '#3E2723', 'Juan', 'Quintero', 'Perfumes árabes, de diseñador y de nicho originales, decants y lociones 1.1 de inspiración.'),
]

items = [{'cat': c, 'base': b, 'pmin': lo, 'pmax': hi, 'tags': t, 'ocs': o, 'img': im, 'tipo': 'producto', 'frase': fr, 'mods': mods, 'colores': tonos}
         for (c, b, lo, hi, t, o, im, fr, mods, tonos) in I]
negocios = [{'cat': c, 'nombre': n, 'barrio': b, 'color': col, 'dn': dn, 'da': da, 'desc': d} for (c, n, b, col, dn, da, d) in NEG]

if __name__ == '__main__':
    out = pathlib.Path(__file__).with_suffix('.json')
    out.write_text(json.dumps({'items': items, 'negocios': negocios}, ensure_ascii=False))
    n = sum(len(i['mods']) * (3 if i['colores'] else 1) for i in items)
    print(len(items), 'tipos,', n, 'variantes (antes de repartir entre negocios),', len(negocios), 'negocios')
