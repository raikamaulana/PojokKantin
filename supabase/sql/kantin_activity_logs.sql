-- Pojok Kantin 6.9.1. Run once after 6.8/6.9.
BEGIN;
SELECT pg_catalog.pg_advisory_xact_lock(91009::bigint);
CREATE TABLE public.kantin_activity_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kantin_id uuid NOT NULL REFERENCES public.kantins(id) ON DELETE RESTRICT,
  actor_id uuid,
  actor_role text,
  actor_name text,
  event_type text NOT NULL CHECK (btrim(event_type) <> ''),
  old_status text,
  new_status text,
  reason text,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  is_backfill boolean NOT NULL DEFAULT false
);
CREATE INDEX kantin_activity_logs_history_idx ON public.kantin_activity_logs(kantin_id, created_at DESC, id DESC);
ALTER TABLE public.kantin_activity_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.kantin_activity_logs FROM PUBLIC, anon, authenticated;
-- No client table policies: read through admin-only RPC, write through trigger.
CREATE FUNCTION public.get_kantin_activity_logs(p_kantin_id uuid, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
RETURNS SETOF public.kantin_activity_logs
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM public.require_kantin_admin();
  IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100 OR p_offset IS NULL OR p_offset < 0 THEN
    RAISE EXCEPTION 'Parameter halaman tidak valid.';
  END IF;
  RETURN QUERY SELECT l.* FROM public.kantin_activity_logs l
  WHERE l.kantin_id = p_kantin_id ORDER BY l.created_at DESC, l.id DESC LIMIT p_limit OFFSET p_offset;
END; $$;
REVOKE ALL ON FUNCTION public.get_kantin_activity_logs(uuid,integer,integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_kantin_activity_logs(uuid,integer,integer) TO authenticated;

-- Only facts still stored in the current row. Do not reconstruct missing events.
INSERT INTO public.kantin_activity_logs(kantin_id,actor_id,event_type,created_at,is_backfill,metadata)
SELECT id,owner_id,'legacy_submission',submitted_at,true,jsonb_build_object('source','submitted_at')
FROM public.kantins WHERE submitted_at IS NOT NULL;
INSERT INTO public.kantin_activity_logs(kantin_id,actor_id,event_type,new_status,reason,created_at,is_backfill,metadata)
SELECT id,reviewed_by,'legacy_review',CASE WHEN status='rejected' THEN 'rejected' ELSE 'approved' END,
 CASE WHEN status='rejected' THEN alasan_penolakan ELSE NULL END,reviewed_at,true,jsonb_build_object('source','reviewed_at')
FROM public.kantins WHERE reviewed_at IS NOT NULL AND status IN ('approved','rejected','suspended','archived');
INSERT INTO public.kantin_activity_logs(kantin_id,actor_id,event_type,new_status,reason,created_at,is_backfill,metadata)
SELECT id,suspended_by,'legacy_suspend','suspended',alasan_suspend,suspended_at,true,jsonb_build_object('source','suspended_at')
FROM public.kantins WHERE suspended_at IS NOT NULL;
INSERT INTO public.kantin_activity_logs(kantin_id,actor_id,event_type,new_status,reason,created_at,is_backfill,metadata)
SELECT id,archived_by,'legacy_archive','archived',alasan_arsip,archived_at,true,jsonb_build_object('source','archived_at')
FROM public.kantins WHERE archived_at IS NOT NULL;
INSERT INTO public.kantin_activity_logs(kantin_id,event_type,new_status,is_backfill,metadata)
SELECT id,'legacy_baseline',status,true,jsonb_build_object('nama',nama,'slot_id',slot_id,'source','migration_snapshot') FROM public.kantins;

CREATE FUNCTION public.log_kantin_activity() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  v_actor uuid := auth.uid(); v_role text; v_name text;
  v_event text; v_old text; v_reason text; v_metadata jsonb := '{}'::jsonb;
  v_fields text[] := ARRAY[]::text[];
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_event := CASE WHEN NEW.status='pending' THEN 'submitted' ELSE 'created' END;
  ELSE
    v_old := OLD.status;
    IF OLD.status IS DISTINCT FROM NEW.status THEN
      v_event := CASE
        WHEN OLD.status='rejected' AND NEW.status='pending' THEN 'resubmitted'
        WHEN OLD.status='pending' AND NEW.status='approved' THEN 'approved'
        WHEN NEW.status='rejected' THEN 'rejected'
        WHEN NEW.status='suspended' THEN 'suspended'
        WHEN OLD.status='suspended' AND NEW.status='approved' THEN 'reactivated'
        WHEN NEW.status='archived' THEN 'archived'
        ELSE 'status_changed' END;
      v_reason := CASE NEW.status WHEN 'rejected' THEN NEW.alasan_penolakan WHEN 'suspended' THEN NEW.alasan_suspend WHEN 'archived' THEN NEW.alasan_arsip ELSE NULL END;
    ELSE
      IF OLD.nama IS DISTINCT FROM NEW.nama THEN v_fields := array_append(v_fields,'nama'); END IF;
      IF OLD.deskripsi IS DISTINCT FROM NEW.deskripsi THEN v_fields := array_append(v_fields,'deskripsi'); END IF;
      IF OLD.jam_buka IS DISTINCT FROM NEW.jam_buka THEN v_fields := array_append(v_fields,'jam_buka'); END IF;
      IF OLD.jam_tutup IS DISTINCT FROM NEW.jam_tutup THEN v_fields := array_append(v_fields,'jam_tutup'); END IF;
      IF OLD.image_url IS DISTINCT FROM NEW.image_url THEN v_fields := array_append(v_fields,'foto'); END IF;
      IF OLD.slot_id IS DISTINCT FROM NEW.slot_id THEN v_fields := array_append(v_fields,'lokasi'); END IF;
      IF cardinality(v_fields)=0 THEN RETURN NEW; END IF;
      v_event := 'profile_updated';
      v_metadata := jsonb_build_object('changed_fields',to_jsonb(v_fields));
    END IF;
    v_metadata := v_metadata || jsonb_build_object('previous_slot_id',OLD.slot_id);
  END IF;
  SELECT p.role,p.nama INTO v_role,v_name FROM public.profiles p WHERE p.id=v_actor;
  v_metadata := v_metadata || jsonb_build_object('nama',NEW.nama,'slot_id',NEW.slot_id);
  INSERT INTO public.kantin_activity_logs(kantin_id,actor_id,actor_role,actor_name,event_type,old_status,new_status,reason,metadata)
  VALUES(NEW.id,v_actor,v_role,v_name,v_event,v_old,NEW.status,v_reason,v_metadata);
  RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.log_kantin_activity() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_log_kantin_activity AFTER INSERT OR UPDATE ON public.kantins
FOR EACH ROW EXECUTE FUNCTION public.log_kantin_activity();
COMMIT;
