-- Audit read-only. Tidak mengubah atau menghapus data.
-- Menampilkan menu identik yang memiliki ID berbeda dalam satu kantin.
select
  kantin_id,
  lower(btrim(nama)) as nama_normal,
  lower(btrim(kategori::text)) as kategori_normal,
  btrim(coalesce(deskripsi, '')) as deskripsi,
  harga,
  tersedia,
  image_url,
  count(*) as jumlah,
  array_agg(id order by created_at asc nulls last, id) as menu_ids
from public.menus
where deleted_at is null
group by kantin_id, lower(btrim(nama)), lower(btrim(kategori::text)),
         btrim(coalesce(deskripsi, '')), harga, tersedia, image_url
having count(*) > 1
order by jumlah desc, nama_normal;
