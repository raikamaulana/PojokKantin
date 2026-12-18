-- OPTIONAL, run on test/staging DB with explicit test account IDs.
-- All fixture writes rolled back by nested exception AND outer ROLLBACK.
-- Do not use a production DB or real customer accounts. No external
-- payment/refund is performed. Existing orders are never mutated.
-- Fill these four UUIDs before running the entire script as postgres:
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
DO $test$
DECLARE
  v_kantin_id uuid := NULL; -- ID kantin pengujian
  v_buyer_id uuid := NULL;  -- ID akun pembeli pengujian
  v_other_id uuid := NULL;  -- ID akun pembeli lain, bukan penjual kantin ini
  v_admin_id uuid := NULL;  -- ID akun admin pengujian

  v_kantin public.kantins%ROWTYPE;
  v_menu public.menus%ROWTYPE;
  v_seller_id uuid;
  v_now timestamptz;
  v_local timestamp;
  v_pickup timestamptz;
  v_items jsonb;
  v_request uuid;
  v_bad_request uuid;
  v_order_a uuid;
  v_order_b uuid;
  v_order_c uuid;
  v_result uuid;
  v_detail jsonb;
  v_count bigint;
  v_expected text[];
  v_actual text[];
BEGIN
  IF v_kantin_id IS NULL OR v_buyer_id IS NULL OR v_other_id IS NULL OR v_admin_id IS NULL THEN
    RAISE EXCEPTION 'Isi empat UUID akun/kantin pengujian dahulu.';
  END IF;

  SELECT * INTO v_kantin FROM public.kantins WHERE id = v_kantin_id;
  IF NOT FOUND OR v_kantin.status <> 'approved' OR NOT v_kantin.is_open THEN
    RAISE EXCEPTION 'Kantin pengujian harus approved dan sedang buka.';
  END IF;
  v_seller_id := v_kantin.owner_id;
  IF v_seller_id IN (v_buyer_id, v_other_id, v_admin_id)
      OR v_buyer_id IN (v_other_id,v_admin_id) OR v_other_id = v_admin_id THEN
    RAISE EXCEPTION 'Gunakan empat akun yang berbeda.';
  END IF;

  IF (SELECT count(*) FROM public.profiles p JOIN auth.users u ON u.id = p.id
      WHERE p.id IN (v_buyer_id,v_other_id)
        AND p.role IN ('user','penjual') AND p.profile_completed
        AND u.email_confirmed_at IS NOT NULL AND lower(trim(u.email)) = p.email) <> 2
    OR NOT EXISTS (SELECT 1 FROM public.profiles p JOIN auth.users u ON u.id=p.id
      WHERE p.id=v_seller_id AND p.role='penjual' AND p.profile_completed
        AND u.email_confirmed_at IS NOT NULL AND lower(trim(u.email))=p.email)
    OR NOT EXISTS (SELECT 1 FROM public.profiles WHERE id=v_admin_id AND role='admin') THEN
    RAISE EXCEPTION 'Profil fixture belum sesuai role, profil lengkap atau verifikasi email.';
  END IF;

  SELECT * INTO v_menu FROM public.menus m
  WHERE m.kantin_id = v_kantin_id AND m.tersedia AND m.deleted_at IS NULL
    AND m.harga BETWEEN 1 AND 100000000 AND m.harga = trunc(m.harga)
  ORDER BY m.id LIMIT 1;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Tambahkan minimal satu menu fixture yang tersedia.';
  END IF;
  IF v_kantin.jam_buka IS NULL OR v_kantin.jam_tutup IS NULL
     OR v_kantin.jam_buka >= v_kantin.jam_tutup OR v_kantin.jam_tutup=TIME '24:00:00' THEN
    RAISE EXCEPTION 'Jam operasional fixture tidak valid.';
  END IF;

  v_now := clock_timestamp();
  v_local := v_now AT TIME ZONE 'Asia/Jakarta';
  IF v_local::time >= v_kantin.jam_buka AND v_local::time < v_kantin.jam_tutup THEN
    v_pickup := v_now + interval '18 minutes';
    IF (v_pickup AT TIME ZONE 'Asia/Jakarta')::time > v_kantin.jam_tutup THEN
      RAISE EXCEPTION 'Waktu uji terlalu dekat jam tutup. Ulang saat tersedia minimal 18 menit.';
    END IF;
  ELSE
    v_pickup := v_now + interval '12 minutes';
  END IF;
  IF (v_pickup AT TIME ZONE 'Asia/Jakarta')::date <> v_local::date THEN
    RAISE EXCEPTION 'Waktu uji terlalu dekat pergantian hari WIB.';
  END IF;
  v_items := jsonb_build_array(jsonb_build_object('menu_id',v_menu.id,'jumlah',1));

  -- Begin subtransaction. Its success sentinel rolls back ALL writes below.
  BEGIN
    PERFORM set_config('request.jwt.claim.sub',v_buyer_id::text,true);
    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_buyer_id,'role','authenticated')::text,true);
    IF auth.uid() IS DISTINCT FROM v_buyer_id THEN
      RAISE EXCEPTION 'Simulasi identitas gagal.';
    END IF;

    -- Real checkout RPC: create, retry exact payload, conflicting note,
    -- incorrect total must not create an extra order.
    v_request := gen_random_uuid();
    v_order_a := public.create_order_with_note(v_kantin_id,v_items,v_pickup,'tunai',v_request,v_menu.harga,'QA rollback');
    v_result := public.create_order_with_note(v_kantin_id,v_items,v_pickup,'tunai',v_request,v_menu.harga,'QA rollback');
    IF v_order_a IS DISTINCT FROM v_result THEN
      RAISE EXCEPTION 'FAIL: retry menghasilkan ID berbeda.';
    END IF;
    SELECT count(*) INTO v_count FROM public.orders WHERE buyer_id=v_buyer_id AND checkout_request_id=v_request;
    IF v_count <> 1 THEN RAISE EXCEPTION 'FAIL: retry tidak idempotent.'; END IF;
    IF NOT EXISTS (SELECT 1 FROM public.orders WHERE id=v_order_a AND catatan_pesanan='QA rollback'
        AND total=v_menu.harga AND status='menunggu' AND status_pembayaran='belum_lunas') THEN
      RAISE EXCEPTION 'FAIL: snapshot checkout tidak sesuai.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.order_items WHERE order_id=v_order_a AND menu_id=v_menu.id
        AND jumlah=1 AND harga_satuan=v_menu.harga AND subtotal=v_menu.harga) THEN
      RAISE EXCEPTION 'FAIL: snapshot item tidak sesuai.';
    END IF;
    BEGIN
      PERFORM public.create_order_with_note(v_kantin_id,v_items,v_pickup,'tunai',v_request,v_menu.harga,'QA changed');
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: retry dengan catatan berbeda diterima.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'ID request checkout sudah digunakan untuk transaksi yang berbeda.' THEN RAISE; END IF;
    END;
    v_bad_request := gen_random_uuid();
    BEGIN
      PERFORM public.create_order_with_note(v_kantin_id,v_items,v_pickup,'tunai',v_bad_request,v_menu.harga+1,'QA bad price');
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: total keliru diterima.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'Harga pesanan telah berubah. Silakan periksa kembali keranjang.' THEN RAISE; END IF;
    END;
    IF EXISTS (SELECT 1 FROM public.orders WHERE buyer_id=v_buyer_id AND checkout_request_id=v_bad_request) THEN
      RAISE EXCEPTION 'FAIL: penolakan harga meninggalkan order.';
    END IF;

    -- Two more fixture orders: unpaid cancellation and paid-refund branch.
    v_order_b := public.create_order_with_note(v_kantin_id,v_items,v_pickup,'tunai',gen_random_uuid(),v_menu.harga,'QA cancel');
    v_order_c := public.create_order_with_note(v_kantin_id,v_items,v_pickup,'transfer',gen_random_uuid(),v_menu.harga,'QA refund');
    PERFORM public.cancel_order(v_order_b,'QA cancel');
    IF NOT EXISTS (SELECT 1 FROM public.orders WHERE id=v_order_b AND status='dibatalkan' AND status_pembayaran='belum_lunas'
      AND cancelled_by=v_buyer_id AND cancelled_at IS NOT NULL) THEN
      RAISE EXCEPTION 'FAIL: pembatalan belum lunas.';
    END IF;

    EXECUTE 'SET LOCAL ROLE authenticated';
    SELECT count(*) INTO v_count FROM public.orders WHERE id=v_order_a;
    IF v_count <> 1 THEN RAISE EXCEPTION 'FAIL: pembeli tidak dapat melihat order sendiri.'; END IF;
    EXECUTE 'RESET ROLE';

    -- Non-owner cannot mutate or access monitor.
    PERFORM set_config('request.jwt.claim.sub',v_other_id::text,true);
    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_other_id,'role','authenticated')::text,true);
    BEGIN
      PERFORM public.update_order_status(v_order_a,'diproses');
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: bukan penjual dapat mengubah status.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'Anda tidak memiliki akses untuk memproses pesanan ini.' THEN RAISE; END IF;
    END;
    BEGIN
      PERFORM public.cancel_order(v_order_a,'QA unauthorized');
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: akun lain dapat membatalkan.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'Anda tidak memiliki akses untuk membatalkan pesanan ini.' THEN RAISE; END IF;
    END;
    BEGIN
      PERFORM public.admin_order_monitor_detail(v_order_a);
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: nonadmin dapat membuka monitor.';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;

    -- Verify actual SELECT RLS with authenticated role, not postgres bypass.
    EXECUTE 'SET LOCAL ROLE authenticated';
    SELECT count(*) INTO v_count FROM public.orders WHERE id=v_order_a;
    IF v_count <> 0 THEN RAISE EXCEPTION 'FAIL: RLS order bocor ke akun lain.'; END IF;
    SELECT count(*) INTO v_count FROM public.order_items WHERE order_id=v_order_a;
    IF v_count <> 0 THEN RAISE EXCEPTION 'FAIL: RLS order_items bocor.'; END IF;
    SELECT count(*) INTO v_count FROM public.notifications WHERE reference_id=v_order_a;
    IF v_count <> 0 THEN RAISE EXCEPTION 'FAIL: RLS notifikasi bocor.'; END IF;
    EXECUTE 'RESET ROLE';

    -- Only seller owning fixture can transition/confirm.
    PERFORM set_config('request.jwt.claim.sub',v_seller_id::text,true);
    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_seller_id,'role','authenticated')::text,true);
    EXECUTE 'SET LOCAL ROLE authenticated';
    SELECT count(*) INTO v_count FROM public.orders WHERE id=v_order_a;
    IF v_count <> 1 THEN RAISE EXCEPTION 'FAIL: penjual tidak dapat melihat order miliknya.'; END IF;
    EXECUTE 'RESET ROLE';

    BEGIN
      PERFORM public.confirm_payment(v_order_a);
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: bayar sebelum ready diterima.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'Pembayaran hanya dapat dikonfirmasi ketika pesanan siap diambil.' THEN RAISE; END IF;
    END;
    PERFORM public.update_order_status(v_order_a,'diproses');
    PERFORM public.update_order_status(v_order_a,'siap_diambil');
    BEGIN
      PERFORM public.update_order_status(v_order_a,'selesai');
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: selesai sebelum lunas diterima.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'Pembayaran harus lunas sebelum pesanan diselesaikan.' THEN RAISE; END IF;
    END;
    PERFORM public.confirm_payment(v_order_a);
    PERFORM public.update_order_status(v_order_a,'selesai');
    IF NOT EXISTS (SELECT 1 FROM public.orders WHERE id=v_order_a AND status='selesai' AND status_pembayaran='lunas'
      AND paid_by=v_seller_id AND processed_at IS NOT NULL AND ready_at IS NOT NULL
      AND paid_at IS NOT NULL AND completed_at IS NOT NULL) THEN
      RAISE EXCEPTION 'FAIL: metadata selesai.';
    END IF;

    PERFORM public.update_order_status(v_order_c,'diproses');
    PERFORM public.update_order_status(v_order_c,'siap_diambil');
    PERFORM public.confirm_payment(v_order_c);
    PERFORM public.cancel_order(v_order_c,'QA paid cancel');
    IF NOT EXISTS (SELECT 1 FROM public.orders WHERE id=v_order_c AND status='dibatalkan' AND status_pembayaran='menunggu_refund') THEN
      RAISE EXCEPTION 'FAIL: paid cancel tidak menghasilkan pending refund.';
    END IF;
    PERFORM public.confirm_refund(v_order_c);
    IF NOT EXISTS (SELECT 1 FROM public.orders WHERE id=v_order_c AND status='dibatalkan'
       AND status_pembayaran='refunded' AND refunded_by=v_seller_id AND refunded_at >= paid_at) THEN
      RAISE EXCEPTION 'FAIL: metadata refund.';
    END IF;
    BEGIN
      PERFORM public.confirm_refund(v_order_c);
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: refund ganda diterima.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'Pesanan tidak memiliki pengembalian dana yang tertunda.' THEN RAISE; END IF;
    END;

    -- Notifications are created once, and only for the intended account.
    SELECT array_agg(type ORDER BY type) INTO v_actual FROM public.notifications
      WHERE reference_id=v_order_a AND recipient_id=v_buyer_id;
    v_expected := ARRAY['order_buyer_completed','order_buyer_paid','order_buyer_processing','order_buyer_ready'];
    IF v_actual IS DISTINCT FROM v_expected THEN
      RAISE EXCEPTION 'FAIL: event notifikasi selesai hilang/duplikat.';
    END IF;
    SELECT array_agg(type ORDER BY type) INTO v_actual FROM public.notifications
      WHERE reference_id=v_order_b AND recipient_id=v_buyer_id;
    IF v_actual IS DISTINCT FROM ARRAY['order_buyer_cancelled'] THEN RAISE EXCEPTION 'FAIL: event cancel.'; END IF;
    SELECT array_agg(type ORDER BY type) INTO v_actual FROM public.notifications
      WHERE reference_id=v_order_c AND recipient_id=v_buyer_id;
    IF v_actual IS DISTINCT FROM ARRAY['order_buyer_paid','order_buyer_processing','order_buyer_ready',
      'order_buyer_refund_pending','order_buyer_refunded'] THEN
      RAISE EXCEPTION 'FAIL: event refund hilang/duplikat.';
    END IF;
    IF (SELECT count(*) FROM public.notifications WHERE reference_id IN (v_order_a,v_order_b,v_order_c)
        AND recipient_id=v_seller_id AND type='order_created') <> 3
      OR EXISTS (SELECT 1 FROM public.notifications WHERE reference_id IN (v_order_a,v_order_b,v_order_c)
        AND recipient_id NOT IN (v_seller_id,v_buyer_id)) THEN
      RAISE EXCEPTION 'FAIL: notifikasi seller/recipient.';
    END IF;

    -- Admin monitor reads exact fixture, not capable of seller/refund actions.
    PERFORM set_config('request.jwt.claim.sub',v_admin_id::text,true);
    PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',v_admin_id,'role','authenticated')::text,true);
    BEGIN
      PERFORM public.create_order_with_note(v_kantin_id,v_items,v_pickup,'tunai',gen_random_uuid(),v_menu.harga,'QA admin denied');
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: admin bisa checkout.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'Lengkapi data diri dan verifikasi email terlebih dahulu.' THEN RAISE; END IF;
    END;
    v_detail := public.admin_order_monitor_detail(v_order_c);
    IF v_detail->'order'->>'id' IS DISTINCT FROM v_order_c::text
      OR v_detail->'order'->>'status_pembayaran' IS DISTINCT FROM 'refunded' THEN
      RAISE EXCEPTION 'FAIL: detail admin tidak cocok.';
    END IF;
    BEGIN
      PERFORM public.confirm_refund(v_order_c);
      RAISE SQLSTATE 'P8801' USING MESSAGE='FAIL: admin bisa mengonfirmasi refund seller.';
    EXCEPTION WHEN raise_exception THEN
      IF SQLERRM <> 'Anda tidak memiliki akses untuk mengelola pembayaran pesanan ini.' THEN RAISE; END IF;
    END;

    -- Inner exception intentionally rolls back successful fixture writes.
    RAISE SQLSTATE 'P8800' USING MESSAGE='phase88_pass_rollback';
  EXCEPTION WHEN SQLSTATE 'P8800' THEN
    IF SQLERRM <> 'phase88_pass_rollback' THEN RAISE; END IF;
    RAISE NOTICE 'PASS: checkout, retry, price, RLS, role checks, payment, cancellation, refund, notifications, admin detail (rolled back).';
  END;
END;
$test$;
ROLLBACK;
