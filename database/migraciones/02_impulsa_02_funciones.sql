-- Migración 20261115001022 · impulsa_02_funciones

alter table public.emprendimientos alter column slug set default '';

create or replace function public.hoy() returns date language sql stable set search_path = '' as
$$ select (now() at time zone 'America/Bogota')::date $$;

create or replace function public.es_dueno(p_emp uuid) returns boolean language sql stable security definer set search_path = '' as
$$ select exists (select 1 from public.emprendimientos where id = p_emp and propietario_id = auth.uid()) $$;

create or replace function public.proxima_ocurrencia(d date, anual boolean) returns date language sql stable set search_path = '' as $$
  select case when not anual then d else (
    select case when c < public.hoy() then (c + interval '1 year')::date else c end
    from (select (d + make_interval(years => extract(year from public.hoy())::int - extract(year from d)::int))::date c) a) end
$$;

-- ---------- slug y texto de búsqueda
create or replace function public.tg_emprendimiento_slug() returns trigger language plpgsql set search_path = '' as $$
declare base text; s text; i int := 1;
begin
  if coalesce(new.slug,'') = '' then
    base := trim(both '-' from regexp_replace(lower(public.f_unaccent(new.nombre)), '[^a-z0-9]+', '-', 'g'));
    if base = '' then base := 'negocio'; end if;
    s := base;
    while exists (select 1 from public.emprendimientos where slug = s) loop i := i + 1; s := base || '-' || i; end loop;
    new.slug := s;
  end if;
  return new;
end $$;
create trigger emprendimiento_slug before insert on public.emprendimientos for each row execute function public.tg_emprendimiento_slug();

create or replace function public.tg_producto_busqueda() returns trigger language plpgsql set search_path = '' as $$
declare cat text; emp text;
begin
  select nombre into cat from public.categorias where id = new.categoria_id;
  select nombre into emp from public.emprendimientos where id = new.emprendimiento_id;
  new.busqueda :=
    setweight(to_tsvector('spanish', public.f_unaccent(new.nombre)), 'A') ||
    setweight(to_tsvector('spanish', public.f_unaccent(array_to_string(new.etiquetas,' ') || ' ' || array_to_string(new.ocasiones,' ') || ' ' || coalesce(cat,''))), 'B') ||
    setweight(to_tsvector('spanish', public.f_unaccent(new.descripcion || ' ' || coalesce(emp,''))), 'C');
  return new;
end $$;
create trigger producto_busqueda before insert or update on public.productos for each row execute function public.tg_producto_busqueda();

-- ---------- vistas
create or replace view public.v_productos with (security_invoker = true) as
select p.id, p.nombre, p.descripcion, p.tipo, p.precio, p.precio_antes, p.stock, p.stock_minimo, p.por_encargo,
  p.ocasiones, p.etiquetas, p.imagenes, p.imagenes[1] as imagen, p.destacado, p.activo, p.creado_en, p.busqueda,
  p.categoria_id, c.nombre as categoria, c.slug as categoria_slug, c.emoji as categoria_emoji,
  e.id as emprendimiento_id, e.nombre as emprendimiento, e.slug as emprendimiento_slug, e.verificado as emp_verificado,
  e.barrio as emp_barrio, e.logo_url as emp_logo, e.color as emp_color,
  coalesce(r.cal, 0) as calificacion, coalesce(r.n, 0) as num_resenas,
  pr.etiqueta as promo, pr.titulo as promo_titulo, pr.termina as promo_termina,
  (p.stock = 0 and not p.por_encargo) as agotado
from public.productos p
join public.emprendimientos e on e.id = p.emprendimiento_id
left join public.categorias c on c.id = p.categoria_id
left join lateral (select round(avg(calificacion)::numeric, 1) cal, count(*) n from public.resenas where emprendimiento_id = e.id) r on true
left join lateral (select etiqueta, titulo, termina from public.promociones
  where producto_id = p.id and activa and now() between inicia and termina order by creado_en desc limit 1) pr on true;

create or replace view public.v_emprendimientos with (security_invoker = true) as
select e.*, c.nombre as categoria, c.slug as categoria_slug, c.emoji as categoria_emoji,
  coalesce(r.cal, 0) as calificacion, coalesce(r.n, 0) as num_resenas,
  (select count(*) from public.productos where emprendimiento_id = e.id and activo) as num_productos,
  ((array['L','M','X','J','V','S','D'])[extract(isodow from now() at time zone 'America/Bogota')::int] = any(e.dias_atencion)
    and (now() at time zone 'America/Bogota')::time between e.abre and e.cierra) as abierto_ahora
from public.emprendimientos e
left join public.categorias c on c.id = e.categoria_id
left join lateral (select round(avg(calificacion)::numeric, 1) cal, count(*) n from public.resenas where emprendimiento_id = e.id) r on true;

-- ---------- afinidad: qué tanto encaja un producto con el cliente que consulta
create or replace function public.afinidad(p_cat int, p_emp uuid, p_precio int, p_cal numeric, p_destacado boolean)
returns int language sql stable set search_path = '' as $$
  select (case when s.u is null then 0 else
      (case when exists (select 1 from public.gustos_cliente where cliente_id = s.u and categoria_id = p_cat) then 30 else 0 end)
    + least(20, 7 * (select count(*) from public.pedidos where cliente_id = s.u and emprendimiento_id = p_emp)::int)
    + (case when exists (select 1 from public.favoritos f join public.productos x on x.id = f.producto_id
                         where f.cliente_id = s.u and x.categoria_id = p_cat) then 10 else 0 end)
    + (case when exists (select 1 from public.perfiles where id = s.u
                         and p_precio between coalesce(presupuesto_min, 0) and coalesce(presupuesto_max, 100000000)) then 10 else 0 end)
    end) + round(coalesce(p_cal, 0) * 4)::int + (case when p_destacado then 5 else 0 end)
  from (select auth.uid() u) s
$$;

create or replace function public.buscar_productos(
  p_q text default '', p_precio_min int default null, p_precio_max int default null, p_categoria text default null,
  p_ocasion text default null, p_tipo text default null, p_solo_disponibles boolean default false, p_limite int default 24)
returns jsonb language plpgsql stable set search_path = '' as $$
declare q tsquery; txt text := trim(coalesce(p_q, '')); ntxt text;
begin
  ntxt := public.f_unaccent(lower(txt));
  if txt <> '' then
    select to_tsquery('simple', string_agg(quote_literal(lexeme) || ':*', ' | ')) into q
    from unnest(to_tsvector('spanish', public.f_unaccent(txt)));
  end if;
  return coalesce((
    select jsonb_agg(t.x order by t.total desc) from (
      select (to_jsonb(v) - 'busqueda') || jsonb_build_object('match', least(99, round(50 + s.total * 0.5))) as x, s.total
      from public.v_productos v
      cross join lateral (select
          (case when q is not null then least(40, ts_rank(v.busqueda, q) * 60) else 0 end)
        + (case when txt <> '' then extensions.similarity(public.f_unaccent(lower(v.nombre)), ntxt) * 20 else 0 end)
        + (case when p_ocasion is not null and p_ocasion = any(v.ocasiones) then 15 else 0 end)
        + public.afinidad(v.categoria_id, v.emprendimiento_id, v.precio, v.calificacion, v.destacado) * 0.5 as total) s
      where v.activo
        and (p_precio_max is null or v.precio <= p_precio_max)
        and (p_precio_min is null or v.precio >= p_precio_min)
        and (p_categoria is null or v.categoria_slug = p_categoria)
        and (p_tipo is null or v.tipo = p_tipo)
        and (not p_solo_disponibles or not v.agotado)
        and (q is null or v.busqueda @@ q or extensions.similarity(public.f_unaccent(lower(v.nombre)), ntxt) > 0.3)
      order by s.total desc limit p_limite) t), '[]'::jsonb);
end $$;

create or replace function public.recomendados(p_limite int default 8, p_tipo text default null)
returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(t.x order by t.a desc, t.id), '[]'::jsonb) from (
    select (to_jsonb(v) - 'busqueda') || jsonb_build_object('match', least(99, round(55 + s.a * 0.45))) x, s.a, v.id
    from public.v_productos v
    cross join lateral (select public.afinidad(v.categoria_id, v.emprendimiento_id, v.precio, v.calificacion, v.destacado) a) s
    where v.activo and not v.agotado and (p_tipo is null or v.tipo = p_tipo)
    order by s.a desc, v.id limit p_limite) t
$$;

-- ---------- reseñas con nombre del cliente (sin exponer la tabla de perfiles)
create or replace function public.resenas_de(p_emp uuid, p_prod uuid default null, p_limite int default 20)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(x order by creado_en desc), '[]'::jsonb) from (
    select r.creado_en, jsonb_build_object('id', r.id, 'calificacion', r.calificacion, 'comentario', r.comentario,
      'respuesta', r.respuesta, 'creado_en', r.creado_en,
      'cliente', pf.nombre || case when pf.apellido <> '' then ' ' || left(pf.apellido, 1) || '.' else '' end,
      'producto', p.nombre, 'producto_imagen', p.imagenes[1]) x
    from public.resenas r join public.perfiles pf on pf.id = r.cliente_id
    left join public.productos p on p.id = r.producto_id
    where r.emprendimiento_id = p_emp and (p_prod is null or r.producto_id = p_prod)
    order by r.creado_en desc limit p_limite) t
$$;

create or replace function public.responder_resena(p_id uuid, p_texto text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.resenas set respuesta = p_texto, respondido_en = now()
  where id = p_id and public.es_dueno(emprendimiento_id);
  if not found then raise exception 'No puedes responder esta reseña'; end if;
end $$;

-- ---------- detalle de emprendimiento y producto (registran la visita)
create or replace function public.detalle_emprendimiento(p_slug text) returns jsonb
language plpgsql set search_path = '' as $$
declare e jsonb; eid uuid;
begin
  select to_jsonb(v), v.id into e, eid from public.v_emprendimientos v where v.slug = p_slug;
  if eid is null then return null; end if;
  insert into public.visitas (emprendimiento_id, cliente_id) values (eid, auth.uid());
  return jsonb_build_object(
    'emprendimiento', e,
    'productos', coalesce((select jsonb_agg((to_jsonb(v) - 'busqueda') order by v.destacado desc, v.creado_en desc)
        from public.v_productos v where v.emprendimiento_id = eid and v.activo), '[]'::jsonb),
    'resenas', public.resenas_de(eid, null, 20),
    'distribucion', (select jsonb_object_agg(n, (select count(*) from public.resenas where emprendimiento_id = eid and calificacion = n))
        from generate_series(1, 5) n),
    'sigo', exists (select 1 from public.seguidores where cliente_id = auth.uid() and emprendimiento_id = eid));
end $$;

create or replace function public.detalle_producto(p_id uuid) returns jsonb
language plpgsql set search_path = '' as $$
declare v public.v_productos; u uuid := auth.uid();
begin
  select * into v from public.v_productos where id = p_id;
  if v.id is null then return null; end if;
  insert into public.visitas (emprendimiento_id, producto_id, cliente_id) values (v.emprendimiento_id, v.id, u);
  return jsonb_build_object(
    'producto', (to_jsonb(v) - 'busqueda') || jsonb_build_object('match',
        least(99, round(55 + public.afinidad(v.categoria_id, v.emprendimiento_id, v.precio, v.calificacion, v.destacado) * 0.45))),
    'emprendimiento', (select to_jsonb(e) from public.v_emprendimientos e where e.id = v.emprendimiento_id),
    'resenas', public.resenas_de(v.emprendimiento_id, null, 4),
    'relacionados', coalesce((select jsonb_agg(to_jsonb(r) - 'busqueda') from (
        select * from public.v_productos x where x.activo and x.id <> v.id
          and (x.categoria_id = v.categoria_id or x.emprendimiento_id = v.emprendimiento_id)
        order by (x.categoria_id = v.categoria_id) desc, x.calificacion desc limit 4) r), '[]'::jsonb),
    'es_favorito', exists (select 1 from public.favoritos where cliente_id = u and producto_id = v.id),
    'tiene_alerta', exists (select 1 from public.alertas_stock where cliente_id = u and producto_id = v.id and not notificado),
    'fecha_sugerida', (select jsonb_build_object('id', f.id, 'titulo', f.titulo, 'fecha', public.proxima_ocurrencia(f.fecha, f.repetir_anual),
          'presupuesto_max', f.presupuesto_max)
        from public.fechas_importantes f
        where f.cliente_id = u and coalesce(f.presupuesto_max, 100000000) >= v.precio
          and public.proxima_ocurrencia(f.fecha, f.repetir_anual) between public.hoy() and public.hoy() + 45
        order by public.proxima_ocurrencia(f.fecha, f.repetir_anual) limit 1));
end $$;

-- ---------- portada pública
create or replace function public.inicio_publico() returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'stats', jsonb_build_object(
      'emprendimientos', (select count(*) from public.emprendimientos where activo),
      'productos', (select count(*) from public.productos where activo),
      'categorias', (select count(*) from public.categorias),
      'calificacion', (select round(avg(calificacion)::numeric, 1) from public.resenas)),
    'categorias', (select jsonb_agg(to_jsonb(c) || jsonb_build_object('total',
        (select count(*) from public.productos p where p.categoria_id = c.id and p.activo)) order by c.orden) from public.categorias c),
    'emprendimientos', (select jsonb_agg(to_jsonb(e)) from (
        select * from public.v_emprendimientos where activo order by verificado desc, num_resenas desc, calificacion desc limit 6) e),
    'temporada', (select jsonb_agg(to_jsonb(p) - 'busqueda') from (
        select * from public.v_productos where activo and not agotado and 'Navidad' = any(ocasiones)
        order by destacado desc, calificacion desc limit 3) p),
    'destacados', (select jsonb_agg(to_jsonb(p) - 'busqueda') from (
        select * from public.v_productos where activo and not agotado order by destacado desc, calificacion desc, creado_en desc limit 8) p))
$$;

-- ---------- calendario
create or replace function public.sugerencias_regalo(p_idea text, p_presupuesto int, p_ocasion text, p_limite int default 6)
returns jsonb language plpgsql stable set search_path = '' as $$
declare r jsonb;
begin
  r := public.buscar_productos(coalesce(p_idea, ''), null, p_presupuesto, null, p_ocasion, null, true, p_limite);
  if jsonb_array_length(r) = 0 and coalesce(p_idea, '') <> '' then
    r := public.buscar_productos('regalo', null, p_presupuesto, null, p_ocasion, null, true, p_limite);
  end if;
  if jsonb_array_length(r) = 0 then
    r := public.buscar_productos('', null, p_presupuesto, null, p_ocasion, null, true, p_limite);
  end if;
  return r;
end $$;

create or replace function public.ocasion_de(p_tipo text) returns text language sql immutable set search_path = '' as
$$ select case p_tipo when 'cumpleanos' then 'Cumpleaños' when 'aniversario' then 'Aniversario' else null end $$;

create or replace function public.fechas_cliente() returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'personales', coalesce((select jsonb_agg(to_jsonb(f) || jsonb_build_object('proxima', x.p, 'dias', x.p - public.hoy()) order by x.p)
        from public.fechas_importantes f
        cross join lateral (select public.proxima_ocurrencia(f.fecha, f.repetir_anual) p) x
        where f.cliente_id = auth.uid()), '[]'::jsonb),
    'sugeridas', (select jsonb_agg(to_jsonb(s) || jsonb_build_object('proxima', x.p, 'dias', x.p - public.hoy(),
          'activa', exists (select 1 from public.cliente_fechas_sugeridas c where c.cliente_id = auth.uid() and c.fecha_sugerida_id = s.id)) order by x.p)
        from public.fechas_sugeridas s
        cross join lateral (select public.proxima_ocurrencia(make_date(2024, s.mes, s.dia), true) p) x))
$$;

create or replace function public.sugerencias_fecha(p_fecha uuid, p_limite int default 6) returns jsonb
language sql stable set search_path = '' as $$
  select public.sugerencias_regalo(f.regalo_idea, f.presupuesto_max, public.ocasion_de(f.tipo), p_limite)
  from public.fechas_importantes f where f.id = p_fecha and f.cliente_id = auth.uid()
$$;

-- ---------- inicio personalizado del cliente
create or replace function public.inicio_cliente() returns jsonb language plpgsql stable set search_path = '' as $$
declare u uuid := auth.uid(); prox jsonb; frec jsonb; femp uuid; promos jsonb;
begin
  select to_jsonb(f) || jsonb_build_object('proxima', x.p, 'dias', x.p - public.hoy(),
      'sugerencias', public.sugerencias_regalo(f.regalo_idea, f.presupuesto_max, public.ocasion_de(f.tipo), 3))
    into prox
  from public.fechas_importantes f cross join lateral (select public.proxima_ocurrencia(f.fecha, f.repetir_anual) p) x
  where f.cliente_id = u and x.p between public.hoy() and public.hoy() + 60 order by x.p limit 1;

  select emprendimiento_id into femp from public.pedidos where cliente_id = u
  group by emprendimiento_id having count(*) >= 2 order by count(*) desc, max(creado_en) desc limit 1;
  if femp is not null then
    select jsonb_build_object('emprendimiento', to_jsonb(e),
        'compras', (select count(*) from public.pedidos where cliente_id = u and emprendimiento_id = femp),
        'ultima', (select max(creado_en) from public.pedidos where cliente_id = u and emprendimiento_id = femp),
        'favorito', (select p.nombre from public.pedidos d join public.productos p on p.id = d.producto_id
            where d.cliente_id = u and d.emprendimiento_id = femp group by p.nombre order by count(*) desc limit 1),
        'productos', (select jsonb_agg(to_jsonb(p) - 'busqueda') from (
            select v.* from public.v_productos v where v.emprendimiento_id = femp and v.activo
            order by (select count(*) from public.pedidos d where d.cliente_id = u and d.producto_id = v.id) desc, v.destacado desc limit 3) p))
      into frec from public.v_emprendimientos e where e.id = femp;
  end if;

  select jsonb_agg(to_jsonb(p) - 'busqueda') into promos from (
    select v.* from public.v_productos v where v.activo and v.promo is not null and not v.agotado
    order by (exists (select 1 from public.favoritos where cliente_id = u and producto_id = v.id)
           or exists (select 1 from public.pedidos where cliente_id = u and emprendimiento_id = v.emprendimiento_id)
           or exists (select 1 from public.seguidores where cliente_id = u and emprendimiento_id = v.emprendimiento_id)) desc,
      v.promo_termina limit 3) p;

  return jsonb_build_object(
    'proxima_fecha', prox,
    'reposicion', (select jsonb_agg(to_jsonb(p) - 'busqueda') from (
        select v.* from public.alertas_stock a join public.v_productos v on v.id = a.producto_id
        where a.cliente_id = u and a.notificado and not v.agotado order by a.creado_en desc limit 2) p),
    'promos', coalesce(promos, '[]'::jsonb),
    'frecuente', frec,
    'recomendados', public.recomendados(8, 'producto'),
    'servicios', public.recomendados(3, 'servicio'),
    'gustos', (select jsonb_agg(c.nombre) from public.gustos_cliente g join public.categorias c on c.id = g.categoria_id where g.cliente_id = u));
end $$;

-- ---------- estadísticas del emprendedor
create or replace function public.panel_resumen(p_emp uuid) returns jsonb language plpgsql stable set search_path = '' as $$
declare h date := public.hoy(); tz text := 'America/Bogota';
begin
  if not public.es_dueno(p_emp) then raise exception 'No autorizado'; end if;
  return jsonb_build_object(
    'kpis', (select jsonb_build_object(
        'ventas', coalesce(sum(total) filter (where estado = 'confirmado' and d > h - 30), 0),
        'ventas_prev', coalesce(sum(total) filter (where estado = 'confirmado' and d <= h - 30), 0),
        'clics', count(*) filter (where d > h - 30), 'clics_prev', count(*) filter (where d <= h - 30),
        'pendientes', count(*) filter (where estado = 'contactado' and d > h - 30))
      from (select total, estado, (creado_en at time zone tz)::date d from public.pedidos
            where emprendimiento_id = p_emp and creado_en > now() - interval '60 days') x)
      || (select jsonb_build_object('visitas', count(*) filter (where d > h - 30), 'visitas_prev', count(*) filter (where d <= h - 30))
          from (select (creado_en at time zone tz)::date d from public.visitas
                where emprendimiento_id = p_emp and creado_en > now() - interval '60 days') x)
      || (select jsonb_build_object('calificacion', coalesce(round(avg(calificacion)::numeric, 1), 0), 'num_resenas', count(*))
          from public.resenas where emprendimiento_id = p_emp),
    'ventas_por_mes', (select jsonb_agg(jsonb_build_object('mes', to_char(m, 'YYYY-MM'),
          'total', (select coalesce(sum(total), 0) from public.pedidos where emprendimiento_id = p_emp and estado = 'confirmado'
                    and date_trunc('month', creado_en at time zone tz) = m),
          'anterior', (select coalesce(sum(total), 0) from public.pedidos where emprendimiento_id = p_emp and estado = 'confirmado'
                    and date_trunc('month', creado_en at time zone tz) = m - interval '1 year')) order by m)
        from generate_series(date_trunc('month', h::timestamp) - interval '11 months', date_trunc('month', h::timestamp), interval '1 month') m),
    'meses_pico', (select coalesce(jsonb_agg(jsonb_build_object('mes', mes, 'total', t) order by t desc), '[]'::jsonb) from (
        select extract(month from creado_en at time zone tz)::int mes, sum(total) t from public.pedidos
        where emprendimiento_id = p_emp and estado = 'confirmado' group by 1 order by 2 desc limit 4) x),
    'promedio_mensual', (select coalesce(round(sum(total) / greatest(1, count(distinct date_trunc('month', creado_en at time zone tz)))), 0)
        from public.pedidos where emprendimiento_id = p_emp and estado = 'confirmado'),
    'heatmap', (select coalesce(jsonb_agg(jsonb_build_object('dia', dia, 'franja', franja, 'clics', n)), '[]'::jsonb) from (
        select extract(isodow from t)::int dia,
          case when extract(hour from t) between 6 and 11 then 0 when extract(hour from t) between 12 and 14 then 1
               when extract(hour from t) between 15 and 18 then 2 else 3 end franja, count(*) n
        from (select creado_en at time zone tz t from public.pedidos
              where emprendimiento_id = p_emp and creado_en > now() - interval '56 days') y group by 1, 2) x),
    'top_productos', (select coalesce(jsonb_agg(to_jsonb(x) order by x.ingresos desc), '[]'::jsonb) from (
        select p.id, p.nombre, p.imagenes[1] imagen, p.stock,
          sum(d.cantidad) filter (where d.creado_en > now() - interval '30 days') unidades,
          coalesce(sum(d.total) filter (where d.creado_en > now() - interval '30 days'), 0) ingresos,
          coalesce(sum(d.total) filter (where d.creado_en <= now() - interval '30 days'), 0) ingresos_prev
        from public.pedidos d join public.productos p on p.id = d.producto_id
        where d.emprendimiento_id = p_emp and d.estado = 'confirmado' and d.creado_en > now() - interval '60 days'
        group by p.id having sum(d.total) filter (where d.creado_en > now() - interval '30 days') > 0
        order by 6 desc limit 5) x),
    'origenes', (select coalesce(jsonb_agg(jsonb_build_object('origen', origen, 'n', n) order by n desc), '[]'::jsonb) from (
        select origen, count(*) n from public.pedidos where emprendimiento_id = p_emp and creado_en > now() - interval '90 days' group by 1) x),
    'esperando', (select coalesce(jsonb_agg(to_jsonb(x)), '[]'::jsonb) from (
        select p.id, p.nombre, p.imagenes[1] imagen, count(*) personas from public.alertas_stock a
        join public.productos p on p.id = a.producto_id
        where p.emprendimiento_id = p_emp and not a.notificado group by p.id) x),
    'stock_bajo', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'nombre', nombre, 'stock', stock, 'imagen', imagenes[1])), '[]'::jsonb)
        from public.productos where emprendimiento_id = p_emp and activo and tipo = 'producto' and not por_encargo and stock <= stock_minimo),
    'tendencias', (select coalesce(jsonb_agg(jsonb_build_object('consulta', c, 'n', n) order by n desc), '[]'::jsonb) from (
        select lower(consulta) c, count(*) n from public.busquedas where creado_en > now() - interval '30 days'
        group by 1 order by 2 desc limit 6) x));
end $$;

-- ---------- registro de usuarios (correo confirmado al instante, sin depender del envío de correos)
create or replace function public._crear_usuario(p_email text, p_password text, p_rol text, p_nombre text, p_apellido text, p_celular text, p_datos jsonb default '{}')
returns uuid language plpgsql security definer set search_path = '' as $$
declare uid uuid := gen_random_uuid(); em text := lower(trim(p_email));
begin
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, email_change, email_change_token_new, recovery_token)
  values ('00000000-0000-0000-0000-000000000000', uid, 'authenticated', 'authenticated', em,
      extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}', jsonb_build_object('nombre', p_nombre, 'rol', p_rol), now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), uid, uid::text,
      jsonb_build_object('sub', uid::text, 'email', em, 'email_verified', true, 'phone_verified', false), 'email', now(), now(), now());
  insert into public.perfiles (id, rol, nombre, apellido, email, celular, fecha_nacimiento, barrio, ciudad)
  values (uid, p_rol, trim(p_nombre), trim(coalesce(p_apellido, '')), em, p_celular,
      nullif(p_datos->>'fecha_nacimiento', '')::date, nullif(p_datos->>'barrio', ''),
      coalesce(nullif(p_datos->>'ciudad', ''), 'Ocaña, Norte de Santander'));
  return uid;
end $$;

create or replace function public.registrar_usuario(p_email text, p_password text, p_rol text, p_nombre text,
  p_apellido text default '', p_celular text default null, p_datos jsonb default '{}')
returns uuid language plpgsql security definer set search_path = '' as $$
begin
  if p_email !~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'El correo no es válido'; end if;
  if length(coalesce(p_password, '')) < 8 then raise exception 'La contraseña debe tener mínimo 8 caracteres'; end if;
  if p_rol not in ('cliente', 'emprendedor') then raise exception 'Rol no válido'; end if;
  if length(trim(coalesce(p_nombre, ''))) < 2 then raise exception 'Escribe tu nombre'; end if;
  if exists (select 1 from auth.users where email = lower(trim(p_email))) then raise exception 'Ya existe una cuenta con ese correo'; end if;
  return public._crear_usuario(p_email, p_password, p_rol, p_nombre, p_apellido, p_celular, p_datos);
end $$;

-- ---------- notificaciones automáticas
create or replace function public.tg_stock_repuesto() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if old.stock = 0 and new.stock > 0 then
    insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace, imagen_url)
    select a.cliente_id, 'disponible', '¡Volvió a estar disponible!',
      new.nombre || ' ya tiene unidades. Pídelo antes de que se agote otra vez.', '#/producto/' || new.id, new.imagenes[1]
    from public.alertas_stock a where a.producto_id = new.id and not a.notificado;
    update public.alertas_stock set notificado = true where producto_id = new.id and not notificado;
  end if;
  return new;
end $$;
create trigger stock_repuesto after update of stock on public.productos for each row execute function public.tg_stock_repuesto();

create or replace function public.tg_promo_nueva() returns trigger language plpgsql security definer set search_path = '' as $$
declare emp text; img text;
begin
  select nombre into emp from public.emprendimientos where id = new.emprendimiento_id;
  select imagenes[1] into img from public.productos where id = new.producto_id;
  insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace, imagen_url)
  select c, 'promo', new.titulo, emp || ', una de tus tiendas favoritas, tiene una promoción. ' || coalesce(new.descripcion, ''),
    case when new.producto_id is not null then '#/producto/' || new.producto_id else '#/negocio/' || (select slug from public.emprendimientos where id = new.emprendimiento_id) end, img
  from (select cliente_id c from public.favoritos where producto_id = new.producto_id
        union select cliente_id from public.seguidores where emprendimiento_id = new.emprendimiento_id
        union select cliente_id from public.pedidos where emprendimiento_id = new.emprendimiento_id and cliente_id is not null
              group by cliente_id having count(*) >= 2) x;
  return new;
end $$;
create trigger promo_nueva after insert on public.promociones for each row execute function public.tg_promo_nueva();

create or replace function public.tg_pedido_nuevo() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace, imagen_url)
  select e.propietario_id, 'pedido', 'Nuevo contacto por WhatsApp',
    coalesce((select nombre || ' ' from public.perfiles where id = new.cliente_id), 'Un cliente ') || 'te escribió por ' ||
    coalesce((select nombre from public.productos where id = new.producto_id), 'tu perfil') || '.', '#/panel/pedidos',
    (select imagenes[1] from public.productos where id = new.producto_id)
  from public.emprendimientos e where e.id = new.emprendimiento_id;
  return new;
end $$;
create trigger pedido_nuevo after insert on public.pedidos for each row execute function public.tg_pedido_nuevo();

create or replace function public.tg_resena() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace)
    select e.propietario_id, 'resena', 'Nueva reseña de ' || new.calificacion || ' estrellas', left(new.comentario, 140), '#/panel/resenas'
    from public.emprendimientos e where e.id = new.emprendimiento_id;
  elsif new.respuesta is not null and old.respuesta is distinct from new.respuesta then
    insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace)
    select new.cliente_id, 'resena', e.nombre || ' respondió tu reseña', '“' || left(new.respuesta, 140) || '”', '#/negocio/' || e.slug
    from public.emprendimientos e where e.id = new.emprendimiento_id;
  end if;
  return new;
end $$;
create trigger resena_notifica after insert or update of respuesta on public.resenas for each row execute function public.tg_resena();

create or replace function public.generar_recordatorios() returns int language plpgsql security definer set search_path = '' as $$
declare n int; n2 int;
begin
  insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace)
  select f.cliente_id, 'recordatorio',
    case when x.d = 0 then 'Hoy: ' || f.titulo when x.d = 1 then 'Mañana: ' || f.titulo else 'Faltan ' || x.d || ' días: ' || f.titulo end,
    case when coalesce(f.regalo_idea, '') <> '' then 'Buscamos opciones de “' || f.regalo_idea || '” en emprendimientos de tu ciudad.'
         else 'Te preparamos ideas de regalo de emprendedores de tu ciudad.' end,
    '#/calendario?f=' || f.id
  from public.fechas_importantes f
  cross join lateral (select public.proxima_ocurrencia(f.fecha, f.repetir_anual) - public.hoy() d) x
  where x.d = any(f.avisos_dias)
    and not exists (select 1 from public.notificaciones n where n.usuario_id = f.cliente_id
                    and n.enlace = '#/calendario?f=' || f.id and (n.creado_en at time zone 'America/Bogota')::date = public.hoy());
  get diagnostics n = row_count;
  insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace)
  select c.cliente_id, 'recordatorio', 'Falta una semana para ' || s.nombre,
    'Mira ideas de emprendedores locales antes de que se agoten.', '#/buscar?q=' || coalesce(s.ocasion, s.nombre)
  from public.cliente_fechas_sugeridas c join public.fechas_sugeridas s on s.id = c.fecha_sugerida_id
  where public.proxima_ocurrencia(make_date(2024, s.mes, s.dia), true) - public.hoy() = 7;
  get diagnostics n2 = row_count;
  return n + n2;
end $$;

-- ---------- el backend se registra solo y un cron lo mantiene despierto
create or replace function public.registrar_backend(p_url text) returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_url !~ '^https://[a-z0-9-]+\.onrender\.com$' then raise exception 'URL no permitida'; end if;
  insert into public.app_config (clave, valor) values ('backend_url', p_url)
  on conflict (clave) do update set valor = excluded.valor;
end $$;

create or replace function public.mantener_despierto() returns void language plpgsql security definer set search_path = '' as $$
declare u text;
begin
  select valor into u from public.app_config where clave = 'backend_url';
  if u is not null then perform net.http_get(url := u || '/api/salud'); end if;
end $$;

revoke execute on function public._crear_usuario(text,text,text,text,text,text,jsonb) from public, anon, authenticated;
revoke execute on function public.generar_recordatorios() from public, anon, authenticated;
revoke execute on function public.mantener_despierto() from public, anon, authenticated;
revoke execute on function public.tg_stock_repuesto() from public, anon, authenticated;
revoke execute on function public.tg_promo_nueva() from public, anon, authenticated;
revoke execute on function public.tg_pedido_nuevo() from public, anon, authenticated;
revoke execute on function public.tg_resena() from public, anon, authenticated;

select cron.schedule('impulsa-recordatorios', '0 13 * * *', 'select public.generar_recordatorios()');
select cron.schedule('impulsa-despierto', '*/10 * * * *', 'select public.mantener_despierto()');;
