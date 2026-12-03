-- Migración 20261125011609 · catalogos_leidos_por_ia

alter table public.catalogos
  add column if not exists estado text not null default 'pendiente',
  add column if not exists encontrados integer not null default 0,
  add column if not exists nota text,
  add column if not exists leido_en timestamptz;
alter table public.catalogos drop constraint if exists catalogos_estado_chk;
alter table public.catalogos add constraint catalogos_estado_chk
  check (estado in ('pendiente','leyendo','listo','sin_productos','no_se_pudo'));

alter table public.productos
  add column if not exists catalogo_id uuid references public.catalogos(id) on delete cascade,
  add column if not exists catalogo_pagina integer;
create index if not exists productos_catalogo_idx on public.productos(catalogo_id);

create or replace view public.v_productos with (security_invoker = on) as
 SELECT p.id, p.nombre, p.descripcion, p.tipo, p.precio, p.precio_antes, p.stock, p.stock_minimo, p.por_encargo,
    p.ocasiones, p.etiquetas, p.imagenes, p.imagenes[1] AS imagen, p.destacado, (p.activo AND e.activo) AS activo,
    p.creado_en, p.busqueda, p.categoria_id, c.nombre AS categoria, c.slug AS categoria_slug, c.emoji AS categoria_emoji,
    e.id AS emprendimiento_id, e.nombre AS emprendimiento, e.slug AS emprendimiento_slug, e.verificado AS emp_verificado,
    e.barrio AS emp_barrio, e.logo_url AS emp_logo, e.color AS emp_color,
    COALESCE(r.cal, (0)::numeric) AS calificacion, COALESCE(r.n, (0)::bigint) AS num_resenas,
    pr.etiqueta AS promo, pr.titulo AS promo_titulo, pr.termina AS promo_termina,
    ((p.stock = 0) AND (NOT p.por_encargo)) AS agotado,
    p.catalogo_id, p.catalogo_pagina, ca.titulo AS catalogo_titulo, ca.url AS catalogo_url, ca.tipo AS catalogo_tipo
   FROM productos p
     JOIN emprendimientos e ON e.id = p.emprendimiento_id
     LEFT JOIN categorias c ON c.id = p.categoria_id
     LEFT JOIN catalogos ca ON ca.id = p.catalogo_id
     LEFT JOIN LATERAL ( SELECT round(avg(resenas.calificacion), 1) AS cal, count(*) AS n
           FROM resenas WHERE resenas.emprendimiento_id = e.id) r ON true
     LEFT JOIN LATERAL ( SELECT promociones.etiqueta, promociones.titulo, promociones.termina
           FROM promociones
          WHERE promociones.producto_id = p.id AND promociones.activa AND now() >= promociones.inicia AND now() <= promociones.termina
          ORDER BY promociones.creado_en DESC LIMIT 1) pr ON true;;
