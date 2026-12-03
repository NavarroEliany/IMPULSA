-- Migración 20261120193416 · radar_demanda

-- Convierte una búsqueda en tsquery (cualquier palabra, con prefijo), igual que buscar_productos.
create or replace function public._tsq(p_txt text) returns tsquery language sql immutable set search_path = '' as $$
  select to_tsquery('simple', string_agg(quote_literal(lexeme) || ':*', ' | '))
  from unnest(to_tsvector('spanish', public.f_unaccent(coalesce(p_txt, ''))));
$$;

-- Radar de demanda: qué buscan los clientes de Ocaña, qué no encuentra nadie y qué tiene que ver con mi negocio.
create or replace function public.radar_demanda(p_emp uuid, p_dias integer default 30)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare r jsonb;
begin
  if not exists (select 1 from public.emprendimientos where id = p_emp and propietario_id = auth.uid()) and not public.es_admin() then
    raise exception 'No tienes acceso a este negocio';
  end if;
  with b as (
    select lower(trim(consulta)) c, resultados, creado_en from public.busquedas
    where creado_en > now() - make_interval(days => p_dias) and length(trim(consulta)) >= 3
  ), agg as (
    select c, count(*) n, count(*) filter (where resultados = 0) sin,
           count(*) filter (where creado_en > now() - interval '7 days') semana,
           count(*) filter (where creado_en <= now() - interval '7 days' and creado_en > now() - interval '14 days') antes,
           max(creado_en) ultima
    from b group by c
  ), top as (select * from agg order by n desc limit 60),
  oferta as (
    select t.*, q.tsq,
      (select count(*) from public.productos p join public.emprendimientos e on e.id = p.emprendimiento_id
        where p.activo and e.activo and q.tsq is not null and p.busqueda @@ q.tsq) ofertas,
      (select count(*) from public.productos p where p.emprendimiento_id = p_emp and p.activo and q.tsq is not null and p.busqueda @@ q.tsq) tuyos
    from top t cross join lateral (select public._tsq(t.c) tsq) q
  )
  select jsonb_build_object(
    'total', (select count(*) from b),
    'sin_resultado', (select count(*) from b where resultados = 0),
    'consultas_distintas', (select count(*) from agg),
    'sin_oferta', coalesce((select jsonb_agg(jsonb_build_object('consulta', c, 'n', sin, 'ultima', ultima) order by sin desc, n desc)
        from (select * from agg where sin > 0 order by sin desc, n desc limit 10) x), '[]'::jsonb),
    'tuyas', coalesce((select jsonb_agg(jsonb_build_object('consulta', c, 'n', n, 'tuyos', tuyos, 'ofertas', ofertas) order by n desc)
        from (select * from oferta where tuyos > 0 order by n desc limit 8) x), '[]'::jsonb),
    'subiendo', coalesce((select jsonb_agg(jsonb_build_object('consulta', c, 'n', semana, 'antes', antes) order by semana - antes desc)
        from (select * from agg where semana >= 2 and semana > antes order by semana - antes desc limit 6) x), '[]'::jsonb),
    'top', coalesce((select jsonb_agg(jsonb_build_object('consulta', c, 'n', n, 'ofertas', ofertas, 'tuyos', tuyos) order by n desc)
        from (select * from oferta order by n desc limit 12) x), '[]'::jsonb),
    'por_dia', coalesce((select jsonb_agg(jsonb_build_object('dia', d::date, 'n', coalesce(k.n, 0), 'sin', coalesce(k.sin, 0)) order by d)
        from generate_series(current_date - (least(p_dias, 30) - 1), current_date, interval '1 day') d
        left join (select creado_en::date dia, count(*) n, count(*) filter (where resultados = 0) sin from b group by 1) k on k.dia = d::date), '[]'::jsonb)
  ) into r;
  return r;
end $$;
revoke all on function public.radar_demanda(uuid, integer) from public, anon;
grant execute on function public.radar_demanda(uuid, integer) to authenticated;
;
