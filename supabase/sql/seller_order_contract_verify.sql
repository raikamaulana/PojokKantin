-- READ ONLY. No live order/customer data and no changes.
-- Functions: exact argument names and transition/business constraints.
SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS arguments,
       pg_get_function_result(p.oid) AS result_type,
       p.prosecdef AS security_definer,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_execute,
       pg_get_functiondef(p.oid) AS definition
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.prokind = 'f'
  AND p.proname IN ('update_order_status','cancel_order','confirm_payment',
                    'get_order_buyer','require_payment_order_owner','require_order_user')
ORDER BY p.proname, arguments;

SELECT tablename, policyname, roles, cmd, qual, with_check
FROM pg_policies
WHERE schemaname = 'public' AND tablename IN ('orders','order_items','payments','refunds')
ORDER BY tablename, policyname;

SELECT table_name, column_name, data_type, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name IN ('orders','order_items','payments','refunds')
ORDER BY table_name, ordinal_position;
