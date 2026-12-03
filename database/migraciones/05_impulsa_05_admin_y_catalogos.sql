-- Migración 20261117133721 · impulsa_05_admin_y_catalogos


-- ===== Rol administrador
alter table public.perfiles drop constraint perfiles_rol_check;
alter table public.perfiles add constraint perfiles_rol_check check (rol in ('cliente','emprendedor','admin'));

create or replace function public.es_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.perfiles where id = (select auth.uid()) and rol = 'admin');
$$;

create or replace function public._es_sistema() returns boolean language sql stable set search_path = '' as $$
  select current_user in ('postgres','supabase_admin','service_role') or (select auth.uid()) is null;
$$;

-- Nadie cambia su propio rol, ni se autoverifica, ni reactiva un negocio suspendido: solo un administrador.
create or replace function public.tg_proteger_perfil() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.rol is distinct from old.rol and not (public.es_admin() or public._es_sistema()) then new.rol := old.rol; end if;
  return new;
end $$;
create trigger proteger_perfil before update on public.perfiles for each row execute function public.tg_proteger_perfil();

create or replace function public.tg_proteger_negocio() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if public.es_admin() or public._es_sistema() then return new; end if;
  if tg_op = 'INSERT' then new.verificado := false; new.activo := true; return new; end if;
  new.verificado := old.verificado; new.activo := old.activo;
  return new;
end $$;
create trigger proteger_negocio before insert or update on public.emprendimientos for each row execute function public.tg_proteger_negocio();

create or replace function public.tg_proteger_producto() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if public.es_admin() or public._es_sistema() then return new; end if;
  if tg_op = 'INSERT' then new.destacado := false; else new.destacado := old.destacado; end if;
  return new;
end $$;
create trigger proteger_producto before insert or update on public.productos for each row execute function public.tg_proteger_producto();

-- Un negocio suspendido desaparece de búsquedas, inicio y recomendaciones.
create or replace view public.v_productos with (security_invoker = true) as
 SELECT p.id, p.nombre, p.descripcion, p.tipo, p.precio, p.precio_antes, p.stock, p.stock_minimo, p.por_encargo, p.ocasiones, p.etiquetas, p.imagenes,
    p.imagenes[1] AS imagen, p.destacado, (p.activo and e.activo) as activo, p.creado_en, p.busqueda, p.categoria_id,
    c.nombre AS categoria, c.slug AS categoria_slug, c.emoji AS categoria_emoji,
    e.id AS emprendimiento_id, e.nombre AS emprendimiento, e.slug AS emprendimiento_slug, e.verificado AS emp_verificado, e.barrio AS emp_barrio,
    e.logo_url AS emp_logo, e.color AS emp_color, COALESCE(r.cal, 0::numeric) AS calificacion, COALESCE(r.n, 0::bigint) AS num_resenas,
    pr.etiqueta AS promo, pr.titulo AS promo_titulo, pr.termina AS promo_termina, ((p.stock = 0) AND (NOT p.por_encargo)) AS agotado
   FROM productos p
     JOIN emprendimientos e ON e.id = p.emprendimiento_id
     LEFT JOIN categorias c ON c.id = p.categoria_id
     LEFT JOIN LATERAL ( SELECT round(avg(resenas.calificacion), 1) AS cal, count(*) AS n FROM resenas WHERE resenas.emprendimiento_id = e.id) r ON true
     LEFT JOIN LATERAL ( SELECT promociones.etiqueta, promociones.titulo, promociones.termina FROM promociones
          WHERE promociones.producto_id = p.id AND promociones.activa AND now() >= promociones.inicia AND now() <= promociones.termina
          ORDER BY promociones.creado_en DESC LIMIT 1) pr ON true;

-- ===== Catálogos (PDF, imagen o enlace de Canva, Drive, etc.)
create table public.catalogos (
  id uuid primary key default gen_random_uuid(),
  emprendimiento_id uuid not null references public.emprendimientos(id) on delete cascade,
  titulo text not null check (length(trim(titulo)) between 2 and 80),
  tipo text not null check (tipo in ('pdf','imagen','enlace')),
  url text not null check (url ~ '^https://'),
  orden int not null default 0,
  creado_en timestamptz not null default now()
);
create index catalogos_emp on public.catalogos (emprendimiento_id, orden);
alter table public.catalogos enable row level security;
create policy "lectura publica" on public.catalogos for select using (true);
create policy "crear mis catalogos" on public.catalogos for insert with check (public.es_dueno(emprendimiento_id) or public.es_admin());
create policy "editar mis catalogos" on public.catalogos for update using (public.es_dueno(emprendimiento_id) or public.es_admin()) with check (public.es_dueno(emprendimiento_id) or public.es_admin());
create policy "borrar mis catalogos" on public.catalogos for delete using (public.es_dueno(emprendimiento_id) or public.es_admin());

update storage.buckets set file_size_limit = 20971520,
  allowed_mime_types = array['image/jpeg','image/png','image/webp','application/pdf'] where id = 'impulsa';

-- ===== Funciones del administrador
create or replace function public._exigir_admin() returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if not public.es_admin() then raise exception 'Solo un administrador puede hacer esto' using errcode = '42501'; end if;
end $$;

create or replace function public.admin_resumen() returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare r jsonb;
begin
  perform public._exigir_admin();
  select jsonb_build_object(
    'usuarios', (select jsonb_build_object('total', count(*), 'clientes', count(*) filter (where rol='cliente'),
        'emprendedores', count(*) filter (where rol='emprendedor'), 'admins', count(*) filter (where rol='admin'),
        'nuevos_30', count(*) filter (where creado_en > now() - interval '30 days')) from public.perfiles),
    'suspendidos', (select count(*) from auth.users where banned_until > now()),
    'negocios', (select jsonb_build_object('total', count(*), 'activos', count(*) filter (where activo),
        'suspendidos', count(*) filter (where not activo), 'sin_verificar', count(*) filter (where activo and not verificado),
        'sin_productos', count(*) filter (where activo and not exists (select 1 from public.productos p where p.emprendimiento_id = e.id))) from public.emprendimientos e),
    'productos', (select jsonb_build_object('total', count(*), 'activos', count(*) filter (where activo),
        'agotados', count(*) filter (where activo and stock = 0 and not por_encargo)) from public.productos),
    'contactos_30', (select count(*) from public.pedidos where creado_en > now() - interval '30 days'),
    'contactos_prev_30', (select count(*) from public.pedidos where creado_en between now() - interval '60 days' and now() - interval '30 days'),
    'resenas', (select jsonb_build_object('total', count(*), 'promedio', round(avg(calificacion),1), 'bajas', count(*) filter (where calificacion <= 2)) from public.resenas),
    'busquedas_30', (select count(*) from public.busquedas where creado_en > now() - interval '30 days'),
    'catalogos', (select count(*) from public.catalogos),
    'por_mes', (select coalesce(jsonb_agg(x order by x->>'mes'), '[]') from (
        select jsonb_build_object('mes', to_char(m, 'YYYY-MM'),
          'contactos', (select count(*) from public.pedidos where date_trunc('month', creado_en) = m),
          'registros', (select count(*) from public.perfiles where date_trunc('month', creado_en) = m)) x
        from generate_series(date_trunc('month', now()) - interval '11 months', date_trunc('month', now()), interval '1 month') m) s),
    'top_negocios', (select coalesce(jsonb_agg(t), '[]') from (
        select e.nombre, e.slug, count(p.*) as contactos from public.emprendimientos e
        join public.pedidos p on p.emprendimiento_id = e.id and p.creado_en > now() - interval '30 days'
        group by e.id order by count(p.*) desc limit 6) t),
    'top_busquedas', (select coalesce(jsonb_agg(t), '[]') from (
        select lower(trim(consulta)) as consulta, count(*) as veces from public.busquedas
        where creado_en > now() - interval '30 days' and length(trim(consulta)) > 2
        group by 1 order by 2 desc limit 8) t),
    'categorias', (select coalesce(jsonb_agg(t order by t.productos desc), '[]') from (
        select c.nombre, c.emoji, count(p.*) filter (where p.activo) as productos from public.categorias c
        left join public.productos p on p.categoria_id = c.id group by c.id) t)
  ) into r;
  return r;
end $$;

create or replace function public.admin_usuarios(p_q text default null, p_rol text default null, p_limite int default 50, p_desde int default 0)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  return (select coalesce(jsonb_agg(x order by x->>'creado_en' desc), '[]') from (
    select jsonb_build_object('id', p.id, 'nombre', p.nombre, 'apellido', p.apellido, 'email', p.email, 'celular', p.celular,
      'rol', p.rol, 'barrio', p.barrio, 'creado_en', p.creado_en, 'ultimo_acceso', u.last_sign_in_at,
      'suspendido', coalesce(u.banned_until > now(), false),
      'negocio', (select jsonb_build_object('nombre', e.nombre, 'slug', e.slug) from public.emprendimientos e where e.propietario_id = p.id limit 1),
      'contactos', (select count(*) from public.pedidos d where d.cliente_id = p.id)) x
    from public.perfiles p join auth.users u on u.id = p.id
    where (p_rol is null or p.rol = p_rol)
      and (p_q is null or p.nombre || ' ' || coalesce(p.apellido,'') || ' ' || p.email ilike '%' || p_q || '%')
    order by p.creado_en desc limit least(p_limite, 200) offset p_desde) s);
end $$;

create or replace function public.admin_usuario(p_id uuid, p_suspender boolean default null, p_rol text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  if p_id = (select auth.uid()) then raise exception 'No puedes cambiar tu propia cuenta desde aquí'; end if;
  if p_suspender is not null then
    if exists (select 1 from public.perfiles where id = p_id and rol = 'admin') and p_suspender then
      raise exception 'Primero quítale el rol de administrador'; end if;
    update auth.users set banned_until = case when p_suspender then 'infinity'::timestamptz else null end where id = p_id;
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

create or replace function public.admin_negocios(p_q text default null, p_estado text default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  return (select coalesce(jsonb_agg(x order by (x->>'contactos_30')::int desc), '[]') from (
    select jsonb_build_object('id', e.id, 'nombre', e.nombre, 'slug', e.slug, 'logo_url', e.logo_url, 'barrio', e.barrio,
      'categoria', c.nombre, 'verificado', e.verificado, 'activo', e.activo, 'whatsapp', e.whatsapp, 'creado_en', e.creado_en,
      'propietario', p.nombre || ' ' || coalesce(p.apellido,''), 'email', p.email,
      'productos', (select count(*) from public.productos x where x.emprendimiento_id = e.id),
      'catalogos', (select count(*) from public.catalogos x where x.emprendimiento_id = e.id),
      'calificacion', (select round(avg(calificacion),1) from public.resenas r where r.emprendimiento_id = e.id),
      'resenas', (select count(*) from public.resenas r where r.emprendimiento_id = e.id),
      'contactos_30', (select count(*) from public.pedidos d where d.emprendimiento_id = e.id and d.creado_en > now() - interval '30 days')) x
    from public.emprendimientos e left join public.categorias c on c.id = e.categoria_id left join public.perfiles p on p.id = e.propietario_id
    where (p_q is null or e.nombre || ' ' || coalesce(p.email,'') ilike '%' || p_q || '%')
      and (p_estado is null or (p_estado = 'sin_verificar' and e.activo and not e.verificado)
           or (p_estado = 'suspendidos' and not e.activo) or (p_estado = 'verificados' and e.verificado and e.activo))) s);
end $$;

create or replace function public.admin_negocio(p_id uuid, p_verificado boolean default null, p_activo boolean default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  update public.emprendimientos set verificado = coalesce(p_verificado, verificado), activo = coalesce(p_activo, activo) where id = p_id;
  if p_verificado then
    insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace)
    select propietario_id, 'nuevo', '¡Tu negocio fue verificado!', 'Ahora aparece con la insignia de verificado en Impulsa.', '#/panel'
    from public.emprendimientos where id = p_id;
  end if;
end $$;

create or replace function public.admin_productos(p_q text default null, p_limite int default 60)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  return (select coalesce(jsonb_agg(x), '[]') from (
    select jsonb_build_object('id', p.id, 'nombre', p.nombre, 'precio', p.precio, 'stock', p.stock, 'activo', p.activo,
      'destacado', p.destacado, 'imagen', p.imagenes[1], 'negocio', e.nombre, 'slug', e.slug, 'categoria', c.nombre, 'creado_en', p.creado_en) x
    from public.productos p join public.emprendimientos e on e.id = p.emprendimiento_id left join public.categorias c on c.id = p.categoria_id
    where p_q is null or p.nombre || ' ' || e.nombre ilike '%' || p_q || '%'
    order by p.destacado desc, p.creado_en desc limit least(p_limite, 200)) s);
end $$;

create or replace function public.admin_producto(p_id uuid, p_activo boolean default null, p_destacado boolean default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  update public.productos set activo = coalesce(p_activo, activo), destacado = coalesce(p_destacado, destacado) where id = p_id;
end $$;

create or replace function public.admin_resenas(p_max int default 5, p_limite int default 80)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  return (select coalesce(jsonb_agg(x), '[]') from (
    select jsonb_build_object('id', r.id, 'calificacion', r.calificacion, 'comentario', r.comentario, 'respuesta', r.respuesta,
      'creado_en', r.creado_en, 'negocio', e.nombre, 'slug', e.slug, 'cliente', p.nombre || ' ' || coalesce(p.apellido,''), 'email', p.email) x
    from public.resenas r join public.emprendimientos e on e.id = r.emprendimiento_id left join public.perfiles p on p.id = r.cliente_id
    where r.calificacion <= p_max order by r.creado_en desc limit least(p_limite, 200)) s);
end $$;

create or replace function public.admin_borrar_resena(p_id uuid) returns void language plpgsql security definer set search_path = '' as $$
begin perform public._exigir_admin(); delete from public.resenas where id = p_id; end $$;

create or replace function public.admin_categoria(p_id int, p_nombre text, p_emoji text, p_tipo text, p_orden int)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  if p_id is null then
    insert into public.categorias (nombre, slug, emoji, tipo, orden)
    values (trim(p_nombre), trim(both '-' from regexp_replace(lower(public.f_unaccent(p_nombre)), '[^a-z0-9]+', '-', 'g')), p_emoji, p_tipo, coalesce(p_orden, 99));
  else
    update public.categorias set nombre = trim(p_nombre), emoji = p_emoji, tipo = p_tipo, orden = coalesce(p_orden, orden) where id = p_id;
  end if;
end $$;

create or replace function public.admin_borrar_categoria(p_id int) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  if exists (select 1 from public.productos where categoria_id = p_id) or exists (select 1 from public.emprendimientos where categoria_id = p_id) then
    raise exception 'Esta categoría tiene negocios o productos. Muévelos a otra antes de borrarla.'; end if;
  delete from public.categorias where id = p_id;
end $$;

create or replace function public.admin_fecha(p_id int, p_nombre text, p_mes int, p_dia int, p_emoji text, p_descripcion text, p_ocasion text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public._exigir_admin();
  if p_mes not between 1 and 12 or p_dia not between 1 and 31 then raise exception 'Fecha no válida'; end if;
  if p_id is null then
    insert into public.fechas_sugeridas (nombre, mes, dia, emoji, descripcion, ocasion) values (trim(p_nombre), p_mes, p_dia, p_emoji, p_descripcion, p_ocasion);
  else
    update public.fechas_sugeridas set nombre = trim(p_nombre), mes = p_mes, dia = p_dia, emoji = p_emoji, descripcion = p_descripcion, ocasion = p_ocasion where id = p_id;
  end if;
end $$;

create or replace function public.admin_borrar_fecha(p_id int) returns void language plpgsql security definer set search_path = '' as $$
begin perform public._exigir_admin(); delete from public.fechas_sugeridas where id = p_id; end $$;

create or replace function public.admin_anunciar(p_titulo text, p_mensaje text, p_rol text default null, p_enlace text default null)
returns int language plpgsql security definer set search_path = '' as $$
declare n int;
begin
  perform public._exigir_admin();
  if length(trim(coalesce(p_titulo,''))) < 3 or length(trim(coalesce(p_mensaje,''))) < 3 then raise exception 'Escribe el título y el mensaje'; end if;
  insert into public.notificaciones (usuario_id, tipo, titulo, mensaje, enlace)
  select p.id, 'nuevo', left(trim(p_titulo), 90), left(trim(p_mensaje), 300), nullif(trim(coalesce(p_enlace,'')), '')
  from public.perfiles p join auth.users u on u.id = p.id
  where (p_rol is null or p.rol = p_rol) and p.rol <> 'admin' and coalesce(u.banned_until <= now(), true);
  get diagnostics n = row_count;
  return n;
end $$;

-- Las funciones de administración solo se ejecutan con sesión iniciada; cada una valida el rol por dentro.
revoke execute on function public.admin_resumen(), public.admin_usuarios(text,text,int,int), public.admin_usuario(uuid,boolean,text),
  public.admin_negocios(text,text), public.admin_negocio(uuid,boolean,boolean), public.admin_productos(text,int), public.admin_producto(uuid,boolean,boolean),
  public.admin_resenas(int,int), public.admin_borrar_resena(uuid), public.admin_categoria(int,text,text,text,int), public.admin_borrar_categoria(int),
  public.admin_fecha(int,text,int,int,text,text,text), public.admin_borrar_fecha(int), public.admin_anunciar(text,text,text,text),
  public._exigir_admin(), public.tg_proteger_perfil(), public.tg_proteger_negocio(), public.tg_proteger_producto() from public, anon;
grant execute on function public.admin_resumen(), public.admin_usuarios(text,text,int,int), public.admin_usuario(uuid,boolean,text),
  public.admin_negocios(text,text), public.admin_negocio(uuid,boolean,boolean), public.admin_productos(text,int), public.admin_producto(uuid,boolean,boolean),
  public.admin_resenas(int,int), public.admin_borrar_resena(uuid), public.admin_categoria(int,text,text,text,int), public.admin_borrar_categoria(int),
  public.admin_fecha(int,text,int,int,text,text,text), public.admin_borrar_fecha(int), public.admin_anunciar(text,text,text,text) to authenticated;
;
