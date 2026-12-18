-- READ ONLY. Cancellation RPC sets status only; verify payment-state trigger.
SELECT t.tgname, t.tgenabled, pg_get_triggerdef(t.oid) AS trigger_definition,
       pg_get_functiondef(t.tgfoid) AS function_definition
FROM pg_trigger t
WHERE t.tgrelid = 'public.orders'::regclass AND NOT t.tgisinternal
ORDER BY t.tgname;

SELECT conname, pg_get_constraintdef(oid) AS definition
FROM pg_constraint WHERE conrelid = 'public.orders'::regclass
ORDER BY conname;
