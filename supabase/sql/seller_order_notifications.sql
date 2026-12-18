-- Order-only seller inbox. Existing notifications and their RLS stay unchanged.
BEGIN;
CREATE OR REPLACE FUNCTION public.notify_seller_order_created()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NEW.status = 'menunggu' THEN
    INSERT INTO public.notifications(recipient_id,type,title,message,reference_id)
    SELECT k.owner_id, 'order_created', 'Pesanan Masuk',
           'Ada pesanan baru di kantinmu. Buka Pesanan Masuk untuk menerima atau menolak.',
           NEW.id
    FROM public.kantins k
    WHERE k.id = NEW.kantin_id AND k.owner_id <> NEW.buyer_id;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.notify_seller_order_created() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS trg_notify_seller_order_created ON public.orders;
CREATE TRIGGER trg_notify_seller_order_created AFTER INSERT ON public.orders
FOR EACH ROW EXECUTE FUNCTION public.notify_seller_order_created();

-- Scoped bulk operations: seller inbox never marks/deletes administrative notices.
CREATE OR REPLACE FUNCTION public.mark_all_order_notifications_read()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login diperlukan.' USING ERRCODE = '42501'; END IF;
  UPDATE public.notifications SET read_at = now()
  WHERE recipient_id = auth.uid() AND type = 'order_created' AND read_at IS NULL;
END;
$$;
CREATE OR REPLACE FUNCTION public.delete_read_order_notifications()
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_count integer;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Login diperlukan.' USING ERRCODE = '42501'; END IF;
  DELETE FROM public.notifications WHERE recipient_id = auth.uid()
  AND type = 'order_created' AND read_at IS NOT NULL;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;
REVOKE ALL ON FUNCTION public.mark_all_order_notifications_read(), public.delete_read_order_notifications() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mark_all_order_notifications_read(), public.delete_read_order_notifications() TO authenticated;
COMMIT;

SELECT tgname, tgenabled FROM pg_trigger
WHERE tgrelid = 'public.orders'::regclass AND tgname = 'trg_notify_seller_order_created';
