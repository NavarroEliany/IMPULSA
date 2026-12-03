-- Migración 20261120013307 · arreglo_trigger_vector

create or replace function public.tg_producto_vector() returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and new.vector::text is not distinct from old.vector::text and (
     new.nombre is distinct from old.nombre or new.descripcion is distinct from old.descripcion
     or new.etiquetas is distinct from old.etiquetas or new.ocasiones is distinct from old.ocasiones
     or new.categoria_id is distinct from old.categoria_id or new.tipo is distinct from old.tipo) then
    new.vector := null;
  end if;
  return new;
end $$;;
