-- Metadata only; no real buyer/order information.
SELECT
  p.proname,
  p.prosecdef AS security_definer,
  pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute,
  pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_execute,
  pg_catalog.pg_get_functiondef(p.oid) LIKE '%require_order_monitor_admin()%' AS admin_guard
FROM pg_catalog.pg_proc p
JOIN pg_catalog.pg_namespace n ON p.pronamespace = n.oid
WHERE n.nspname = 'public'
  AND p.proname IN ('require_order_monitor_admin','admin_order_monitor','admin_order_monitor_detail')
ORDER BY p.proname;

SELECT
  strpos(pg_get_functiondef(p.oid), 'Pengambilan minimal 10 menit dari sekarang.') > 0 AS outside_minimum_10,
  strpos(pg_get_functiondef(p.oid), 'Pengambilan maksimal 15 menit dari sekarang.') > 0 AS outside_maximum_15,
  strpos(pg_get_functiondef(p.oid), 'Waktu pengambilan minimal 15 menit dari sekarang.') > 0 AS inside_minimum_15,
  strpos(pg_get_functiondef(p.oid), 'v_now + INTERVAL ''30 minutes''') = 0 AS old_limit_removed,
  strpos(pg_get_functiondef(p.oid), 'Pengambilan pesanan harus pada hari yang sama.') > 0 AS same_day_preserved,
  p.prosecdef AS security_definer,
  has_function_privilege('authenticated',p.oid,'EXECUTE') AS internal_authenticated_execute
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'create_order_internal';

SELECT c.relname AS table_name, c.relrowsecurity AS rls_enabled,
  pg_catalog.has_table_privilege('authenticated', c.oid, 'INSERT') AS authenticated_insert,
  pg_catalog.has_table_privilege('authenticated', c.oid, 'UPDATE') AS authenticated_update,
  pg_catalog.has_table_privilege('authenticated', c.oid, 'DELETE') AS authenticated_delete
FROM pg_catalog.pg_class c
WHERE c.oid IN ('public.orders'::regclass, 'public.order_items'::regclass)
ORDER BY c.relname;
