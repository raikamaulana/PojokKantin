-- Phase 8.8: align checkout RPC with Flutter buyer roles.
-- Does not touch orders or change any grants. Stop if function has changed.
BEGIN;
DO $migration$
DECLARE
  v_oid regprocedure := to_regprocedure('public.require_order_user()');
  v_definition text;
  v_pattern text := 'WHERE[[:space:]]+p[.]id[[:space:]]*=[[:space:]]*v_user_id[[:space:]]+AND[[:space:]]+p[.]profile_completed[[:space:]]*=[[:space:]]*TRUE[[:space:]]+AND[[:space:]]+u[.]email_confirmed_at[[:space:]]+IS[[:space:]]+NOT[[:space:]]+NULL[[:space:]]+AND[[:space:]]+LOWER[(]TRIM[(]u[.]email[)][)][[:space:]]*=[[:space:]]*p[.]email';
  v_new text;
  v_count integer;
BEGIN
  IF v_oid IS NULL OR NOT EXISTS (SELECT 1 FROM pg_proc WHERE oid=v_oid AND prosecdef) THEN
    RAISE EXCEPTION 'require_order_user tidak sesuai kontrak. Tidak diubah.';
  END IF;
  v_definition := pg_get_functiondef(v_oid);
  IF position('p.role IN (''user'', ''penjual'')' IN v_definition) > 0 THEN
    RAISE NOTICE 'Role guard sudah terpasang.';
    RETURN;
  END IF;
  SELECT count(*) INTO v_count FROM regexp_matches(v_definition,v_pattern,'gi');
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Definisi require_order_user berubah. Tidak diubah; kirim pg_get_functiondef terbaru.';
  END IF;
  v_new := regexp_replace(v_definition,v_pattern,
    E'WHERE p.id = v_user_id\n      AND p.role IN (''user'', ''penjual'')\n      AND p.profile_completed = TRUE\n      AND u.email_confirmed_at IS NOT NULL\n      AND LOWER(TRIM(u.email)) = p.email','i');
  EXECUTE v_new;
END;
$migration$;
COMMIT;

SELECT strpos(pg_get_functiondef(to_regprocedure('public.require_order_user()')),
  'p.role IN (''user'', ''penjual'')') > 0 AS checkout_role_guard;
