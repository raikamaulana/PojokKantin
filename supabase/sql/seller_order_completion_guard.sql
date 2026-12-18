-- Fase 8.4B: enforce payment before completing at the actual RPC, in addition
-- to the UI. Guarded patch against the definition audited by the user.
-- Does not change permissions, table data, or other allowed transitions.
BEGIN;
DO $patch$
DECLARE
  v_oid oid := to_regprocedure('public.update_order_status(uuid,text)');
  v_definition text;
  v_marker constant text := '  -- Simpan waktu setiap perubahan status.';
  v_guard constant text := $guard$  -- Fase 8.4B: pembayaran wajib lunas sebelum penyerahan selesai.
  IF v_status = 'selesai' AND v_order.status_pembayaran IS DISTINCT FROM 'lunas' THEN
    RAISE EXCEPTION 'Pembayaran harus lunas sebelum pesanan diselesaikan.';
  END IF;

$guard$;
BEGIN
  IF v_oid IS NULL THEN
    RAISE EXCEPTION 'RPC update_order_status tidak ditemukan; hentikan migrasi.';
  END IF;
  v_definition := replace(pg_get_functiondef(v_oid), E'\r\n', E'\n');
  IF position(v_guard IN v_definition) > 0 THEN
    RETURN;
  END IF;
  IF position(v_marker IN v_definition) = 0
     OR (length(v_definition) - length(replace(v_definition, v_marker, ''))) <> length(v_marker)
     OR position('v_order.status = ''siap_diambil''' IN v_definition) = 0
     OR position('AND v_status = ''selesai''' IN v_definition) = 0
     OR position('pg_catalog.pg_advisory_xact_lock' IN v_definition) = 0
     OR NOT EXISTS (
       SELECT 1 FROM pg_proc WHERE oid = v_oid AND prosecdef
     )
  THEN
    RAISE EXCEPTION 'Definisi RPC berbeda dari hasil audit; kirim definisinya sebelum melanjutkan.';
  END IF;
  EXECUTE replace(v_definition, v_marker, v_guard || v_marker);
END;
$patch$;
COMMIT;

SELECT p.proname, p.prosecdef AS security_definer,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute,
       position('Pembayaran harus lunas sebelum pesanan diselesaikan.' IN pg_get_functiondef(p.oid)) > 0 AS completion_guard
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.oid = to_regprocedure('public.update_order_status(uuid,text)');
