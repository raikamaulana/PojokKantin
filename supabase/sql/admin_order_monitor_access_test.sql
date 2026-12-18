-- Optional role-guard smoke test. Run whole script as postgres in SQL Editor.
-- Simulates auth.uid with local JWT settings. Reads existing data only and
-- returns one PASS message; no real personal data returned and no writes.
BEGIN;
DO $test$
DECLARE
  v_admin uuid;
  v_buyer uuid;
  v_order uuid;
  v_denied boolean := false;
  v_detail_denied boolean := false;
  v_response jsonb;
BEGIN
  SELECT id INTO v_admin FROM public.profiles WHERE role = 'admin' LIMIT 1;
  SELECT id INTO v_buyer FROM public.profiles WHERE role IN ('user', 'penjual') LIMIT 1;
  IF v_admin IS NULL OR v_buyer IS NULL THEN
    RAISE EXCEPTION 'Test membutuhkan satu profil admin dan satu profil nonadmin.';
  END IF;
  SELECT id INTO v_order FROM public.orders LIMIT 1;

  PERFORM pg_catalog.set_config('request.jwt.claim.sub', v_buyer::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', v_buyer, 'role', 'authenticated')::text, true);
  IF auth.uid() IS DISTINCT FROM v_buyer THEN
    RAISE EXCEPTION 'Simulasi identitas tidak tersedia. Uji melalui aplikasi.';
  END IF;
  BEGIN
    PERFORM public.admin_order_monitor('all','all','all','',NULL,NULL);
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  BEGIN
    PERFORM public.admin_order_monitor_detail(v_order);
  EXCEPTION WHEN insufficient_privilege THEN
    v_detail_denied := true;
  END;
  IF NOT v_denied OR NOT v_detail_denied THEN
    RAISE EXCEPTION 'FAIL: nonadmin tidak ditolak.';
  END IF;

  PERFORM pg_catalog.set_config('request.jwt.claim.sub', v_admin::text, true);
  PERFORM pg_catalog.set_config('request.jwt.claims',
    pg_catalog.jsonb_build_object('sub', v_admin, 'role', 'authenticated')::text, true);
  IF auth.uid() IS DISTINCT FROM v_admin THEN
    RAISE EXCEPTION 'Simulasi identitas admin gagal.';
  END IF;
  v_response := public.admin_order_monitor('all','all','all','',NULL,NULL);
  IF NOT (v_response ? 'summary' AND v_response ? 'orders' AND v_response ? 'has_more') THEN
    RAISE EXCEPTION 'FAIL: respons monitoring tidak lengkap.';
  END IF;
  IF v_order IS NOT NULL THEN
    v_response := public.admin_order_monitor_detail(v_order);
    IF (v_response->'order'->>'id') IS DISTINCT FROM v_order::text THEN
      RAISE EXCEPTION 'FAIL: ID detail tidak sesuai.';
    END IF;
  END IF;
  RAISE NOTICE 'PASS: admin accepted, nonadmin denied for both RPCs.';
END;
$test$;
ROLLBACK;
SELECT 'PASS: admin accepted, nonadmin denied, read-only test rolled back' AS result;
