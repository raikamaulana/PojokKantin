-- Fase 8.7 — revisi migrasi pickup, berdasarkan audit fungsi terbaru.
-- Guard hanya mencocokkan blok validasi pickup yang diaudit.
-- Tidak menulis tabel, tidak mengganti fungsi checkout dari salinan lama.
BEGIN;
DO $migration$
DECLARE
  v_oid oid := pg_catalog.to_regprocedure(
    'public.create_order_internal(uuid,jsonb,timestamp with time zone,text,uuid)'
  );
  v_def text;
  v_patched text;
  v_old_count integer;
  v_new_count integer;
  v_old_pattern constant text := $pattern$--[[:space:]]+Minimal[[:space:]]+waktu[[:space:]]+persiapan[[:space:]]+kantin;[[:space:]]+berlaku[[:space:]]+juga[[:space:]]+untuk[[:space:]]+client[[:space:]]+lama\.[[:space:]]+IF[[:space:]]+p_jam_ambil[[:space:]]+<[[:space:]]+v_now[[:space:]]+\+[[:space:]]+INTERVAL[[:space:]]+'15[[:space:]]+minutes'[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Waktu[[:space:]]+pengambilan[[:space:]]+minimal[[:space:]]+15[[:space:]]+menit[[:space:]]+dari[[:space:]]+sekarang\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+--[[:space:]]+Pengambilan[[:space:]]+hanya[[:space:]]+pada[[:space:]]+hari[[:space:]]+yang[[:space:]]+sama\.[[:space:]]+IF[[:space:]]+v_pickup_local::DATE[[:space:]]+<>[[:space:]]+v_now_local::DATE[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Pengambilan[[:space:]]+pesanan[[:space:]]+harus[[:space:]]+pada[[:space:]]+hari[[:space:]]+yang[[:space:]]+sama\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+--[[:space:]]+Kantin[[:space:]]+buka[[:space:]]+dalam[[:space:]]+jam[[:space:]]+operasional\.[[:space:]]+IF[[:space:]]+v_now_local::TIME[[:space:]]+>=[[:space:]]+v_kantin\.jam_buka[[:space:]]+AND[[:space:]]+v_now_local::TIME[[:space:]]+<[[:space:]]+v_kantin\.jam_tutup[[:space:]]+THEN[[:space:]]+v_max_pickup[[:space:]]+:=[[:space:]]+\([[:space:]]+v_now_local::DATE[[:space:]]+\+[[:space:]]+v_kantin\.jam_tutup[[:space:]]+\)[[:space:]]+AT[[:space:]]+TIME[[:space:]]+ZONE[[:space:]]+'Asia/Jakarta';[[:space:]]+IF[[:space:]]+p_jam_ambil[[:space:]]+>[[:space:]]+v_max_pickup[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Waktu[[:space:]]+pengambilan[[:space:]]+tidak[[:space:]]+boleh[[:space:]]+melewati[[:space:]]+jam[[:space:]]+tutup[[:space:]]+kantin\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+--[[:space:]]+Kantin[[:space:]]+buka[[:space:]]+di[[:space:]]+luar[[:space:]]+jam[[:space:]]+operasional\.[[:space:]]+ELSE[[:space:]]+v_max_pickup[[:space:]]+:=[[:space:]]+v_now[[:space:]]+\+[[:space:]]+INTERVAL[[:space:]]+'30[[:space:]]+minutes';[[:space:]]+IF[[:space:]]+p_jam_ambil[[:space:]]+>[[:space:]]+v_max_pickup[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Kantin[[:space:]]+buka[[:space:]]+di[[:space:]]+luar[[:space:]]+jam[[:space:]]+operasional\.[[:space:]]+Pengambilan[[:space:]]+maksimal[[:space:]]+30[[:space:]]+menit[[:space:]]+dari[[:space:]]+sekarang\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+END[[:space:]]+IF;$pattern$;
  v_new_pattern constant text := $pattern$--[[:space:]]+Minimal[[:space:]]+persiapan[[:space:]]+berdasarkan[[:space:]]+jam[[:space:]]+operasional[[:space:]]+\(WIB\)\.[[:space:]]+IF[[:space:]]+v_now_local::TIME[[:space:]]+>=[[:space:]]+v_kantin\.jam_buka[[:space:]]+AND[[:space:]]+v_now_local::TIME[[:space:]]+<[[:space:]]+v_kantin\.jam_tutup[[:space:]]+THEN[[:space:]]+IF[[:space:]]+p_jam_ambil[[:space:]]+<[[:space:]]+v_now[[:space:]]+\+[[:space:]]+INTERVAL[[:space:]]+'15[[:space:]]+minutes'[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Waktu[[:space:]]+pengambilan[[:space:]]+minimal[[:space:]]+15[[:space:]]+menit[[:space:]]+dari[[:space:]]+sekarang\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+ELSE[[:space:]]+IF[[:space:]]+p_jam_ambil[[:space:]]+<[[:space:]]+v_now[[:space:]]+\+[[:space:]]+INTERVAL[[:space:]]+'10[[:space:]]+minutes'[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Kantin[[:space:]]+buka[[:space:]]+di[[:space:]]+luar[[:space:]]+jam[[:space:]]+operasional\.[[:space:]]+Pengambilan[[:space:]]+minimal[[:space:]]+10[[:space:]]+menit[[:space:]]+dari[[:space:]]+sekarang\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+END[[:space:]]+IF;[[:space:]]+--[[:space:]]+Pengambilan[[:space:]]+hanya[[:space:]]+pada[[:space:]]+hari[[:space:]]+yang[[:space:]]+sama\.[[:space:]]+IF[[:space:]]+v_pickup_local::DATE[[:space:]]+<>[[:space:]]+v_now_local::DATE[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Pengambilan[[:space:]]+pesanan[[:space:]]+harus[[:space:]]+pada[[:space:]]+hari[[:space:]]+yang[[:space:]]+sama\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+--[[:space:]]+Kantin[[:space:]]+buka[[:space:]]+dalam[[:space:]]+jam[[:space:]]+operasional\.[[:space:]]+IF[[:space:]]+v_now_local::TIME[[:space:]]+>=[[:space:]]+v_kantin\.jam_buka[[:space:]]+AND[[:space:]]+v_now_local::TIME[[:space:]]+<[[:space:]]+v_kantin\.jam_tutup[[:space:]]+THEN[[:space:]]+v_max_pickup[[:space:]]+:=[[:space:]]+\([[:space:]]+v_now_local::DATE[[:space:]]+\+[[:space:]]+v_kantin\.jam_tutup[[:space:]]+\)[[:space:]]+AT[[:space:]]+TIME[[:space:]]+ZONE[[:space:]]+'Asia/Jakarta';[[:space:]]+IF[[:space:]]+p_jam_ambil[[:space:]]+>[[:space:]]+v_max_pickup[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Waktu[[:space:]]+pengambilan[[:space:]]+tidak[[:space:]]+boleh[[:space:]]+melewati[[:space:]]+jam[[:space:]]+tutup[[:space:]]+kantin\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+--[[:space:]]+Kantin[[:space:]]+buka[[:space:]]+di[[:space:]]+luar[[:space:]]+jam[[:space:]]+operasional\.[[:space:]]+ELSE[[:space:]]+v_max_pickup[[:space:]]+:=[[:space:]]+v_now[[:space:]]+\+[[:space:]]+INTERVAL[[:space:]]+'15[[:space:]]+minutes';[[:space:]]+IF[[:space:]]+p_jam_ambil[[:space:]]+>[[:space:]]+v_max_pickup[[:space:]]+THEN[[:space:]]+RAISE[[:space:]]+EXCEPTION[[:space:]]+'Kantin[[:space:]]+buka[[:space:]]+di[[:space:]]+luar[[:space:]]+jam[[:space:]]+operasional\.[[:space:]]+Pengambilan[[:space:]]+maksimal[[:space:]]+15[[:space:]]+menit[[:space:]]+dari[[:space:]]+sekarang\.';[[:space:]]+END[[:space:]]+IF;[[:space:]]+END[[:space:]]+IF;$pattern$;
  v_new_block constant text := $block$-- Minimal persiapan berdasarkan jam operasional (WIB).
  IF v_now_local::TIME >= v_kantin.jam_buka
    AND v_now_local::TIME < v_kantin.jam_tutup
  THEN
    IF p_jam_ambil < v_now + INTERVAL '15 minutes' THEN
      RAISE EXCEPTION
        'Waktu pengambilan minimal 15 menit dari sekarang.';
    END IF;
  ELSE
    IF p_jam_ambil < v_now + INTERVAL '10 minutes' THEN
      RAISE EXCEPTION
        'Kantin buka di luar jam operasional. Pengambilan minimal 10 menit dari sekarang.';
    END IF;
  END IF;

  -- Pengambilan hanya pada hari yang sama.

  IF v_pickup_local::DATE
     <> v_now_local::DATE
  THEN

    RAISE EXCEPTION
      'Pengambilan pesanan harus pada hari yang sama.';

  END IF;

  -- Kantin buka dalam jam operasional.

  IF v_now_local::TIME >= v_kantin.jam_buka
    AND v_now_local::TIME < v_kantin.jam_tutup
  THEN

    v_max_pickup :=
      (
        v_now_local::DATE
        + v_kantin.jam_tutup
      ) AT TIME ZONE 'Asia/Jakarta';

    IF p_jam_ambil > v_max_pickup THEN

      RAISE EXCEPTION
        'Waktu pengambilan tidak boleh melewati jam tutup kantin.';

    END IF;

  -- Kantin buka di luar jam operasional.

  ELSE

    v_max_pickup :=
      v_now + INTERVAL '15 minutes';

    IF p_jam_ambil > v_max_pickup THEN

      RAISE EXCEPTION
        'Kantin buka di luar jam operasional. Pengambilan maksimal 15 menit dari sekarang.';

    END IF;

  END IF;$block$;
BEGIN
  IF v_oid IS NULL THEN
    RAISE EXCEPTION 'Fungsi checkout internal tidak ditemukan.';
  END IF;

  v_def := pg_catalog.pg_get_functiondef(v_oid);
  SELECT count(*) INTO v_old_count
  FROM pg_catalog.regexp_matches(v_def, v_old_pattern, 'g');
  SELECT count(*) INTO v_new_count
  FROM pg_catalog.regexp_matches(v_def, v_new_pattern, 'g');

  IF v_old_count = 0 AND v_new_count = 1 THEN
    RAISE NOTICE 'Aturan pickup 10–15 menit sudah terpasang.';
    RETURN;
  END IF;

  IF v_old_count <> 1 OR v_new_count <> 0 THEN
    RAISE EXCEPTION 'Blok pickup berbeda dari audit (lama: %, baru: %). Tidak ada perubahan.', v_old_count, v_new_count;
  END IF;

  v_patched := pg_catalog.regexp_replace(v_def, v_old_pattern, v_new_block);

  -- Pastikan hasil penggantian tunggal sesuai blok yang ditentukan.
  SELECT count(*) INTO v_new_count
  FROM pg_catalog.regexp_matches(v_patched, v_new_pattern, 'g');
  IF v_new_count <> 1 OR v_patched = v_def
     OR v_patched ~ v_old_pattern THEN
    RAISE EXCEPTION 'Validasi hasil migrasi gagal. Tidak ada perubahan.';
  END IF;

  EXECUTE v_patched;
  IF pg_catalog.pg_get_functiondef(v_oid) !~ v_new_pattern THEN
    RAISE EXCEPTION 'Verifikasi fungsi setelah migrasi gagal. Rollback.';
  END IF;
  RAISE NOTICE 'Pickup dalam jam operasional 15 menit; luar jam 10–15 menit.';
END;
$migration$;
COMMIT;

-- Verifikasi metadata setelah commit.
SELECT
  strpos(pg_get_functiondef(p.oid), 'Pengambilan minimal 10 menit dari sekarang.') > 0 AS outside_minimum_10,
  strpos(pg_get_functiondef(p.oid), 'Pengambilan maksimal 15 menit dari sekarang.') > 0 AS outside_maximum_15,
  strpos(pg_get_functiondef(p.oid), 'Waktu pengambilan minimal 15 menit dari sekarang.') > 0 AS inside_minimum_15,
  strpos(pg_get_functiondef(p.oid), 'v_now + INTERVAL ''30 minutes''') = 0 AS old_limit_removed,
  strpos(pg_get_functiondef(p.oid), 'Pengambilan pesanan harus pada hari yang sama.') > 0 AS same_day_preserved,
  p.prosecdef AS security_definer,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS internal_authenticated_execute
FROM pg_proc p
WHERE p.oid = to_regprocedure(
  'public.create_order_internal(uuid,jsonb,timestamp with time zone,text,uuid)'
);
