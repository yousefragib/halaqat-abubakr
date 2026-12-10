-- Let each notification recipient mark only their own notification as read.
REVOKE UPDATE ON TABLE public.notifications FROM authenticated;
GRANT UPDATE (read_at) ON TABLE public.notifications TO authenticated;

DROP POLICY IF EXISTS notifications_recipient_mark_read ON public.notifications;
CREATE POLICY notifications_recipient_mark_read
  ON public.notifications
  FOR UPDATE
  TO authenticated
  USING (recipient_id = auth.uid())
  WITH CHECK (recipient_id = auth.uid());

CREATE OR REPLACE FUNCTION public.sync_notification_delivery_read()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.read_at IS NOT NULL AND OLD.read_at IS NULL THEN
    UPDATE public.notification_deliveries
       SET status = 'read',
           read_at = NEW.read_at,
           updated_at = now()
     WHERE notification_id = NEW.id
       AND recipient_id = NEW.recipient_id
       AND status <> 'read';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_notification_delivery_read ON public.notifications;
CREATE TRIGGER trg_sync_notification_delivery_read
AFTER UPDATE OF read_at ON public.notifications
FOR EACH ROW
EXECUTE FUNCTION public.sync_notification_delivery_read();
