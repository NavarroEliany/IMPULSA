-- Migración 20261120012836 · busqueda_semantica_ia

create extension if not exists vector with schema extensions;

alter table public.productos add column if not exists vector extensions.vector(384);

create or replace function public.tg_producto_vector() returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and new.vector is not distinct from old.vector and (
     new.nombre is distinct from old.nombre or new.descripcion is distinct from old.descripcion
     or new.etiquetas is distinct from old.etiquetas or new.ocasiones is distinct from old.ocasiones
     or new.categoria_id is distinct from old.categoria_id or new.tipo is distinct from old.tipo) then
    new.vector := null;
  end if;
  return new;
end $$;
drop trigger if exists producto_vector on public.productos;
create trigger producto_vector before update on public.productos for each row execute function public.tg_producto_vector();

create or replace function public.productos_sin_vector(p_limite integer default 40)
returns table (id uuid, nombre text, descripcion text, tipo text, etiquetas text[], ocasiones text[], categoria text, negocio text)
language sql stable security definer set search_path = '' as $$
  select p.id, p.nombre, p.descripcion, p.tipo, p.etiquetas, p.ocasiones, c.nombre, e.nombre
  from public.productos p
  left join public.categorias c on c.id = p.categoria_id
  left join public.emprendimientos e on e.id = p.emprendimiento_id
  where p.vector is null order by p.creado_en limit p_limite;
$$;

create or replace function public.guardar_vector_producto(p_id uuid, p_vector text)
returns void language sql security definer set search_path = '' as $$
  update public.productos set vector = p_vector::extensions.vector where id = p_id;
$$;

revoke all on function public.productos_sin_vector(integer) from public, anon, authenticated;
revoke all on function public.guardar_vector_producto(uuid, text) from public, anon, authenticated;
grant execute on function public.productos_sin_vector(integer) to service_role;
grant execute on function public.guardar_vector_producto(uuid, text) to service_role;

create or replace function public.buscar_semantico(p_vector text, p_precio_min integer default null, p_precio_max integer default null,
  p_categoria text default null, p_ocasion text default null, p_tipo text default null, p_solo_disponibles boolean default false,
  p_limite integer default 24)
returns jsonb language plpgsql stable set search_path = '' as $$
declare qv extensions.vector := p_vector::extensions.vector;
begin
  return coalesce((
    select jsonb_agg(t.x order by t.sim desc) from (
      select (to_jsonb(v) - 'busqueda') || jsonb_build_object('similitud', round(s.sim::numeric, 3),
               'match', greatest(30, least(97, round((s.sim - 0.72) * 330)))) as x, s.sim
      from public.v_productos v
      join public.productos p on p.id = v.id
      cross join lateral (select 1 - (p.vector operator(extensions.<=>) qv) as sim) s
      where v.activo and p.vector is not null
        and (p_precio_max is null or v.precio <= p_precio_max)
        and (p_precio_min is null or v.precio >= p_precio_min)
        and (p_categoria is null or v.categoria_slug = p_categoria)
        and (p_tipo is null or v.tipo = p_tipo)
        and (not p_solo_disponibles or not v.agotado)
      order by p.vector operator(extensions.<=>) qv limit p_limite) t), '[]'::jsonb);
end $$;
grant execute on function public.buscar_semantico(text, integer, integer, text, text, text, boolean, integer) to anon, authenticated;

create or replace function public.reindexar_vectores() returns void language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.productos where vector is null) then
    perform net.http_post('https://jiwzobnrcztxthtiydin.supabase.co/functions/v1/ia-impulsa',
      '{"reindexar": true}'::jsonb, '{}'::jsonb, '{"Content-Type": "application/json"}'::jsonb, 120000);
  end if;
end $$;
revoke all on function public.reindexar_vectores() from public, anon, authenticated;

select cron.unschedule(jobid) from cron.job where jobname = 'reindexar_vectores';
select cron.schedule('reindexar_vectores', '* * * * *', 'select public.reindexar_vectores()');
;
