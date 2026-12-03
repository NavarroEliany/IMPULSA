-- Migración 20261201222658 · panel_extras_y_afinidad_por_busquedas

-- Seguidores, calificación y reseñas del negocio, solo para su dueña o el administrador.
create or replace function public.panel_extras(p_emp uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
begin
  if not exists (select 1 from public.emprendimientos e where e.id = p_emp and e.propietario_id = (select auth.uid()))
     and not coalesce(public.es_admin(), false) then
    raise exception 'No autorizado' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'seguidores', (select count(*) from public.seguidores s where s.emprendimiento_id = p_emp),
    'seguidores_nuevos', (select count(*) from public.seguidores s where s.emprendimiento_id = p_emp and s.creado_en > now() - interval '30 days'),
    'calificacion', (select round(avg(r.calificacion)::numeric, 1) from public.resenas r where r.emprendimiento_id = p_emp),
    'resenas', (select count(*) from public.resenas r where r.emprendimiento_id = p_emp));
end $$;
revoke all on function public.panel_extras(uuid) from public, anon;
grant execute on function public.panel_extras(uuid) to authenticated;

-- Afinidad: las categorías que el cliente buscó en los últimos 60 días también suman puntos.
create or replace function public.afinidad(p_cat integer, p_emp uuid, p_precio integer, p_cal numeric, p_destacado boolean)
 returns integer language sql stable set search_path to '' as $function$
  select (case when s.u is null then 0 else
      (case when exists (select 1 from public.gustos_cliente where cliente_id = s.u and categoria_id = p_cat) then 30 else 0 end)
    + least(20, 7 * (select count(*) from public.pedidos where cliente_id = s.u and emprendimiento_id = p_emp)::int)
    + (case when exists (select 1 from public.favoritos f join public.productos x on x.id = f.producto_id
                         where f.cliente_id = s.u and x.categoria_id = p_cat) then 10 else 0 end)
    + (case when exists (select 1 from public.perfiles where id = s.u
                         and p_precio between coalesce(presupuesto_min, 0) and coalesce(presupuesto_max, 100000000)) then 10 else 0 end)
    + least(15, 5 * (select count(*) from public.busquedas b where b.cliente_id = s.u
                     and b.creado_en > now() - interval '60 days'
                     and b.filtros -> 'categorias' @> to_jsonb(p_cat))::int)
    end) + round(coalesce(p_cal, 0) * 4)::int + (case when p_destacado then 5 else 0 end)
  from (select auth.uid() u) s
$function$;;
