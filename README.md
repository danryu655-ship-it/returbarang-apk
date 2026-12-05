# Retur Barang

Aplikasi Android untuk mencatat laporan retur barang — offline-first, data tersimpan di HP. Dibuat dengan Flutter.

## Form laporan (format baru v+11, 16 kolom)

1. Order Date
2. Submission Date
3. Kategori Kendala
4. Marketplace (Shopee, Tiktok by Tokopedia, Zalora, Clone Shopee, Lazada, Blibli, Clone Tiktok by Tokopedia, Shopee 2 (IDF), KOL)
5. Order No
6. Case Detail
7. Follow up Date
8. Case Status (Open - Tinjauan, Open - Tunggu Pengembalian Barang, Open - Proses Klaim, Open - Tunggu Pembayaran Klaim, Closed - Claim paid, Closed - Klaim Ditolak, Closed - Delivered, Closed - Complete RTS, Closed - Hilang/Rusak, Empty Box Paid)
9. Product Name
10. Nominal (Rp)
11. Claim Paid (Rp) — kolom terpisah dari Nominal
12. Prioritas — otomatis dari Nominal: P1 > Rp 2.000.000, P2 Rp 1.000.000–2.000.000, P3 < Rp 1.000.000
13. Payment Method (COD, NON COD)
14. status barang (Dijual kembali, Live Display, PWS Jual sebagai Tester, Internal Keep, Rusak/Hilang, Decant, retur klaim ke PWS)
15. Foto Produk (dari galeri atau kamera, bisa lebih dari 1 foto)

Setiap laporan mendapat nomor otomatis `RT-YYYYMMDD-001` (urut per hari berdasarkan Submission Date). Data lama v+10 tetap bisa dibaca — nilai lama dinormalisasi ke daftar baru saat dimuat.

## Fitur

- Header rapi di beranda: logo, chip versi aplikasi, nama Pengguna (bisa diubah, tersimpan lokal), dan baris tombol aksi: Download PDF, Export Excel, Import Excel, Download Template
- Daftar laporan dengan tab SAAT INI (semua Open) / SELESAI (semua Closed) / RETUR (semua), urut terbaru dulu (Submission Date); kartu laporan menampilkan tanggal lengkap, nomor laporan, Nominal, dan Case Status
- Pencarian (nama produk / nomor laporan / Order No) dan filter (Case Status, Marketplace, status barang)
- Detail, ubah, dan hapus laporan (hapus ikut menghapus file foto)
- Ringkasan di beranda gaya kartu: total laporan, Open, Closed, P1, laporan hari ini; breakdown per Case Status dan per Marketplace
- Kartu nominal di beranda: Total Claim Paid dan Total Nominal dengan angka besar, plus claim hari ini
- Export Excel (.xlsx asli: sheet "Retur" + sheet "Info"), Export CSV (semua field), dan Export PDF (ringkasan + daftar laporan + foto pertama tiap laporan)
- Import Excel (.xlsx/.csv): pemetaan kolom berdasarkan nama header, validasi per baris, dialog konfirmasi sebelum import (header lama v+10 tetap diterima)
- Download Template (.xlsx): header 16 field + 1 baris contoh + sheet "Petunjuk", bisa diisi lalu di-import kembali
- Sinkronisasi ke Google Sheets (satu arah, aplikasi ke Sheet): Pengaturan → Data → "Sinkronisasi ke Sheets". Lihat `docs/sheets-sync-schema.md`. ⚠️ Sebelum sync pertama dengan v+11, redeploy dulu skrip Apps Script baru — deployment lama masih skema 14 kolom.
- Data tersimpan lokal di HP (SharedPreferences + salinan foto di direktori aplikasi), tetap ada setelah aplikasi ditutup — tanpa login, tanpa server

## Riwayat versi

- **v1.0.0+11** — format baru: Marketplace, Order No, Case Status, Prioritas otomatis dari Nominal; Nominal dan Claim Paid jadi dua kolom terpisah; sync Sheets 16 kolom. Package + signing sama dengan v+10, bisa install tanpa uninstall.
- **v1.0.0+10** — sinkronisasi ke Google Sheets aktif (URL Web App masuk ke APK)
- **v1.0.0+9** — kode sinkronisasi Sheets di aplikasi + chip versi dihapus dari header
- **v1.0.0+2** — header rapi (versi + pengguna), Export/Import Excel .xlsx, Download Template, tab SAAT INI/SELESAI/RETUR, kartu beranda gaya myne + kartu nominal, hardening anti-crash (logo errorBuilder, load data aman, layar error ramah)
- **v1.0.0+1** — rilis awal: form 12 field, foto produk, export CSV/PDF

## Cara build lokal

Butuh Flutter 3.35.7 dan JDK 17.

```bash
source ~/.bashrc
export PATH="$HOME/workspace/flutter-3.35.7/bin:$PATH"
export JAVA_HOME="$HOME/workspace/jdk17"
export GRADLE_USER_HOME=~/workspace/gradle-home
export JAVA_TOOL_OPTIONS=-Djava.net.preferIPv4Stack=true
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=SHEETS_WEBAPP_URL=<url /exec>
```

APK hasil build ada di `build/app/outputs/flutter-apk/app-release.apk` (universal).

## Signing release

Build release memakai keystore sendiri via `android/key.properties`. Keystore release dan file `key.properties` **TIDAK disertakan di repo ini** — buat keystore sendiri dan isi `android/key.properties` (file itu sudah di-`.gitignore`) sebelum build release.

## Rilis

APK siap instal tersedia di halaman [Releases](../../releases) repo ini.
