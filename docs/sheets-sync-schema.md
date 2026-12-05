# Retur Barang — Sinkronisasi Google Sheets (format baru v+11)

## Ringkasan

Data lokal (SharedPreferences JSON) tetap menjadi **sumber kebenaran** —
aplikasi tetap bisa dipakai offline. Tombol "Sinkronisasi ke Sheets" di
halaman Pengaturan mengirim **seluruh** laporan ke Google Sheet lewat
Apps Script Web App. Sheet menjadi cermin/database cadangan: laporan yang
dihapus di aplikasi ikut hilang dari Sheet pada sinkronisasi berikutnya.

Pola ini sama persis dengan backup Sheets DasboardReport
(`lib/sync/sheets_backup.dart` + `docs/sheets-backup-apps-script.gs`).

## Skema Sheet (16 kolom format baru)

Spreadsheet: **"Retur Barang"**. Satu tab yang disinkronkan: **Retur**.
Tab "Template Baru" TIDAK disentuh oleh sync (hanya jadi acuan header).

Header baris 1 (ditulis ulang oleh script) — SAMA PERSIS dengan header
tab "Template Baru":

| Kolom | Isi | Sumber |
|---|---|---|
| Nomor | RT-YYYYMMDD-001 | `Retur.nomor` (kunci) |
| Order Date | ISO 8601 | `Retur.tanggalOrder` |
| Submission Date | ISO 8601 | `Retur.tanggalKasus` |
| Kategori Kendala | teks bebas | `Retur.kategoriKendala` |
| Marketplace | Shopee / Tiktok by Tokopedia / ... | `Retur.channel` |
| Order No | nomor order marketplace | `Retur.orderNo` |
| Case Detail | rincian kasus | `Retur.detail` |
| Follow up Date | ISO 8601 | `Retur.followupDate` |
| Case Status | Open - ... / Closed - ... / Empty Box Paid | `Retur.status` |
| Product Name | nama produk | `Retur.namaProduk` |
| Nominal | angka (Rp) | `Retur.nominalProduk` |
| Claim Paid | angka (Rp) | `Retur.nominalClaim` |
| Prioritas | P1 / P2 / P3 (otomatis dari Nominal) | `Retur.prioritas` |
| Payment Method | COD / NON COD | `Retur.metodePembayaran` |
| status barang | Dijual kembali / ... | `Retur.statusBarang` |
| Jumlah Foto | jumlah foto produk | `Retur.fotoPaths.length` |

**Foto TIDAK dikirim ke Sheet** — hanya jumlahnya. Foto tetap tersimpan
di HP.

## Protokol

- Payload POST JSON: `{ type: 'backup', app: 'ReturBarang', version,
  pengguna, exportedAt, tabs: { Retur: [ {...}, ... ] } }`.
- URL Web App diisi via `--dart-define=SHEETS_WEBAPP_URL=<url /exec>`.
  Bila belum dikonfigurasi, tombol sinkronisasi menampilkan pesan
  "belum dikonfigurasi" dan tidak mengirim apa pun.
- Kunci pencocokan: `Nomor`. Baris lama yang nomornya tidak ada di
  payload DIHAPUS; yang ada diperbarui; yang baru ditambahkan.
- Hanya tab `Retur` yang diproses; tab lain tidak disentuh.
- HTTP: Content-Type `text/plain` (seperti DasboardReport), dan redirect
  harus diikuti manual — Apps Script membalas POST ke /exec dengan
  HTTP 302 ke script.googleusercontent.com yang HANYA menerima GET
  (POST ulang = HTTP 405). Jadi: 301/302/303 diikuti dengan GET,
  307/308 mempertahankan POST + body. (Lihat `postJson` di
  `sheets_backup.dart` DasboardReport — salin pendekatannya.)
- Respons sukses: JSON `{"ok":true}`. Bila jawabannya HTML (halaman
  login), deployment meminta login — bukan payload yang salah.

## Cara deploy / redeploy (dilakukan di akun Google user)

1. Buka spreadsheet "Retur Barang".
2. Extensions → Apps Script, tempel isi
   `docs/sheets-sync-apps-script.gs` (ganti isi lama).
3. Deploy → Manage deployments → edit deployment "Retur Barang sync" →
   Version: New version → Deploy. URL /exec TIDAK berubah.
4. Di aplikasi: Pengaturan → Data → "Sinkronisasi ke Sheets".

## Deployment aktif

- Spreadsheet: https://docs.google.com/spreadsheets/d/1zRGBwAKj_PQQfOUjLt0XaxT6pKePWy45yQTxRCQabAg/edit
- Web App URL (/exec): https://script.google.com/macros/s/AKfycbz1vdeNMMF6r_8Ay0U148RZ5FPReAUDatTNAruJeyqr_4KefuvrAsA8wXUxxx0CxvO9/exec
- Deployment: "Retur Barang sync v1", Version 1, Deployment ID AKfycbz1vdeNMMF6r_8Ay0U148RZ5FPReAUDatTNAruJeyqr_4KefuvrAsA8wXUxxx0CxvO9
- Terverifikasi 5 Des 08:30 WIB (skema LAMA 14 kolom): POST backup uji
  (tabs Retur kosong) menulis header 14 kolom ke tab Retur. Catatan:
  respons body /exec tidak bisa dibaca dari VM (proxy macet di
  script.googleusercontent.com) — verifikasi lewat Sheets API, bukan
  lewat body respons.

## ⚠️ WAJIB REDEPLOY sebelum sync pertama dengan v+11

Deployment di atas masih menjalankan skrip LAMA (14 kolom snake_case:
`nomor`, `tanggal_order`, ...). APK v+11 mengirim 16 kolom format baru
(`Nomor`, `Order Date`, ...). Bila sync v+11 dikirim ke deployment lama:

- skrip lama tidak menemukan kunci `nomor` di payload (kuncinya kini
  `Nomor`) → semua baris dianggap tidak ada di payload → **data lama di
  tab "Retur" bisa TERHAPUS**, dan baris baru tertulis kosong.

Jadi: **redeploy skrip baru dulu** (langkah 2–3 di atas), baru tekan
"Sinkronisasi ke Sheets" di APK v+11. URL /exec tetap sama, APK tidak
perlu di-rebuild setelah redeploy.

## Yang BELUM ada (kemungkinan lanjutan)

- Unduh/pulihkan data dari Sheet ke aplikasi (restore) — belum dibuat;
  sinkronisasi saat ini satu arah (aplikasi → Sheet).
- Tautan foto di Sheet (butuh upload foto ke Drive) — belum dibuat.
- Verifikasi end-to-end sync v+11 dengan data nyata — belum dilakukan
  (butuh redeploy skrip baru + data nyata di HP user).
