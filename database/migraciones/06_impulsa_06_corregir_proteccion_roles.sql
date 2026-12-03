-- Migración 20261117133754 · impulsa_06_corregir_proteccion_roles


-- "Sistema" = cualquier cosa que no llega con sesión de usuario (SQL directo, cron, service_role).
create or replace function public._es_sistema() returns boolean language sql stable set search_path = '' as $$
  select coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') not in ('authenticated', 'anon');
$$;
alter function public.tg_proteger_perfil() security invoker;
alter function public.tg_proteger_negocio() security invoker;
alter function public.tg_proteger_producto() security invoker;
;
