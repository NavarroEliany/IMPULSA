-- Migración 20261120013054 · reindexar_vectores_en_partes

drop function if exists public.productos_sin_vector(integer);
create or replace function public.productos_sin_vector(p_limite integer default 4, p_parte integer default 0, p_partes integer default 1)
returns table (id uuid, nombre text, descripcion text, tipo text, etiquetas text[], ocasiones text[], categoria text, negocio text)
language sql stable security definer set search_path = '' as $$
  select p.id, p.nombre, p.descripcion, p.tipo, p.etiquetas, p.ocasiones, c.nombre, e.nombre
  from public.productos p
  left join public.categorias c on c.id = p.categoria_id
  left join public.emprendimientos e on e.id = p.emprendimiento_id
  where p.vector is null and abs(hashtext(p.id::text)) % greatest(p_partes, 1) = p_parte
  order by p.creado_en limit p_limite;
$$;
revoke all on function public.productos_sin_vector(integer, integer, integer) from public, anon, authenticated;
grant execute on function public.productos_sin_vector(integer, integer, integer) to service_role;

create or replace function public.reindexar_vectores() returns void language plpgsql security definer set search_path = '' as $$
declare n integer; partes integer; i integer;
begin
  select count(*) into n from public.productos where vector is null;
  if n = 0 then return; end if;
  partes := least(6, greatest(1, ceil(n / 4.0)::int));
  for i in 0 .. partes - 1 loop
    perform net.http_post('https://jiwzobnrcztxthtiydin.supabase.co/functions/v1/ia-impulsa',
      jsonb_build_object('reindexar', true, 'parte', i, 'partes', partes), '{}'::jsonb,
      '{"Content-Type": "application/json"}'::jsonb, 120000);
  end loop;
end $$;
revoke all on function public.reindexar_vectores() from public, anon, authenticated;
;
