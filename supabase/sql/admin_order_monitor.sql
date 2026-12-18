-- Read-only admin monitoring. Existing order RLS and mutation RPCs unchanged.
BEGIN;

-- Validate profile role on every RPC; no user-supplied admin identity.
CREATE OR REPLACE FUNCTION public.require_order_monitor_admin()
RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = auth.uid() AND p.role = 'admin'
  ) THEN
    RAISE EXCEPTION 'Akses monitoring hanya untuk admin.' USING ERRCODE = '42501';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_order_monitor(
  p_period text,
  p_status text,
  p_payment text,
  p_query text,
  p_after_created timestamptz,
  p_after_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_today date := (pg_catalog.now() AT TIME ZONE 'Asia/Jakarta')::date;
  v_from timestamptz;
  v_until timestamptz;
  v_query text := pg_catalog.lower(pg_catalog.btrim(COALESCE(p_query, '')));
  v_result jsonb;
BEGIN
  PERFORM public.require_order_monitor_admin();
  IF p_period IS NULL OR p_period NOT IN ('today', 'week', 'all')
     OR p_status IS NULL OR p_status NOT IN ('all', 'menunggu', 'diproses', 'siap_diambil', 'selesai', 'dibatalkan')
     OR p_payment IS NULL OR p_payment NOT IN ('all', 'belum_lunas', 'lunas', 'menunggu_refund', 'refunded')
     OR pg_catalog.char_length(v_query) > 100
     OR (p_after_created IS NULL) <> (p_after_id IS NULL)
     OR (p_after_created IS NOT NULL AND NOT pg_catalog.isfinite(p_after_created))
  THEN
    RAISE EXCEPTION 'Filter monitoring tidak valid.' USING ERRCODE = '22023';
  END IF;

  IF p_period = 'today' THEN
    v_from := v_today::timestamp AT TIME ZONE 'Asia/Jakarta';
  ELSIF p_period = 'week' THEN
    v_from := (v_today - 6)::timestamp AT TIME ZONE 'Asia/Jakarta';
  END IF;
  IF p_period <> 'all' THEN
    v_until := (v_today + 1)::timestamp AT TIME ZONE 'Asia/Jakarta';
  END IF;

  WITH filtered AS MATERIALIZED (
    SELECT
      o.id, o.buyer_id, o.kantin_id,
      COALESCE(NULLIF(o.nama_kantin, ''), k.nama, 'Kantin') AS nama_kantin,
      COALESCE(NULLIF(p.nama, ''), 'Pembeli') AS buyer_name,
      o.status, o.status_pembayaran, o.metode_pembayaran, o.total,
      o.created_at, o.jam_ambil
    FROM public.orders o
    LEFT JOIN public.kantins k ON k.id = o.kantin_id
    LEFT JOIN public.profiles p ON p.id = o.buyer_id
    WHERE (v_from IS NULL OR o.created_at >= v_from)
      AND (v_until IS NULL OR o.created_at < v_until)
      AND (p_status = 'all' OR o.status = p_status)
      AND (p_payment = 'all' OR o.status_pembayaran = p_payment)
      AND (v_query = ''
        OR pg_catalog.strpos(pg_catalog.lower(COALESCE(o.nama_kantin, k.nama, '')), v_query) > 0
        OR pg_catalog.strpos(pg_catalog.lower(COALESCE(p.nama, '')), v_query) > 0
        OR pg_catalog.strpos(o.id::text, v_query) > 0)
  ),
  stats AS (
    SELECT count(*) AS total_count,
      count(*) FILTER (WHERE status IN ('menunggu','diproses','siap_diambil')) AS active_count,
      count(*) FILTER (WHERE status = 'selesai') AS completed_count,
      count(*) FILTER (WHERE status = 'dibatalkan') AS cancelled_count,
      count(*) FILTER (WHERE status_pembayaran = 'menunggu_refund') AS pending_refund_count,
      count(*) FILTER (WHERE status_pembayaran = 'refunded') AS refunded_count,
      COALESCE(sum(total) FILTER (WHERE status = 'selesai' AND status_pembayaran = 'lunas'), 0) AS completed_value,
      COALESCE(sum(total) FILTER (WHERE status_pembayaran = 'menunggu_refund'), 0) AS pending_refund_value
    FROM filtered
  ),
  page AS (
    SELECT * FROM filtered
    WHERE p_after_created IS NULL
      OR (created_at, id) < (p_after_created, p_after_id)
    ORDER BY created_at DESC, id DESC
    LIMIT 26
  )
  SELECT pg_catalog.jsonb_build_object(
    'summary', (SELECT pg_catalog.to_jsonb(stats) FROM stats),
    'has_more', (SELECT count(*) > 25 FROM page),
    'orders', COALESCE((
      SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(x) ORDER BY x.created_at DESC, x.id DESC)
      FROM (SELECT * FROM page ORDER BY created_at DESC, id DESC LIMIT 25) x
    ), '[]'::jsonb)
  ) INTO v_result;
  RETURN v_result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_order_monitor_detail(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_order jsonb;
  v_items jsonb;
BEGIN
  PERFORM public.require_order_monitor_admin();
  SELECT pg_catalog.jsonb_build_object(
    'id', o.id, 'buyer_id', o.buyer_id, 'kantin_id', o.kantin_id,
    'buyer_name', COALESCE(NULLIF(p.nama, ''), 'Pembeli'),
    'nama_kantin', COALESCE(NULLIF(o.nama_kantin, ''), k.nama, 'Kantin'),
    'status', o.status, 'status_pembayaran', o.status_pembayaran,
    'metode_pembayaran', o.metode_pembayaran, 'total', o.total,
    'created_at', o.created_at, 'jam_ambil', o.jam_ambil,
    'processed_at', o.processed_at, 'ready_at', o.ready_at,
    'completed_at', o.completed_at, 'cancelled_at', o.cancelled_at,
    'cancelled_by', o.cancelled_by, 'alasan_pembatalan', o.alasan_pembatalan,
    'paid_at', o.paid_at, 'paid_by', o.paid_by,
    'refunded_at', o.refunded_at, 'refunded_by', o.refunded_by,
    'catatan_pesanan', o.catatan_pesanan
  ) INTO v_order
  FROM public.orders o
  LEFT JOIN public.kantins k ON k.id = o.kantin_id
  LEFT JOIN public.profiles p ON p.id = o.buyer_id
  WHERE o.id = p_order_id;
  IF v_order IS NULL THEN
    RAISE EXCEPTION 'Pesanan tidak ditemukan.' USING ERRCODE = 'P0002';
  END IF;

  SELECT COALESCE(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
    'nama_menu', i.nama_menu, 'jumlah', i.jumlah,
    'harga_satuan', i.harga_satuan, 'subtotal', i.subtotal
  ) ORDER BY i.id), '[]'::jsonb) INTO v_items
  FROM public.order_items i WHERE i.order_id = p_order_id;

  RETURN pg_catalog.jsonb_build_object('order', v_order, 'items', v_items);
END;
$function$;

REVOKE ALL ON FUNCTION public.require_order_monitor_admin() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_order_monitor(text,text,text,text,timestamptz,uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_order_monitor_detail(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_order_monitor(text,text,text,text,timestamptz,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_order_monitor_detail(uuid) TO authenticated;
COMMIT;
