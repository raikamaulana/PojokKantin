-- Phase 8.3.1. Run in SQL Editor BEFORE installing revised client.
-- Guarded change of the audited function definition; no table/data/ACL changes.
BEGIN;

DO $migration$
DECLARE
  v_def text;
  v_oid oid := to_regprocedure(
    'public.create_order_internal(uuid,jsonb,timestamp with time zone,text,uuid)'
  );
  v_old_guard constant text := $old$  IF p_jam_ambil <= v_now THEN
    RAISE EXCEPTION
      'Waktu pengambilan harus setelah waktu sekarang.';
  END IF;$old$;
  v_new_guard constant text := $new$  IF p_jam_ambil <= v_now THEN
    RAISE EXCEPTION
      'Waktu pengambilan harus setelah waktu sekarang.';
  END IF;

  -- Minimal waktu persiapan kantin; berlaku juga untuk client lama.
  IF p_jam_ambil < v_now + INTERVAL '15 minutes' THEN
    RAISE EXCEPTION
      'Waktu pengambilan minimal 15 menit dari sekarang.';
  END IF;$new$;
  v_old_limit constant text := $old$v_now + INTERVAL '10 minutes';$old$;
  v_new_limit constant text := $new$v_now + INTERVAL '30 minutes';$new$;
  v_old_message constant text :=
    'Kantin buka di luar jam operasional. Pengambilan maksimal 10 menit dari sekarang.';
  v_new_message constant text :=
    'Kantin buka di luar jam operasional. Pengambilan maksimal 30 menit dari sekarang.';
BEGIN
  IF v_oid IS NULL THEN
    RAISE EXCEPTION 'Fungsi checkout internal tidak ditemukan. Batalkan migrasi.';
  END IF;
  v_def := pg_get_functiondef(v_oid);

  IF strpos(v_def, v_new_guard) > 0
      AND strpos(v_def, v_new_limit) > 0
      AND strpos(v_def, v_new_message) > 0
      AND strpos(v_def, v_old_limit) = 0
      AND strpos(v_def, v_old_message) = 0 THEN
    RAISE NOTICE 'Aturan 15–30 menit sudah terpasang.';
    RETURN;
  END IF;

  -- If function was modified since audit, do not guess or overwrite.
  IF strpos(v_def, 'Waktu pengambilan minimal 15 menit dari sekarang.') > 0
      OR (length(v_def) - length(replace(v_def, v_old_guard, ''))) <> length(v_old_guard)
      OR (length(v_def) - length(replace(v_def, v_old_limit, ''))) <> length(v_old_limit)
      OR (length(v_def) - length(replace(v_def, v_old_message, ''))) <> length(v_old_message)
  THEN
    RAISE EXCEPTION 'Definisi checkout internal berbeda dari audit; tidak ada perubahan. Kirim pg_get_functiondef terbaru.';
  END IF;

  v_def := replace(v_def, v_old_guard, v_new_guard);
  v_def := replace(v_def, v_old_limit, v_new_limit);
  v_def := replace(v_def, v_old_message, v_new_message);
  EXECUTE v_def;
END;
$migration$;

COMMIT;

-- Verify metadata only. Do not query real order/customer data.
SELECT
  strpos(pg_get_functiondef(p.oid), 'v_now + INTERVAL ''15 minutes''') > 0 AS minimum_15,
  strpos(pg_get_functiondef(p.oid), 'v_now + INTERVAL ''30 minutes''') > 0 AS outside_maximum_30,
  p.prosecdef AS security_definer,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS internal_authenticated_execute
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.proname = 'create_order_internal';
