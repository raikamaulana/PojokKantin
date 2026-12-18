-- Fase 8.6. Run once after phase 8.4C; safe to re-run.
-- The notification is committed atomically with the order status update.
BEGIN;

CREATE OR REPLACE FUNCTION public.notify_buyer_order_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_type text;
  v_title text;
  v_message text;
  v_kantin text := COALESCE(NULLIF(pg_catalog.btrim(NEW.nama_kantin), ''), 'kantin');
  v_code text := pg_catalog.upper(pg_catalog.left(NEW.id::text, 8));
BEGIN
  -- Only real transition events; no historical backfill or duplicate notices
  -- from retries / updated_at / edits to unrelated fields.
  IF OLD.status IS NOT DISTINCT FROM NEW.status
     AND OLD.status_pembayaran IS NOT DISTINCT FROM NEW.status_pembayaran THEN
    RETURN NEW;
  END IF;

  IF OLD.status IS DISTINCT FROM NEW.status THEN
    CASE NEW.status
      WHEN 'diproses' THEN
        v_type := 'order_buyer_processing';
        v_title := 'Pesanan Diterima';
        v_message := 'Penjual sedang menyiapkan pesananmu.';
      WHEN 'siap_diambil' THEN
        v_type := 'order_buyer_ready';
        v_title := 'Pesanan Siap Diambil!';
        v_message := 'Pesanan telah ditandai siap diambil. Jika masih siap, kamu boleh mengambilnya tanpa menunggu jam target.';
      WHEN 'selesai' THEN
        v_type := 'order_buyer_completed';
        v_title := 'Pesanan Selesai';
        v_message := 'Pesanan telah ditandai selesai. Terima kasih sudah jajan di Pojok Kantin!';
      WHEN 'dibatalkan' THEN
        -- validate_order_payment BEFORE UPDATE switches a paid,
        -- cancelled order to menunggu_refund. Consolidate both changes.
        IF NEW.status_pembayaran = 'menunggu_refund' THEN
          v_type := 'order_buyer_refund_pending';
          v_title := 'Pesanan Dibatalkan • Menunggu Refund';
          v_message := 'Pesanan dibatalkan setelah pembayaran dikonfirmasi. Pengembalian dana menunggu konfirmasi penjual.';
        ELSE
          v_type := 'order_buyer_cancelled';
          v_title := 'Pesanan Dibatalkan';
          v_message := 'Pesanan telah dibatalkan. Buka detail untuk melihat alasan pembatalan.';
        END IF;
      ELSE
        -- No buyer notice for initial creation or unrelated statuses.
        RETURN NEW;
    END CASE;
  ELSIF OLD.status_pembayaran IS DISTINCT FROM NEW.status_pembayaran THEN
    CASE NEW.status_pembayaran
      WHEN 'lunas' THEN
        v_type := 'order_buyer_paid';
        v_title := 'Pembayaran Dikonfirmasi';
        v_message := 'Penjual telah mengonfirmasi pembayaran pesananmu.';
      WHEN 'refunded' THEN
        v_type := 'order_buyer_refunded';
        v_title := 'Pengembalian Dana Dikonfirmasi';
        v_message := 'Penjual telah menandai pengembalian dana sebagai selesai. Cek penerimaan danamu.';
      ELSE
        RETURN NEW;
    END CASE;
  END IF;

  IF v_type IS NOT NULL THEN
    INSERT INTO public.notifications (
      recipient_id, type, title, message, reference_id
    ) VALUES (
      NEW.buyer_id, v_type, v_title,
      pg_catalog.format('%s (#%s) — %s', v_kantin, v_code, v_message),
      NEW.id
    );
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_buyer_order_event()
FROM PUBLIC, anon, authenticated;

-- Leave all existing seller, payment and administration triggers intact.
DROP TRIGGER IF EXISTS trg_notify_buyer_order_event ON public.orders;
CREATE TRIGGER trg_notify_buyer_order_event
AFTER UPDATE ON public.orders
FOR EACH ROW
WHEN (
  OLD.status IS DISTINCT FROM NEW.status
  OR OLD.status_pembayaran IS DISTINCT FROM NEW.status_pembayaran
)
EXECUTE FUNCTION public.notify_buyer_order_event();

COMMIT;
