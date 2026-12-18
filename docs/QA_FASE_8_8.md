# Checklist Android — Fase 8.8

Gunakan akun pembeli A, pembeli B, penjual dan admin pengujian. Gunakan transaksi dummy dan metode pembayaran yang disimulasikan, jangan kirim uang sungguhan. Siapkan dua kantin bila ingin tes multi-kantin.

| ID | Uji | Hasil yang diharapkan |
|---|---|---|
| QA-01 | Login A, tambah 2 menu dari kantin A dan 1 dari kantin B | Item digabung per kantin, total keseluruhan benar, checkout terpisah |
| QA-02 | Tutup/relaunch aplikasi | Keranjang A masih ada; pengingat di atas bottom bar tampil |
| QA-03 | Checkout hanya kantin A | Keranjang A kosong setelah berhasil, B tetap ada, order masuk menunggu |
| QA-04 | Checkout pada jam operasional, cukup jauh dari tutup | Target minimal 15 menit; tidak melebihi jam tutup, tidak lintas hari WIB |
| QA-05 | Buka manual di luar jam operasional | Target antara 10–15 menit, tidak lintas hari WIB |
| QA-06 | Tutup kantin saat isi keranjang masih ada; habiskan menu; ubah harga | Pesan validasi sesuai kondisi; tidak membuat pesanan dengan data lama |
| QA-07 | Checkout catatan 500 karakter atau kurang; coba catatan terlalu panjang | Catatan valid sampai penjual dan admin; catatan berlebih ditolak |
| QA-08 | Tekan submit berulang atau kehilangan koneksi setelah request lalu retry melalui UI | Tidak ada order ganda; status checkout dipulihkan atau error aman; keranjang tidak hilang tanpa order |
| QA-09 | Penjual ACC → Siap diambil | Badge pesanan masuk/notifikasi sesuai; tracker berubah; pembeli mendapat notifikasi; boleh diambil lebih awal |
| QA-10 | Coba menyelesaikan sebelum pembayaran terkonfirmasi | Ditolak; setelah konfirmasi pembayaran dummy dan selesai, tracker hilang |
| QA-11 | Pembeli membatalkan pesanan menunggu dengan alasan | Riwayat dibatalkan, belum lunas, tidak ada refund |
| QA-12 | Pembeli mencoba membatalkan pesanan diproses | Pembatalan tidak tersedia/ditolak |
| QA-13 | Penjual batalkan pesanan yang sudah ditandai lunas | Status menunggu refund; tracker tidak hilang sampai refund dikonfirmasi |
| QA-14 | Konfirmasi refund dummy lalu ulangi aksi | Status dana dikembalikan; tracker hilang, percobaan konfirmasi ulang ditolak, riwayat tetap tersedia |
| QA-15 | Ada 3 aktivitas bersamaan | Dropdown tracker maksimal 2 baris, dapat scroll, tidak menutupi bottom bar; ringkasan 1 kantin tidak menyisakan ruang kosong |
| QA-16 | Logout A lalu login B | Keranjang, notifikasi, pesanan dan tracker A tidak muncul di B; setelah login A lagi data sesuai |
| QA-17 | B mencoba akses detail transaksi A (misalnya dari route yang diketahui) | Tidak bisa membaca/mengubah pesanan yang bukan miliknya |
| QA-18 | Login admin: monitoring semua waktu, hari ini, 7 hari, filter status/pembayaran dan cari | Hasil dan ringkasan konsisten dengan filter; detail sesuai produk dan catatan; tidak ada tombol mutasi penjual |
| QA-19 | Admin paginate jika lebih dari satu halaman | Tidak ada duplikat/missing pada data stabil, hasil lama tidak tercampur setelah filter diubah |
| QA-20 | Periksa pusat notifikasi pembeli dan penjual, buka notifikasi, hapus dibaca | Tujuan sesuai order; notifikasi belum dibaca tidak terhapus; tidak menghapus notifikasi kategori lain secara tak sengaja |
| QA-21 | Penjual kembali ke panel pengguna, mencoba membeli menu kantin sendiri dan kantin lain | Kantin sendiri ditolak; kantin lain dapat dipesan sesuai syarat |
| QA-22 | Android layar kecil, buka keyboard checkout/catatan, roll list dengan tracker, rotate bila didukung | Tidak ada overflow kuning/hitam, background tetap rapi; warna maroon dan soft abstract tidak berubah |

Catat PASS/FAIL dan bukti untuk setiap ID. Untuk kegagalan, kirim ID uji, langkah reproduksi, hasil aktual, dan pesan log (hapus token/email/nomor pribadi). Selesaikan kegagalan sebelum push.

## Setelah semua lulus

```sh
git status
git add test/transaction_cross_role_regression_test.dart supabase/sql/phase88_checkout_role_guard.sql supabase/sql/phase88_transaction_audit.sql supabase/sql/phase88_e2e_rollback.sql docs/QA_FASE_8_8.md README_FASE_8_8.md
git commit -m "test: finalize order lifecycle regression and enforce checkout roles"
git push
```

Jangan commit file hasil isi UUID testing, kredensial, atau data personal; kembalikan placeholder NULL terlebih dahulu.
