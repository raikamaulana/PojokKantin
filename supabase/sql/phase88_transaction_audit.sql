-- Phase 8.8: read-only audit. No customer IDs or individual transaction data.
BEGIN TRANSACTION READ ONLY;

-- Query 1: function availability/security. All rows should show passed=true.
WITH expected(signature, client_execute) AS (VALUES
  ('public.create_order(uuid,jsonb,timestamptz,text,uuid,numeric)', true),
  ('public.create_order_with_note(uuid,jsonb,timestamptz,text,uuid,numeric,text)', true),
  ('public.create_order_internal(uuid,jsonb,timestamptz,text,uuid)', false),
  ('public.require_order_user()', false),
  ('public.update_order_status(uuid,text)', true),
  ('public.cancel_order(uuid,text)', true),
  ('public.confirm_payment(uuid)', true),
  ('public.confirm_refund(uuid)', true),
  ('public.require_payment_order_owner(uuid)', false),
  ('public.get_order_buyer(uuid)', true),
  ('public.notify_buyer_order_event()', false),
  ('public.notify_seller_order_created()', false),
  ('public.admin_order_monitor(text,text,text,text,timestamptz,uuid)', true),
  ('public.admin_order_monitor_detail(uuid)', true),
  ('public.require_order_monitor_admin()', false),
  ('public.mark_all_order_notifications_read()', true),
  ('public.delete_read_order_notifications()', true)
)
SELECT e.signature, p.oid IS NOT NULL AS installed,
  p.prosecdef AS security_definer,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute,
  has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_execute,
  p.proconfig AS security_settings,
  COALESCE(p.prosecdef AND
    has_function_privilege('authenticated', p.oid, 'EXECUTE') = e.client_execute AND
    NOT has_function_privilege('anon', p.oid, 'EXECUTE'), false) AS passed
FROM expected e LEFT JOIN pg_proc p ON p.oid = to_regprocedure(e.signature)
ORDER BY e.signature;

-- Query 2: direct access. Orders and items are read-only; notifications
-- can allow scoped UPDATE/DELETE under earlier notification policies.
SELECT c.relname AS table_name, c.relrowsecurity AS rls_enabled,
  has_table_privilege('authenticated', c.oid, 'SELECT') AS authenticated_select,
  has_table_privilege('authenticated', c.oid, 'INSERT') AS authenticated_insert,
  has_table_privilege('authenticated', c.oid, 'UPDATE') AS authenticated_update,
  has_table_privilege('authenticated', c.oid, 'DELETE') AS authenticated_delete,
  has_table_privilege('anon', c.oid, 'SELECT') AS anon_select,
  (c.relrowsecurity AND
   has_table_privilege('authenticated', c.oid, 'SELECT') AND
   NOT has_table_privilege('authenticated', c.oid, 'INSERT') AND
   (c.relname = 'notifications' OR (
     NOT has_table_privilege('authenticated', c.oid, 'UPDATE') AND
     NOT has_table_privilege('authenticated', c.oid, 'DELETE'))) AND
   NOT has_table_privilege('anon', c.oid, 'SELECT')) AS passed
FROM pg_class c WHERE c.oid IN (
  'public.orders'::regclass, 'public.order_items'::regclass, 'public.notifications'::regclass
)
ORDER BY c.relname;

-- Query 3: RLS policy definitions. Inspect; not equivalent to actual RLS tests.
SELECT tablename, policyname, roles, cmd, qual, with_check
FROM pg_policies
WHERE schemaname = 'public' AND tablename IN ('orders','order_items','notifications')
ORDER BY tablename, policyname;

-- Query 4: required triggers must be installed and enabled.
WITH expected(name) AS (VALUES
  ('orders_updated_at'), ('orders_validate_payment'),
  ('trg_notify_seller_order_created'), ('trg_notify_buyer_order_event')
)
SELECT e.name, t.tgenabled,
  COALESCE(t.tgenabled IN ('O','A'), false) AS passed
FROM expected e LEFT JOIN pg_trigger t ON t.tgname = e.name
  AND t.tgrelid = 'public.orders'::regclass AND NOT t.tgisinternal
ORDER BY e.name;

-- Query 5: expected pickup/checkout contract (string checks only).
WITH defs AS (
  SELECT pg_get_functiondef(to_regprocedure(
    'public.create_order_internal(uuid,jsonb,timestamptz,text,uuid)')) AS pickup,
  pg_get_functiondef(to_regprocedure('public.update_order_status(uuid,text)')) AS completion,
  pg_get_functiondef(to_regprocedure('public.require_order_user()')) AS buyer_guard
)
SELECT
  strpos(pickup, 'Pengambilan minimal 10 menit dari sekarang.') > 0 AS outside_min_10,
  strpos(pickup, 'Pengambilan maksimal 15 menit dari sekarang.') > 0 AS outside_max_15,
  strpos(pickup, 'Waktu pengambilan minimal 15 menit dari sekarang.') > 0 AS inside_min_15,
  strpos(pickup, 'Pengambilan pesanan harus pada hari yang sama.') > 0 AS same_day,
  strpos(pickup, 'v_now + INTERVAL ''30 minutes''') = 0 AS old_limit_removed,
  strpos(completion, 'Pembayaran harus lunas sebelum pesanan diselesaikan.') > 0 AS completion_requires_payment,
  strpos(buyer_guard, 'p.role IN (''user'', ''penjual'')') > 0 AS checkout_role_guard
FROM defs;

-- Query 6: Realtime is enabled for the notification table.
SELECT EXISTS (
  SELECT 1 FROM pg_publication_tables
  WHERE pubname = 'supabase_realtime' AND schemaname = 'public'
    AND tablename = 'notifications'
) AS realtime_notifications;

-- Query 7: integrity aggregates only. Expected anomaly_count=0.
-- If older demo rows are inconsistent, investigate rather than deleting them.
WITH item_totals AS (
  SELECT order_id, count(*) AS item_count, sum(subtotal) AS amount
  FROM public.order_items GROUP BY order_id
), anomalies AS (
  SELECT 'order_has_no_items' AS check_name, count(*) AS anomaly_count
  FROM public.orders o LEFT JOIN item_totals i ON i.order_id = o.id
  WHERE i.order_id IS NULL
  UNION ALL
  SELECT 'order_snapshot_total_mismatch', count(*)
  FROM public.orders o JOIN item_totals i ON i.order_id = o.id
  WHERE o.total IS DISTINCT FROM i.amount
  UNION ALL
  SELECT 'invalid_item_subtotal', count(*) FROM public.order_items
  WHERE subtotal IS DISTINCT FROM harga_satuan * jumlah
  UNION ALL
  SELECT 'completed_not_paid', count(*) FROM public.orders
  WHERE status = 'selesai' AND status_pembayaran IS DISTINCT FROM 'lunas'
  UNION ALL
  SELECT 'refund_without_cancellation', count(*) FROM public.orders
  WHERE status_pembayaran IN ('menunggu_refund','refunded') AND status <> 'dibatalkan'
  UNION ALL
  SELECT 'cancelled_still_paid', count(*) FROM public.orders
  WHERE status = 'dibatalkan' AND status_pembayaran = 'lunas'
  UNION ALL
  SELECT 'payment_metadata_mismatch', count(*) FROM public.orders
  WHERE (status_pembayaran = 'belum_lunas' AND (paid_at IS NOT NULL OR paid_by IS NOT NULL))
     OR (status_pembayaran IN ('lunas','menunggu_refund','refunded')
          AND (paid_at IS NULL OR paid_by IS NULL))
  UNION ALL
  SELECT 'refund_metadata_mismatch', count(*) FROM public.orders
  WHERE (status_pembayaran = 'refunded' AND
         (refunded_at IS NULL OR refunded_by IS NULL OR refunded_at < paid_at))
     OR (status_pembayaran <> 'refunded' AND (refunded_at IS NOT NULL OR refunded_by IS NOT NULL))
  UNION ALL
  SELECT 'duplicate_checkout_request', count(*) FROM (
    SELECT buyer_id, checkout_request_id FROM public.orders
    WHERE checkout_request_id IS NOT NULL
    GROUP BY buyer_id, checkout_request_id HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT 'duplicate_order_menu', count(*) FROM (
    SELECT order_id, menu_id FROM public.order_items
    GROUP BY order_id, menu_id HAVING count(*) > 1
  ) d
  UNION ALL
  SELECT 'item_kantin_mismatch', count(*) FROM public.order_items i
  JOIN public.orders o ON i.order_id = o.id WHERE i.kantin_id <> o.kantin_id
)
SELECT check_name, anomaly_count, anomaly_count = 0 AS passed
FROM anomalies ORDER BY check_name;

COMMIT;
