-- Read-only: tidak menambah/mengubah fungsi, data, grants, atau RLS.
select column_name, data_type, is_nullable
from information_schema.columns
where table_schema = 'public' and table_name = 'menus'
order by ordinal_position;

select column_name, privilege_type
from information_schema.column_privileges
where table_schema = 'public' and table_name = 'menus'
  and grantee = 'authenticated'
order by column_name, privilege_type;

select policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public' and tablename = 'menus'
order by policyname;

select m.kategori, count(*) as jumlah
from public.menus m
where m.deleted_at is null
group by m.kategori
order by m.kategori;
