-- Pojok Kantin | Fase 6.4.1
BEGIN;
CREATE TABLE IF NOT EXISTS public.notifications (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 recipient_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
 type text NOT NULL CHECK (btrim(type) <> ''),
 title text NOT NULL CHECK (btrim(title) <> ''),
 message text NOT NULL,
 reference_id uuid NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 read_at timestamptz
);
CREATE INDEX IF NOT EXISTS notifications_recipient_created_idx ON public.notifications(recipient_id, created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS notifications_unread_idx ON public.notifications(recipient_id) WHERE read_at IS NULL;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.notifications FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.notifications TO authenticated;
DROP POLICY IF EXISTS notifications_select_own ON public.notifications;
CREATE POLICY notifications_select_own ON public.notifications FOR SELECT TO authenticated USING (recipient_id = (SELECT auth.uid()));

-- Read receipts use server timestamps; clients cannot alter notification content.
CREATE OR REPLACE FUNCTION public.mark_notification_read(p_notification_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login diperlukan.' USING ERRCODE = '42501'; END IF;
 UPDATE public.notifications SET read_at = now()
 WHERE id = p_notification_id AND recipient_id = auth.uid() AND read_at IS NULL;
END; $$;
CREATE OR REPLACE FUNCTION public.mark_all_notifications_read()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login diperlukan.' USING ERRCODE = '42501'; END IF;
 UPDATE public.notifications SET read_at = now() WHERE recipient_id = auth.uid() AND read_at IS NULL;
END; $$;
REVOKE ALL ON FUNCTION public.mark_notification_read(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.mark_all_notifications_read() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mark_notification_read(uuid), public.mark_all_notifications_read() TO authenticated;

CREATE OR REPLACE FUNCTION public.notify_kantin_event()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_type text; v_title text; v_message text; v_old_status text;
BEGIN
 IF TG_OP = 'UPDATE' THEN
   v_old_status := OLD.status;
   IF OLD.status IS NOT DISTINCT FROM NEW.status THEN RETURN NEW; END IF;
 END IF;
 IF NEW.status = 'pending' THEN
   IF TG_OP = 'INSERT' THEN
     v_type := 'kantin_application_new'; v_title := 'Pengajuan Kantin Baru';
     v_message := 'Ada pengajuan kantin baru yang menunggu persetujuan.';
   ELSIF v_old_status = 'rejected' THEN
     v_type := 'kantin_application_resubmitted'; v_title := 'Pengajuan Ulang Kantin';
     v_message := 'Ada pengajuan ulang kantin yang menunggu persetujuan.';
   ELSE RETURN NEW;
   END IF;
   INSERT INTO public.notifications(recipient_id,type,title,message,reference_id)
   SELECT p.id,v_type,v_title,v_message,NEW.id FROM public.profiles p WHERE p.role = 'admin';
   RETURN NEW;
 END IF;
 IF TG_OP = 'INSERT' THEN RETURN NEW; END IF;
 IF v_old_status = 'pending' AND NEW.status = 'approved' THEN
   v_type := 'kantin_application_approved'; v_title := 'Pengajuan Disetujui';
   v_message := 'Pengajuan kantinmu disetujui. Kamu dapat mengakses panel penjual.';
 ELSIF v_old_status = 'pending' AND NEW.status = 'rejected' THEN
   v_type := 'kantin_application_rejected'; v_title := 'Pengajuan Ditolak';
   v_message := 'Pengajuan kantinmu ditolak. Lihat status pengajuan untuk mengetahui alasannya.';
 ELSIF v_old_status = 'approved' AND NEW.status = 'suspended' THEN
   v_type := 'kantin_suspended'; v_title := 'Kantin Dinonaktifkan Sementara';
   v_message := 'Kantinmu dinonaktifkan sementara oleh admin. Lihat informasi status kantin.';
 ELSIF v_old_status = 'suspended' AND NEW.status = 'approved' THEN
   v_type := 'kantin_reactivated'; v_title := 'Kantin Aktif Kembali';
   v_message := 'Kantinmu telah diaktifkan kembali oleh admin.';
 ELSIF v_old_status IN ('approved','suspended') AND NEW.status = 'archived' THEN
   v_type := 'kantin_archived'; v_title := 'Operasional Kantin Dihentikan';
   v_message := 'Operasional kantinmu dihentikan permanen. Lihat informasi status kantin.';
 ELSE RETURN NEW;
 END IF;
 INSERT INTO public.notifications(recipient_id,type,title,message,reference_id)
 VALUES (NEW.owner_id,v_type,v_title,v_message,NEW.id);
 RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.notify_kantin_event() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_notify_kantin_event ON public.kantins;
CREATE TRIGGER trg_notify_kantin_event AFTER INSERT OR UPDATE OF status ON public.kantins FOR EACH ROW EXECUTE FUNCTION public.notify_kantin_event();

-- Seed existing pending applications once, including those created in Fase 6.4.
-- No fabricated notifications for historical approvals or rejections.
INSERT INTO public.notifications(recipient_id,type,title,message,reference_id,created_at)
SELECT p.id,'kantin_application_new','Pengajuan Kantin Baru',
 'Ada pengajuan kantin yang masih menunggu persetujuan.',k.id,COALESCE(k.submitted_at,k.created_at,now())
FROM public.kantins k CROSS JOIN public.profiles p
WHERE k.status = 'pending' AND p.role = 'admin'
AND NOT EXISTS (SELECT 1 FROM public.notifications n WHERE n.recipient_id = p.id AND n.reference_id = k.id AND n.type IN ('kantin_application_new','kantin_application_resubmitted'));

-- Enable database change delivery (Supabase default publication).
DO $$ BEGIN
 IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
   RAISE EXCEPTION 'Publication supabase_realtime tidak ditemukan.';
 END IF;
 IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'notifications') THEN
   ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
 END IF;
END; $$;
COMMIT;
