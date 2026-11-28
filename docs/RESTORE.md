# Pemulihan data D1 (ringkas)

Ada dua lapis pengaman:
1. **Time Travel (bawaan Cloudflare)** - memulihkan seluruh database ke titik waktu mana pun dalam 30 hari terakhir. Tanpa setup.
2. **File backup** (`backups\inventory-aset-*.sql` harian, salinan di OneDrive, plus `pre-deploy-*.sql` tiap deploy manual).

## Kapan memulihkan?
Hanya bila **data** rusak. Bila masalahnya fitur/tampilan, cukup rollback kode:
`npx.cmd wrangler rollback <VERSION_ID> -y`

## Pulihkan dengan Time Travel (disarankan)
1. Simpan bookmark posisi sekarang (supaya bisa dibatalkan):
   `npx.cmd wrangler d1 time-travel info inventory-aset`
2. Pulihkan ke waktu sebelum kejadian (UTC; WIB = UTC+7):
   `npx.cmd wrangler d1 time-travel restore inventory-aset --timestamp=2026-11-28T11:45:00Z`
3. Bila salah, kembalikan dengan bookmark dari langkah 1:
   `npx.cmd wrangler d1 time-travel restore inventory-aset --bookmark=<BOOKMARK>`
Catatan: seluruh database kembali ke titik itu; input sah setelah titik itu ikut hilang.

## Pulihkan dari file .sql (bila Time Travel tidak cukup)
File .sql memuat `CREATE TABLE`, jadi **jangan** dijalankan langsung ke database yang ada. Buat database baru, uji, lalu arahkan binding:
1. `npx.cmd wrangler d1 create inventory-aset-restore`
2. `npx.cmd wrangler d1 execute inventory-aset-restore --remote --file backups\<file>.sql`
   (baris data yang sangat panjang bisa ditolak; bila begitu, minta bantuan sebelum lanjut)
3. Uji pada staging dahulu, bukan langsung di live.

## Latihan pemulihan
Sekali sebulan: `scripts\backup-check.ps1`, lalu `npm.cmd test` (memakai backup terbaru) untuk memastikan backup bisa dibaca.
