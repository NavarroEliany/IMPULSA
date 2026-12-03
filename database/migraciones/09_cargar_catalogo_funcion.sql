-- Migración 20261120012850 · cargar_catalogo_funcion

create or replace function public._cargar_catalogo(d jsonb) returns integer language plpgsql security definer set search_path = '' as $$
declare c jsonb; n jsonb; pr jsonb; u uuid; e uuid; total integer := 0; cat integer;
begin
  for c in select * from jsonb_array_elements(d->'cats') loop
    insert into public.categorias (nombre, slug, emoji, tipo, orden)
    values (c->>0, c->>1, c->>2, c->>3, (c->>4)::int) on conflict (slug) do nothing;
  end loop;
  for n in select * from jsonb_array_elements(d->'neg') loop
    continue when exists (select 1 from public.emprendimientos where slug = n->>1);
    select id into cat from public.categorias where slug = n->>2;
    select id into u from auth.users where email = n->>5;
    if u is null then
      u := public.registrar_usuario(n->>5, encode(extensions.gen_random_bytes(18), 'base64'), 'emprendedor', n->>3, n->>4, null, '{}'::jsonb);
    end if;
    insert into public.emprendimientos (propietario_id, nombre, slug, descripcion, categoria_id, subcategorias, color, tiene_local, barrio, ciudad,
      dias_atencion, abre, cierra, whatsapp, mensaje_whatsapp, medios_pago, formas_entrega, costo_domicilio, tiempo_entrega, verificado, desde_anio, activo)
    values (u, n->>0, n->>1, n->>8, cat, array(select jsonb_array_elements_text(n->9)), n->>7, true, n->>6, 'Ocaña',
      array['L','M','X','J','V','S'], (n->>10)::time, (n->>11)::time, n->>13, '¡Hola! Te vi en Impulsa y me interesa {producto}. ¿Está disponible?',
      array['Nequi','Daviplata','Efectivo'],
      case when n->>12 is null then array['Atención en el local','Servicio a domicilio'] else array['Domicilio en Ocaña','Recoger en el local'] end,
      (n->>12)::int, case when n->>12 is null then 'Agenda tu cita' else '30 a 60 minutos' end, (n->>14)::boolean, (n->>15)::int, true)
    returning id into e;
    for pr in select * from jsonb_array_elements(n->16) loop
      insert into public.productos (emprendimiento_id, categoria_id, tipo, nombre, descripcion, precio, stock, stock_minimo, por_encargo,
        ocasiones, etiquetas, imagenes, activo, destacado)
      values (e, cat, case when pr->>1 = 's' then 'servicio' else 'producto' end, pr->>0, pr->>7, (pr->>2)::int, (pr->>3)::int, 3, (pr->>4)::boolean,
        array(select jsonb_array_elements_text(pr->5)), array(select jsonb_array_elements_text(pr->6)), '{}'::text[], true, false);
      total := total + 1;
    end loop;
  end loop;
  return total;
end $$;
revoke all on function public._cargar_catalogo(jsonb) from public, anon, authenticated;
;
