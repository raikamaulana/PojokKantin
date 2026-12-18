-- Fase 7.1-7.3: AUDIT READ ONLY. Tidak mengubah data, fungsi, atau policy.
-- Jalankan di SQL Editor dan cocokkan dengan README paket sebelum memasang.
select column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public' and table_name = 'menus'
order by ordinal_position;

select conname, pg_get_constraintdef(oid) as definition
from pg_constraint
where conrelid = 'public.menus'::regclass
order by conname;

select kategori, count(*) as jumlah
from public.menus
group by kategori
order by kategori;

select schemaname, tablename, policyname, roles, cmd, qual, with_check
from pg_policies
where (schemaname = 'public' and tablename = 'menus')
   or (schemaname = 'storage' and tablename = 'objects')
order by schemaname, tablename, policyname;

select p.proname, pg_get_function_identity_arguments(p.oid) as arguments,
       p.prosecdef as security_definer,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
       pg_get_functiondef(p.oid) as definition
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in (
    'create_menu', 'update_menu', 'set_menu_availability', 'delete_menu',
    'require_active_kantin_owner', 'require_menu_owner', 'validate_menu_input',
    'can_delete_image', 'can_upload_image'
  )
order by p.proname, arguments;

select column_name, privilege_type
from information_schema.column_privileges
where table_schema = 'public' and table_name = 'menus'
  and grantee = 'authenticated'
order by column_name, privilege_type;

select id, public, file_size_limit, allowed_mime_types
from storage.buckets
where id = 'menu-images';
