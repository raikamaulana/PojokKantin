BEGIN;
SELECT pg_catalog.pg_advisory_xact_lock(91009::bigint);
CREATE TABLE public.kantin_status_requests (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), kantin_id uuid NOT NULL REFERENCES public.kantins(id) ON DELETE RESTRICT,
 requested_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
 request_type text NOT NULL CHECK(request_type IN ('suspend','reactivate','archive')),
 reason text NOT NULL CHECK(length(btrim(reason)) BETWEEN 1 AND 1000),
 status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','approved','rejected','cancelled')),
 created_at timestamptz NOT NULL DEFAULT now(), reviewed_by uuid, reviewed_at timestamptz, review_note text,
 cs_verified_by uuid, cs_verified_at timestamptz,
 CHECK ((cs_verified_by IS NULL) = (cs_verified_at IS NULL)),
 CHECK (status <> 'approved' OR cs_verified_at IS NOT NULL)
);
CREATE UNIQUE INDEX kantin_request_one_pending ON public.kantin_status_requests(kantin_id) WHERE status='pending';
CREATE INDEX kantin_request_owner_idx ON public.kantin_status_requests(requested_by,created_at DESC);
ALTER TABLE public.kantin_status_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.kantin_status_requests FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.kantin_status_requests TO authenticated;
CREATE POLICY kantin_requests_read ON public.kantin_status_requests FOR SELECT TO authenticated USING (requested_by=(SELECT auth.uid()) OR EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=(SELECT auth.uid()) AND p.role='admin'));
CREATE FUNCTION public.submit_kantin_status_request(p_kantin_id uuid,p_request_type text,p_reason text) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE k public.kantins%ROWTYPE; v_id uuid;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(91009::bigint);
 IF NOT EXISTS (SELECT 1 FROM public.profiles p JOIN auth.users u ON u.id=p.id WHERE p.id=auth.uid() AND p.role='penjual' AND p.profile_completed AND u.email_confirmed_at IS NOT NULL AND p.email=u.email) THEN RAISE EXCEPTION 'Akses penjual diperlukan.'; END IF;
 SELECT * INTO STRICT k FROM public.kantins WHERE id=p_kantin_id AND owner_id=auth.uid() FOR UPDATE;
 IF p_request_type IS NULL OR NOT ((p_request_type='suspend' AND k.status='approved') OR (p_request_type='reactivate' AND k.status='suspended') OR (p_request_type='archive' AND k.status IN ('approved','suspended'))) THEN RAISE EXCEPTION 'Jenis permintaan tidak sesuai status kantin.'; END IF;
 INSERT INTO public.kantin_status_requests(kantin_id,requested_by,request_type,reason) VALUES(k.id,auth.uid(),p_request_type,btrim(p_reason)) RETURNING id INTO v_id;
 RETURN v_id;
END; $$;
CREATE FUNCTION public.cancel_kantin_status_request(p_request_id uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(91009::bigint);
 UPDATE public.kantin_status_requests SET status='cancelled',reviewed_at=now(),review_note='Dibatalkan pemohon.' WHERE id=p_request_id AND requested_by=auth.uid() AND status='pending';
 IF NOT FOUND THEN RAISE EXCEPTION 'Permintaan tidak dapat dibatalkan.'; END IF;
END; $$;
CREATE FUNCTION public.verify_kantin_request_cs(p_request_id uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(91009::bigint); PERFORM public.require_kantin_admin();
 UPDATE public.kantin_status_requests SET cs_verified_at=now(),cs_verified_by=auth.uid() WHERE id=p_request_id AND status='pending' AND cs_verified_at IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Permintaan tidak tersedia atau sudah diverifikasi.'; END IF;
END; $$;
CREATE FUNCTION public.review_kantin_status_request(p_request_id uuid,p_approved boolean,p_note text DEFAULT NULL) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE r public.kantin_status_requests%ROWTYPE;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(91009::bigint); PERFORM public.require_kantin_admin();
 SELECT * INTO STRICT r FROM public.kantin_status_requests WHERE id=p_request_id AND status='pending' FOR UPDATE;
 IF p_approved IS NULL THEN RAISE EXCEPTION 'Keputusan wajib diisi.'; END IF;
 IF NOT p_approved AND coalesce(btrim(p_note),'')='' THEN RAISE EXCEPTION 'Alasan penolakan wajib diisi.'; END IF;
 IF p_approved AND r.cs_verified_at IS NULL THEN RAISE EXCEPTION 'Verifikasi CS diperlukan.'; END IF;
 -- Set decision first in the same transaction so direct-change trigger does not cancel this request. Any RPC failure rolls it back.
 UPDATE public.kantin_status_requests SET status=CASE WHEN p_approved THEN 'approved' ELSE 'rejected' END,reviewed_at=now(),reviewed_by=auth.uid(),review_note=nullif(btrim(p_note),'') WHERE id=r.id;
 IF p_approved THEN
  CASE r.request_type WHEN 'suspend' THEN PERFORM public.suspend_kantin(r.kantin_id,r.reason);
  WHEN 'reactivate' THEN PERFORM public.reactivate_kantin(r.kantin_id);
  WHEN 'archive' THEN PERFORM public.archive_kantin(r.kantin_id,r.reason); END CASE;
 END IF;
END; $$;
CREATE FUNCTION public.close_stale_kantin_requests() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF OLD.status IS DISTINCT FROM NEW.status THEN
 UPDATE public.kantin_status_requests SET status='cancelled',reviewed_at=now(),reviewed_by=auth.uid(),review_note='Ditutup karena status kantin berubah melalui tindakan admin.' WHERE kantin_id=NEW.id AND status='pending';
 END IF; RETURN NEW;
END; $$;
CREATE TRIGGER trg_close_stale_kantin_requests AFTER UPDATE OF status ON public.kantins FOR EACH ROW EXECUTE FUNCTION public.close_stale_kantin_requests();
CREATE FUNCTION public.log_kantin_request_event() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v_event text; v_role text; v_name text; v_title text;
BEGIN
 IF TG_OP='INSERT' THEN v_event:='request_submitted'; v_title:='Permintaan Status Baru';
 ELSIF OLD.status IS DISTINCT FROM NEW.status THEN v_event:='request_'||NEW.status; v_title:='Permintaan Status '||CASE NEW.status WHEN 'approved' THEN 'Disetujui' WHEN 'rejected' THEN 'Ditolak' ELSE 'Ditutup' END;
 ELSIF OLD.cs_verified_at IS NULL AND NEW.cs_verified_at IS NOT NULL THEN v_event:='request_cs_verified'; v_title:='Komunikasi CS Terverifikasi';
 ELSE RETURN NEW; END IF;
 SELECT nama,role INTO v_name,v_role FROM public.profiles WHERE id=auth.uid();
 INSERT INTO public.kantin_activity_logs(kantin_id,actor_id,actor_role,actor_name,event_type,reason,metadata) VALUES(NEW.kantin_id,auth.uid(),v_role,v_name,v_event,CASE WHEN TG_OP='INSERT' THEN NEW.reason ELSE NEW.review_note END,jsonb_build_object('request_id',NEW.id,'request_type',NEW.request_type,'request_status',NEW.status));
 IF TG_OP='INSERT' THEN
 INSERT INTO public.notifications(recipient_id,type,title,message,reference_id) SELECT id,'kantin_request_admin',v_title,'Ada permintaan perubahan status kantin.',NEW.id FROM public.profiles WHERE role='admin';
 ELSE
 INSERT INTO public.notifications(recipient_id,type,title,message,reference_id) VALUES(NEW.requested_by,'kantin_request_owner',v_title,'Buka detail permintaan untuk melihat perkembangan terbaru.',NEW.id);
 END IF; RETURN NEW;
END; $$;
CREATE TRIGGER trg_log_kantin_request_event AFTER INSERT OR UPDATE ON public.kantin_status_requests FOR EACH ROW EXECUTE FUNCTION public.log_kantin_request_event();
REVOKE ALL ON FUNCTION public.submit_kantin_status_request(uuid,text,text),public.cancel_kantin_status_request(uuid),public.verify_kantin_request_cs(uuid),public.review_kantin_status_request(uuid,boolean,text),public.close_stale_kantin_requests(),public.log_kantin_request_event() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.submit_kantin_status_request(uuid,text,text),public.cancel_kantin_status_request(uuid),public.verify_kantin_request_cs(uuid),public.review_kantin_status_request(uuid,boolean,text) TO authenticated;
COMMIT;
