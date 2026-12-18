-- Pojok Kantin | Fase 6.4.3
-- Run after notification_foundation.sql. No data deleted during migration.
BEGIN;
CREATE OR REPLACE FUNCTION public.delete_notification(p_notification_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_uid uuid := auth.uid(); v_count integer;
BEGIN
 IF v_uid IS NULL THEN
   RAISE EXCEPTION 'Login diperlukan.' USING ERRCODE = '42501';
 END IF;
 DELETE FROM public.notifications
 WHERE id = p_notification_id AND recipient_id = v_uid AND read_at IS NOT NULL;
 GET DIAGNOSTICS v_count = ROW_COUNT;
 RETURN v_count;
END; $$;

CREATE OR REPLACE FUNCTION public.delete_read_notifications()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_uid uuid := auth.uid(); v_count integer;
BEGIN
 IF v_uid IS NULL THEN
   RAISE EXCEPTION 'Login diperlukan.' USING ERRCODE = '42501';
 END IF;
 DELETE FROM public.notifications
 WHERE recipient_id = v_uid AND read_at IS NOT NULL;
 GET DIAGNOSTICS v_count = ROW_COUNT;
 RETURN v_count;
END; $$;

REVOKE ALL ON FUNCTION public.delete_notification(uuid), public.delete_read_notifications() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.delete_notification(uuid), public.delete_read_notifications() TO authenticated;
REVOKE DELETE ON public.notifications FROM PUBLIC, anon, authenticated;
COMMIT;
