-- Read-only checks. Run in SQL Editor after migration.
SELECT relrowsecurity AS rls_enabled FROM pg_class WHERE oid = 'public.notifications'::regclass;
SELECT policyname, cmd, roles, qual FROM pg_policies WHERE schemaname = 'public' AND tablename = 'notifications';
SELECT grantee, privilege_type FROM information_schema.role_table_grants WHERE table_schema = 'public' AND table_name = 'notifications' AND grantee IN ('anon','authenticated','PUBLIC');
SELECT pubname, schemaname, tablename FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'notifications';
SELECT tgname, tgenabled FROM pg_trigger WHERE tgrelid = 'public.kantins'::regclass AND tgname = 'trg_notify_kantin_event';
SELECT p.role, n.type, count(*) AS total, count(*) FILTER (WHERE n.read_at IS NULL) AS unread FROM public.notifications n JOIN public.profiles p ON p.id = n.recipient_id GROUP BY p.role,n.type ORDER BY p.role,n.type;
SELECT k.nama, k.status, count(n.id) AS admin_notifications FROM public.kantins k LEFT JOIN public.notifications n ON n.reference_id = k.id AND n.type IN ('kantin_application_new','kantin_application_resubmitted') WHERE k.status = 'pending' GROUP BY k.id,k.nama,k.status;
