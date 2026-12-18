-- Optional integration test in Supabase SQL Editor (postgres).
-- Tests the real trigger function using a temporary fixture table.
-- Does not create/modify real orders or leave any notifications behind.
BEGIN;

CREATE TEMP TABLE phase86_order_fixture (
  id uuid PRIMARY KEY,
  buyer_id uuid NOT NULL,
  nama_kantin text,
  status text NOT NULL,
  status_pembayaran text NOT NULL
) ON COMMIT DROP;

CREATE TRIGGER test_buyer_event
AFTER UPDATE ON phase86_order_fixture
FOR EACH ROW
WHEN (
  OLD.status IS DISTINCT FROM NEW.status
  OR OLD.status_pembayaran IS DISTINCT FROM NEW.status_pembayaran
)
EXECUTE FUNCTION public.notify_buyer_order_event();

DO $test$
DECLARE
  v_buyer uuid;
  v_a uuid := pg_catalog.gen_random_uuid();
  v_b uuid := pg_catalog.gen_random_uuid();
  v_c uuid := pg_catalog.gen_random_uuid();
  v_expected text[] := ARRAY[
    'order_buyer_processing', 'order_buyer_ready', 'order_buyer_paid',
    'order_buyer_completed', 'order_buyer_cancelled',
    'order_buyer_refund_pending', 'order_buyer_refunded'
  ];
BEGIN
  SELECT id INTO v_buyer FROM public.profiles LIMIT 1;
  IF v_buyer IS NULL THEN
    RAISE EXCEPTION 'Test membutuhkan minimal satu profil yang sudah ada.';
  END IF;

  INSERT INTO phase86_order_fixture VALUES
    (v_a, v_buyer, 'Fixture A', 'menunggu', 'belum_lunas'),
    (v_b, v_buyer, 'Fixture B', 'menunggu', 'belum_lunas'),
    (v_c, v_buyer, NULL, 'siap_diambil', 'lunas');

  -- Normal order, payment, completion. Same-state retries must not notify.
  UPDATE phase86_order_fixture SET status = 'diproses' WHERE id = v_a;
  UPDATE phase86_order_fixture SET status = 'diproses' WHERE id = v_a;
  UPDATE phase86_order_fixture SET nama_kantin = 'Fixture A updated' WHERE id = v_a;
  UPDATE phase86_order_fixture SET status = 'siap_diambil' WHERE id = v_a;
  UPDATE phase86_order_fixture SET status_pembayaran = 'lunas' WHERE id = v_a;
  UPDATE phase86_order_fixture SET status = 'selesai' WHERE id = v_a;

  -- Unpaid cancellation and paid cancellation with refund.
  UPDATE phase86_order_fixture SET status = 'dibatalkan' WHERE id = v_b;
  UPDATE phase86_order_fixture SET
    status = 'dibatalkan', status_pembayaran = 'menunggu_refund'
    WHERE id = v_c;
  UPDATE phase86_order_fixture SET status_pembayaran = 'refunded' WHERE id = v_c;
  UPDATE phase86_order_fixture SET status_pembayaran = 'refunded' WHERE id = v_c;

  IF (SELECT count(*) FROM public.notifications
      WHERE reference_id IN (v_a, v_b, v_c)) <> 7 THEN
    RAISE EXCEPTION 'FAIL: expected exactly seven notifications.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.notifications
    WHERE reference_id IN (v_a, v_b, v_c)
      AND (recipient_id <> v_buyer OR read_at IS NOT NULL)
  ) THEN
    RAISE EXCEPTION 'FAIL: invalid recipient or read state.';
  END IF;

  IF EXISTS (
    SELECT 1 FROM pg_catalog.unnest(v_expected) AS e(event_type)
    WHERE (SELECT count(*) FROM public.notifications n
      WHERE n.reference_id IN (v_a, v_b, v_c) AND n.type = e.event_type) <> 1
  ) THEN
    RAISE EXCEPTION 'FAIL: missing or duplicated event.';
  END IF;

  IF (SELECT count(*) FROM public.notifications WHERE reference_id = v_a
      AND type IN ('order_buyer_processing', 'order_buyer_ready',
        'order_buyer_paid', 'order_buyer_completed')) <> 4
     OR NOT EXISTS (SELECT 1 FROM public.notifications WHERE reference_id = v_b
       AND type = 'order_buyer_cancelled')
     OR (SELECT count(*) FROM public.notifications WHERE reference_id = v_c
       AND type IN ('order_buyer_refund_pending', 'order_buyer_refunded')) <> 2
  THEN
    RAISE EXCEPTION 'FAIL: event references do not match fixture order.';
  END IF;
END;
$test$;

-- Rollback includes all temporary fixture notifications and table changes.
ROLLBACK;
SELECT 'PASS: 7 events, correct recipient/reference, no duplicate, rolled back' AS result;
