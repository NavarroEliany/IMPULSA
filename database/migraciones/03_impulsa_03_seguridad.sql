-- Migración 20261115001045 · impulsa_03_seguridad

do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

grant usage on schema public to anon, authenticated;
grant select on all tables in schema public to anon, authenticated;
grant insert, update, delete on all tables in schema public to authenticated;
grant insert on public.pedidos, public.visitas, public.busquedas to anon;
grant usage, select on all sequences in schema public to anon, authenticated;
revoke all on public.app_config from anon, authenticated;

-- lectura pública
create policy "lectura publica" on public.categorias for select using (true);
create policy "lectura publica" on public.fechas_sugeridas for select using (true);
create policy "lectura publica" on public.emprendimientos for select using (true);
create policy "lectura publica" on public.promociones for select using (true);
create policy "lectura publica" on public.resenas for select using (true);
create policy "activos o propios" on public.productos for select using (activo or public.es_dueno(emprendimiento_id));

-- perfil propio
create policy "ver mi perfil" on public.perfiles for select to authenticated using (id = (select auth.uid()));
create policy "editar mi perfil" on public.perfiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- dueño del emprendimiento
create policy "crear mi negocio" on public.emprendimientos for insert to authenticated with check (propietario_id = (select auth.uid()));
create policy "editar mi negocio" on public.emprendimientos for update to authenticated using (propietario_id = (select auth.uid())) with check (propietario_id = (select auth.uid()));
create policy "borrar mi negocio" on public.emprendimientos for delete to authenticated using (propietario_id = (select auth.uid()));
create policy "crear mis productos" on public.productos for insert to authenticated with check (public.es_dueno(emprendimiento_id));
create policy "editar mis productos" on public.productos for update to authenticated using (public.es_dueno(emprendimiento_id)) with check (public.es_dueno(emprendimiento_id));
create policy "borrar mis productos" on public.productos for delete to authenticated using (public.es_dueno(emprendimiento_id));
create policy "crear mis promos" on public.promociones for insert to authenticated with check (public.es_dueno(emprendimiento_id));
create policy "editar mis promos" on public.promociones for update to authenticated using (public.es_dueno(emprendimiento_id)) with check (public.es_dueno(emprendimiento_id));
create policy "borrar mis promos" on public.promociones for delete to authenticated using (public.es_dueno(emprendimiento_id));

-- datos propios del cliente
create policy "mis gustos" on public.gustos_cliente for all to authenticated using (cliente_id = (select auth.uid())) with check (cliente_id = (select auth.uid()));
create policy "mis favoritos" on public.favoritos for all to authenticated using (cliente_id = (select auth.uid())) with check (cliente_id = (select auth.uid()));
create policy "mis seguidos" on public.seguidores for all to authenticated using (cliente_id = (select auth.uid())) with check (cliente_id = (select auth.uid()));
create policy "mis alertas" on public.alertas_stock for all to authenticated using (cliente_id = (select auth.uid())) with check (cliente_id = (select auth.uid()));
create policy "mis fechas" on public.fechas_importantes for all to authenticated using (cliente_id = (select auth.uid())) with check (cliente_id = (select auth.uid()));
create policy "mis fechas sugeridas" on public.cliente_fechas_sugeridas for all to authenticated using (cliente_id = (select auth.uid())) with check (cliente_id = (select auth.uid()));
create policy "ver mis notificaciones" on public.notificaciones for select to authenticated using (usuario_id = (select auth.uid()));
create policy "marcar mis notificaciones" on public.notificaciones for update to authenticated using (usuario_id = (select auth.uid())) with check (usuario_id = (select auth.uid()));
create policy "borrar mis notificaciones" on public.notificaciones for delete to authenticated using (usuario_id = (select auth.uid()));

-- pedidos, visitas, búsquedas, reseñas
create policy "registrar contacto" on public.pedidos for insert with check (cliente_id is null or cliente_id = (select auth.uid()));
create policy "ver pedidos" on public.pedidos for select to authenticated using (cliente_id = (select auth.uid()) or public.es_dueno(emprendimiento_id));
create policy "gestionar pedidos" on public.pedidos for update to authenticated using (public.es_dueno(emprendimiento_id)) with check (public.es_dueno(emprendimiento_id));
create policy "registrar visita" on public.visitas for insert with check (cliente_id is null or cliente_id = (select auth.uid()));
create policy "ver visitas" on public.visitas for select to authenticated using (public.es_dueno(emprendimiento_id));
create policy "registrar busqueda" on public.busquedas for insert with check (cliente_id is null or cliente_id = (select auth.uid()));
create policy "ver mis busquedas" on public.busquedas for select to authenticated using (cliente_id = (select auth.uid()));
create policy "escribir resena" on public.resenas for insert to authenticated with check (cliente_id = (select auth.uid()));
create policy "editar mi resena" on public.resenas for update to authenticated using (cliente_id = (select auth.uid())) with check (cliente_id = (select auth.uid()));
create policy "borrar mi resena" on public.resenas for delete to authenticated using (cliente_id = (select auth.uid()));

-- fotos
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('impulsa', 'impulsa', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;
create policy "subir a mi carpeta" on storage.objects for insert to authenticated
  with check (bucket_id = 'impulsa' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "borrar de mi carpeta" on storage.objects for delete to authenticated
  using (bucket_id = 'impulsa' and (storage.foldername(name))[1] = (select auth.uid())::text);;
