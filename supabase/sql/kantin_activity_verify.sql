-- Read-only structural checks. SQL Editor is privileged; not an RLS test.
SELECT relrowsecurity FROM pg_class WHERE oid='public.kantin_activity_logs'::regclass;
SELECT tgname,tgenabled FROM pg_trigger WHERE tgrelid='public.kantins'::regclass AND tgname='trg_log_kantin_activity';
SELECT has_table_privilege('authenticated','public.kantin_activity_logs','SELECT') AS direct_select,
 has_table_privilege('authenticated','public.kantin_activity_logs','INSERT') AS direct_insert,
 has_table_privilege('authenticated','public.kantin_activity_logs','UPDATE') AS direct_update,
 has_table_privilege('authenticated','public.kantin_activity_logs','DELETE') AS direct_delete,
 has_function_privilege('authenticated','public.get_kantin_activity_logs(uuid,integer,integer)','EXECUTE') AS rpc_execute;
SELECT event_type,is_backfill,count(*) FROM public.kantin_activity_logs GROUP BY 1,2 ORDER BY 1,2;
