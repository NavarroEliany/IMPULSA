-- Migración 20261117153101 · impulsa_07_suspension_compatible


-- Supabase Auth no puede leer 'infinity' en banned_until: se suspende por 100 años.
create or replace function public.admin_usuario(p_id uuid, p_suspender boolean default null, p_rol text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  if p_id = (select auth.uid()) then raise exception 'No puedes cambiar tu propia cuenta desde aquí'; end if;
  if p_suspender is not null then
    if exists (select 1 from public.perfiles where id = p_id and rol = 'admin') and p_suspender then
      raise exception 'Primero quítale el rol de administrador'; end if;
    update auth.users set banned_until = case when p_suspender then now() + interval '100 years' else null end where id = p_id;
    if p_suspender then
      update public.emprendimientos set activo = false where propietario_id = p_id;
      delete from auth.refresh_tokens where user_id = p_id::text;
    else
      update public.emprendimientos set activo = true where propietario_id = p_id;
    end if;
  end if;
  if p_rol is not null then
    if p_rol not in ('cliente','emprendedor','admin') then raise exception 'Rol no válido'; end if;
    update public.perfiles set rol = p_rol where id = p_id;
  end if;
end $$;
update auth.users set banned_until = now() + interval '100 years' where banned_until = 'infinity';
;
