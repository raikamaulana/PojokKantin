-- Read-only verification. No buyer personal information is returned.
SELECT
  t.tgname,
  t.tgenabled,
  p.proname,
  p.prosecdef AS security_definer,
  pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
    AS authenticated_execute,
  pg_catalog.has_function_privilege('anon', p.oid, 'EXECUTE')
    AS anon_execute,
  pg_catalog.pg_get_triggerdef(t.oid) AS trigger_definition
FROM pg_catalog.pg_trigger t
JOIN pg_catalog.pg_proc p ON p.oid = t.tgfoid
WHERE t.tgrelid = 'public.orders'::regclass
  AND NOT t.tgisinternal
  AND t.tgname IN (
    'trg_notify_buyer_order_event',
    'trg_notify_seller_order_created',
    'orders_validate_payment'
  )
ORDER BY t.tgname;

SELECT
  c.relrowsecurity AS rls_enabled,
  pg_catalog.has_table_privilege('authenticated', c.oid, 'SELECT')
    AS authenticated_select,
  pg_catalog.has_table_privilege('authenticated', c.oid, 'INSERT')
    AS authenticated_insert,
  pg_catalog.has_table_privilege('authenticated', c.oid, 'UPDATE')
    AS authenticated_update,
  pg_catalog.has_table_privilege('authenticated', c.oid, 'DELETE')
    AS authenticated_delete,
  EXISTS (
    SELECT 1 FROM pg_catalog.pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public' AND tablename = 'notifications'
  ) AS realtime_enabled
FROM pg_catalog.pg_class c
WHERE c.oid = 'public.notifications'::regclass;

SELECT type, count(*) AS total
FROM public.notifications
WHERE type LIKE 'order_buyer_%'
GROUP BY type
ORDER BY type;
