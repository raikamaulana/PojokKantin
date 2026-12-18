-- Fase 8.1: audit READ ONLY. Tidak membuat atau mengubah pesanan.
select table_name, column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and (table_name in ('orders', 'order_items', 'payments', 'refunds')
       or table_name like '%cart%')
order by table_name, ordinal_position;

select c.conrelid::regclass as relation, c.conname,
       pg_get_constraintdef(c.oid) as definition
from pg_constraint c
join pg_class cl on cl.oid = c.conrelid
join pg_namespace n on n.oid = cl.relnamespace
where n.nspname = 'public'
  and cl.relname in ('orders', 'order_items', 'payments', 'refunds')
order by relation, c.conname;

select schemaname, tablename, policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public'
  and tablename in ('orders', 'order_items', 'payments', 'refunds')
order by tablename, policyname;

select p.proname, pg_get_function_identity_arguments(p.oid) as arguments,
       pg_get_function_result(p.oid) as result_type,
       p.prosecdef as security_definer,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
       pg_get_functiondef(p.oid) as definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.prokind = 'f'
  and p.proname in (
    'create_order', 'require_order_user', 'get_order_buyer',
    'update_order_status', 'cancel_order', 'confirm_payment',
    'confirm_refund', 'require_payment_order_owner'
  )
order by p.proname, arguments;

-- Return only metadata and definitions; do not query order/customer data.
