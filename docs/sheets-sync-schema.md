# Retur Barang — Sinkronisasi Google Sheets (v+9)

## Ringkasan

Data lokal (SharedPreferences JSON) tetap menjadi **sumber kebenaran** —
aplikasi tetap bisa dipakai offline. Tombol "Sinkronisasi ke Sheets" di
halaman Pengaturan mengirim **seluruh** laporan ke Google Sheet lewat
Apps Script Web App. Sheet menjadi cermin/database cadangan: laporan yang
dihapus di aplikasi ikut hilang dari Sheet pada sinkronisasi berikutnya.

Pola ini sama persis dengan backup Sheets DasboardReport
(`lib/sync/sheets_backup.dart` + `docs/sheets-backup-apps-script.gs`).

## Skema Sheet

Spreadsheet: **"Retur Barang"** (buat baru). Satu tab: **Retur**.

Header baris 1 (ditulis ulang oleh script):

| Kolom | Isi | Sumber |
|---|---|---|
| nomor | RT-YYYYMMDD-001 | `Retur.nomor` (kunci) |
| id | id unik (ms epoch) | `Retur.id` |
| tanggal_order | ISO 8601 | `Retur.tanggalOrder` |
| tanggal_kasus | ISO 8601 | `Retur.tanggalKasus` |
| channel | Shopee / Tokopedia / ... | `Retur.channel` |
| detail | rincian kasus | `Retur.detail` |
| followup | catatan tindak lanjut | `Retur.followup` |
| status | Menunggu / Diproses / ... | `Retur.status` |
| nama_produk | nama produk | `Retur.namaProduk` |
| nominal_produk | angka (Rp) | `Retur.nominalProduk` |
| nominal_claim | angka (Rp) | `Retur.nominalClaim` |
| metode_pembayaran | Transfer Bank / COD / ... | `Retur.metodePembayaran` |
| status_barang | Belum Dikirim Balik / ... | `Retur.statusBarang` |
| jumlah_foto | jumlah foto produk | `Retur.fotoPaths.length` |

**Foto TIDAK dikirim ke Sheet** — hanya jumlahnya. Foto tetap tersimpan
di HP.

## Protokol

- Payload POST JSON: `{ type: 'backup', app: 'ReturBarang', version,
  pengguna, exportedAt, tabs: { Retur: [ {...}, ... ] } }`.
- URL Web App diisi via `--dart-define=SHEETS_WEBAPP_URL=<url /exec>`.
  Bila belum dikonfigurasi, tombol sinkronisasi menampilkan pesan
  "belum dikonfigurasi" dan tidak mengirim apa pun.
- Kunci pencocokan: `nomor`. Baris lama yang nomornya tidak ada di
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

## Cara deploy (dilakukan di akun Google user)

1. Buat spreadsheet baru bernama "Retur Barang".
2. Extensions → Apps Script, tempel isi
   `docs/sheets-sync-apps-script.gs`.
3. Deploy → New deployment → Web app → Execute as: Me,
   Who has access: Anyone → Deploy → salin URL `/exec`.
4. Rebuild APK dengan
   `--dart-define=SHEETS_WEBAPP_URL=<url /exec>`.
5. Di aplikasi: Pengaturan → Data → "Sinkronisasi ke Sheets".

## Deployment aktif (5 Des 2026 ~08:20 WIB)

- Spreadsheet: https://docs.google.com/spreadsheets/d/1zRGBwAKj_PQQfOUjLt0XaxT6pKePWy45yQTxRCQabAg/edit
- Web App URL (/exec): https://script.google.com/macros/s/AKfycbz1vdeNMMF6r_8Ay0U148RZ5FPReAUDatTNAruJeyqr_4KefuvrAsA8wXUxxx0CxvO9/exec
- Deployment: "Retur Barang sync v1", Version 1, Deployment ID AKfycbz1vdeNMMF6r_8Ay0U148RZ5FPReAUDatTNAruJeyqr_4KefuvrAsA8wXUxxx0CxvO9
- Terverifikasi 08:30 WIB: POST backup uji (tabs Retur kosong) menulis header 14 kolom ke tab Retur. Catatan: respons body /exec tidak bisa dibaca dari VM (proxy macet di script.googleusercontent.com) — verifikasi lewat Sheets API, bukan lewat body respons.

## Yang BELUM ada (kemungkinan lanjutan)

- Unduh/pulihkan data dari Sheet ke aplikasi (restore) — belum dibuat;
  sinkronisasi saat ini satu arah (aplikasi → Sheet).
- Tautan foto di Sheet (butuh upload foto ke Drive) — belum dibuat.
