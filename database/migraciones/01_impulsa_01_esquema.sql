-- Migración 20261115000659 · impulsa_01_esquema

create extension if not exists unaccent with schema extensions;
create extension if not exists pg_trgm with schema extensions;
create extension if not exists pg_net;
create extension if not exists pg_cron;

create or replace function public.f_unaccent(t text) returns text
language sql immutable parallel safe set search_path = '' as
$$ select extensions.unaccent('extensions.unaccent'::regdictionary, coalesce(t,'')) $$;

-- ============ Catálogos
create table public.categorias (
  id serial primary key,
  nombre text not null,
  slug text not null unique,
  emoji text not null default '✨',
  tipo text not null default 'producto' check (tipo in ('producto','servicio')),
  imagen_url text,
  orden int not null default 0
);

create table public.fechas_sugeridas (
  id serial primary key,
  nombre text not null,
  mes int not null check (mes between 1 and 12),
  dia int not null check (dia between 1 and 31),
  emoji text not null default '🎁',
  descripcion text,
  ocasion text
);

-- ============ Personas
create table public.perfiles (
  id uuid primary key references auth.users(id) on delete cascade,
  rol text not null default 'cliente' check (rol in ('cliente','emprendedor')),
  nombre text not null,
  apellido text not null default '',
  email text,
  celular text,
  fecha_nacimiento date,
  ciudad text default 'Ocaña, Norte de Santander',
  barrio text,
  avatar_url text,
  avisos jsonb not null default '{"whatsapp":true,"correo":true,"web":true}',
  compra_para text[] not null default '{}',
  presupuesto_min int default 20000,
  presupuesto_max int default 120000,
  onboarding_completo boolean not null default false,
  creado_en timestamptz not null default now()
);

create table public.gustos_cliente (
  cliente_id uuid not null references public.perfiles(id) on delete cascade,
  categoria_id int not null references public.categorias(id) on delete cascade,
  primary key (cliente_id, categoria_id)
);

-- ============ Emprendimientos y productos
create table public.emprendimientos (
  id uuid primary key default gen_random_uuid(),
  propietario_id uuid not null references public.perfiles(id) on delete cascade,
  nombre text not null,
  slug text not null unique,
  descripcion text not null default '',
  categoria_id int references public.categorias(id),
  subcategorias text[] not null default '{}',
  logo_url text,
  portada_url text,
  color text default '16120F',
  tiene_local boolean not null default true,
  direccion text,
  barrio text,
  ciudad text not null default 'Ocaña, Norte de Santander',
  dias_atencion text[] not null default '{L,M,X,J,V,S}',
  abre time default '08:00',
  cierra time default '18:30',
  whatsapp text not null,
  mensaje_whatsapp text not null default '¡Hola! Te vi en Impulsa y me interesa {producto}. ¿Está disponible?',
  instagram text, tiktok text, facebook text, sitio_web text,
  medios_pago text[] not null default '{Nequi,Efectivo}',
  formas_entrega text[] not null default '{"Domicilio en Ocaña"}',
  costo_domicilio int default 5000,
  tiempo_entrega text default 'Mismo día',
  verificado boolean not null default false,
  desde_anio int,
  activo boolean not null default true,
  creado_en timestamptz not null default now()
);
create index on public.emprendimientos (propietario_id);
create index on public.emprendimientos (categoria_id);

create table public.productos (
  id uuid primary key default gen_random_uuid(),
  emprendimiento_id uuid not null references public.emprendimientos(id) on delete cascade,
  categoria_id int references public.categorias(id),
  tipo text not null default 'producto' check (tipo in ('producto','servicio')),
  nombre text not null,
  descripcion text not null default '',
  precio int not null check (precio >= 0),
  precio_antes int,
  stock int not null default 0 check (stock >= 0),
  stock_minimo int not null default 2,
  por_encargo boolean not null default false,
  ocasiones text[] not null default '{}',
  etiquetas text[] not null default '{}',
  imagenes text[] not null default '{}',
  activo boolean not null default true,
  destacado boolean not null default false,
  busqueda tsvector,
  creado_en timestamptz not null default now()
);
create index on public.productos (emprendimiento_id);
create index on public.productos (categoria_id);
create index productos_busqueda_idx on public.productos using gin (busqueda);
create index productos_nombre_trgm on public.productos using gin (public.f_unaccent(lower(nombre)) extensions.gin_trgm_ops);

create table public.promociones (
  id uuid primary key default gen_random_uuid(),
  emprendimiento_id uuid not null references public.emprendimientos(id) on delete cascade,
  producto_id uuid references public.productos(id) on delete cascade,
  titulo text not null,
  descripcion text,
  etiqueta text not null default 'Promo',
  inicia timestamptz not null default now(),
  termina timestamptz not null default now() + interval '7 days',
  activa boolean not null default true,
  creado_en timestamptz not null default now()
);
create index on public.promociones (emprendimiento_id);
create index on public.promociones (producto_id);

-- ============ Actividad del cliente
create table public.favoritos (
  cliente_id uuid not null references public.perfiles(id) on delete cascade,
  producto_id uuid not null references public.productos(id) on delete cascade,
  creado_en timestamptz not null default now(),
  primary key (cliente_id, producto_id)
);
create index on public.favoritos (producto_id);

create table public.seguidores (
  cliente_id uuid not null references public.perfiles(id) on delete cascade,
  emprendimiento_id uuid not null references public.emprendimientos(id) on delete cascade,
  creado_en timestamptz not null default now(),
  primary key (cliente_id, emprendimiento_id)
);
create index on public.seguidores (emprendimiento_id);

create table public.alertas_stock (
  cliente_id uuid not null references public.perfiles(id) on delete cascade,
  producto_id uuid not null references public.productos(id) on delete cascade,
  notificado boolean not null default false,
  creado_en timestamptz not null default now(),
  primary key (cliente_id, producto_id)
);
create index on public.alertas_stock (producto_id);

-- Cada clic en WhatsApp crea un pedido "contactado"; el emprendedor lo confirma como venta.
create table public.pedidos (
  id uuid primary key default gen_random_uuid(),
  cliente_id uuid references public.perfiles(id) on delete set null,
  emprendimiento_id uuid not null references public.emprendimientos(id) on delete cascade,
  producto_id uuid references public.productos(id) on delete set null,
  cantidad int not null default 1,
  total int not null default 0,
  origen text not null default 'perfil' check (origen in ('busqueda_ia','para_ti','calendario','perfil','promo')),
  estado text not null default 'contactado' check (estado in ('contactado','confirmado','cancelado')),
  nota text,
  creado_en timestamptz not null default now()
);
create index on public.pedidos (emprendimiento_id, creado_en);
create index on public.pedidos (cliente_id);
create index on public.pedidos (producto_id);

create table public.visitas (
  id bigserial primary key,
  emprendimiento_id uuid not null references public.emprendimientos(id) on delete cascade,
  producto_id uuid references public.productos(id) on delete cascade,
  cliente_id uuid references public.perfiles(id) on delete set null,
  creado_en timestamptz not null default now()
);
create index on public.visitas (emprendimiento_id, creado_en);
create index on public.visitas (producto_id);
create index on public.visitas (cliente_id);

create table public.resenas (
  id uuid primary key default gen_random_uuid(),
  emprendimiento_id uuid not null references public.emprendimientos(id) on delete cascade,
  producto_id uuid references public.productos(id) on delete set null,
  cliente_id uuid not null references public.perfiles(id) on delete cascade,
  calificacion int not null check (calificacion between 1 and 5),
  comentario text not null default '',
  respuesta text,
  respondido_en timestamptz,
  creado_en timestamptz not null default now()
);
create index on public.resenas (emprendimiento_id);
create index on public.resenas (producto_id);
create index on public.resenas (cliente_id);

create table public.fechas_importantes (
  id uuid primary key default gen_random_uuid(),
  cliente_id uuid not null references public.perfiles(id) on delete cascade,
  tipo text not null default 'cumpleanos' check (tipo in ('cumpleanos','aniversario','compra','especial','otro')),
  titulo text not null,
  persona text,
  relacion text,
  fecha date not null,
  repetir_anual boolean not null default true,
  regalo_idea text,
  presupuesto_max int,
  avisos_dias int[] not null default '{7,3}',
  creado_en timestamptz not null default now()
);
create index on public.fechas_importantes (cliente_id);

create table public.cliente_fechas_sugeridas (
  cliente_id uuid not null references public.perfiles(id) on delete cascade,
  fecha_sugerida_id int not null references public.fechas_sugeridas(id) on delete cascade,
  primary key (cliente_id, fecha_sugerida_id)
);

create table public.notificaciones (
  id uuid primary key default gen_random_uuid(),
  usuario_id uuid not null references public.perfiles(id) on delete cascade,
  tipo text not null default 'general',
  titulo text not null,
  mensaje text not null default '',
  enlace text,
  imagen_url text,
  leida boolean not null default false,
  creado_en timestamptz not null default now()
);
create index on public.notificaciones (usuario_id, creado_en desc);

create table public.busquedas (
  id bigserial primary key,
  cliente_id uuid references public.perfiles(id) on delete set null,
  consulta text not null,
  filtros jsonb,
  resultados int not null default 0,
  creado_en timestamptz not null default now()
);
create index on public.busquedas (cliente_id);

create table public.app_config (clave text primary key, valor text);;
