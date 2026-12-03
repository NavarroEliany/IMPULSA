-- Migración 20261115001736 · impulsa_04_ajustes

create policy "dueno ve alertas de sus productos" on public.alertas_stock for select to authenticated
  using (exists (select 1 from public.productos p where p.id = producto_id and public.es_dueno(p.emprendimiento_id)));

create or replace function public.tendencias_busqueda() returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('consulta', c, 'n', n) order by n desc), '[]'::jsonb) from (
    select lower(consulta) c, count(*) n from public.busquedas where creado_en > now() - interval '30 days'
    group by 1 order by 2 desc limit 8) x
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
      select (to_jsonb(v) - 'busqueda') || jsonb_build_object('match', greatest(40, least(99, round(50 + s.total * 0.5)))) as x, s.total
      from public.v_productos v
      cross join lateral (select
          (case when q is not null then least(45, ts_rank(v.busqueda, q) * 70) else 0 end)
        + (case when txt <> '' then extensions.similarity(public.f_unaccent(lower(v.nombre)), ntxt) * 20 else 0 end)
        + (case when p_ocasion is not null and p_ocasion = any(v.ocasiones) then 15 else 0 end)
        + (case when v.agotado then -25 else 0 end)
        + public.afinidad(v.categoria_id, v.emprendimiento_id, v.precio, v.calificacion, v.destacado) * 0.5 as total) s
      where v.activo
        and (p_precio_max is null or v.precio <= p_precio_max)
        and (p_precio_min is null or v.precio >= p_precio_min)
        and (p_categoria is null or v.categoria_slug = p_categoria)
        and (p_tipo is null or v.tipo = p_tipo)
        and (not p_solo_disponibles or not v.agotado)
        and (q is null or v.busqueda @@ q or extensions.similarity(public.f_unaccent(lower(v.nombre)), ntxt) > 0.3)
      order by s.total desc limit p_limite) t), '[]'::jsonb);
end $$;;
