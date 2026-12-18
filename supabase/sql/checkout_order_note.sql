-- Atomic, idempotent note wrapper. Existing six-argument checkout RPC retained.
BEGIN;
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS catatan_pesanan text;
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conrelid='public.orders'::regclass AND conname='orders_catatan_length_check') THEN
    ALTER TABLE public.orders ADD CONSTRAINT orders_catatan_length_check
      CHECK (catatan_pesanan IS NULL OR char_length(catatan_pesanan) <= 500);
  END IF;
  IF to_regprocedure('public.create_order(uuid,jsonb,timestamp with time zone,text,uuid,numeric)') IS NULL THEN
    RAISE EXCEPTION 'RPC create_order belum sesuai fase 8.3.';
  END IF;
END;
$$;
CREATE OR REPLACE FUNCTION public.create_order_with_note(
  p_kantin_id uuid, p_items jsonb, p_jam_ambil timestamptz,
  p_metode_pembayaran text, p_checkout_request_id uuid,
  p_expected_total numeric, p_catatan_pesanan text
)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_user uuid;
  v_existing uuid;
  v_existing_note text;
  v_order uuid;
  v_note text := NULLIF(btrim(p_catatan_pesanan), '');
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(91009::bigint);
  v_user := public.require_order_user();
  IF char_length(v_note) > 500 THEN
    RAISE EXCEPTION 'Catatan pesanan maksimal 500 karakter.';
  END IF;
  SELECT id, catatan_pesanan INTO v_existing, v_existing_note
  FROM public.orders WHERE buyer_id = v_user AND checkout_request_id = p_checkout_request_id;
  -- Original RPC retains payload comparison, authoritative prices, pickup, ownership.
  v_order := public.create_order(p_kantin_id, p_items, p_jam_ambil,
      p_metode_pembayaran, p_checkout_request_id, p_expected_total);
  IF v_existing IS NOT NULL THEN
    IF v_order IS DISTINCT FROM v_existing OR v_existing_note IS DISTINCT FROM v_note THEN
      RAISE EXCEPTION 'ID request checkout sudah digunakan untuk transaksi yang berbeda.';
    END IF;
    RETURN v_order;
  END IF;
  UPDATE public.orders SET catatan_pesanan = v_note
    WHERE id = v_order AND buyer_id = v_user;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pesanan tidak ditemukan.'; END IF;
  RETURN v_order;
END;
$$;
REVOKE ALL ON FUNCTION public.create_order_with_note(uuid,jsonb,timestamptz,text,uuid,numeric,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_order_with_note(uuid,jsonb,timestamptz,text,uuid,numeric,text) TO authenticated;
COMMIT;
SELECT has_function_privilege('authenticated', 'public.create_order_with_note(uuid,jsonb,timestamptz,text,uuid,numeric,text)', 'EXECUTE') AS authenticated_execute;
