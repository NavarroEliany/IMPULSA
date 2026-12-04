-- Resumen del panel con periodo variable (7, 30, 90 o 365 días). Se crea a partir de panel_resumen,
-- cambiando la ventana fija de 30 días por p_dias.
do $$
declare s text;
begin
  s := pg_get_functiondef('public.panel_resumen(uuid)'::regprocedure);
  s := replace(s, 'public.panel_resumen(p_emp uuid)', 'public.panel_resumen_periodo(p_emp uuid, p_dias integer DEFAULT 30)');
  s := replace(s, 'h - 30', 'h - p_dias');
  s := replace(s, 'interval ''60 days''', 'make_interval(days => 2 * p_dias)');
  s := replace(s, 'interval ''30 days''', 'make_interval(days => p_dias)');
  execute s;
end $$;
grant execute on function public.panel_resumen_periodo(uuid, integer) to authenticated, service_role;
