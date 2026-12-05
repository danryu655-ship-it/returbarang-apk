# Retur Barang

Aplikasi Android untuk mencatat laporan retur barang — offline-first, data tersimpan di HP. Dibuat dengan Flutter.

## Form laporan (12 field)

1. Tanggal Order
2. Tanggal Kasus
3. Channel (Shopee, Tokopedia, TikTok Shop, Lazada, WhatsApp, Offline/Toko, Lainnya)
4. Detail
5. Followup
6. Status (Menunggu, Diproses, Disetujui, Ditolak, Selesai, Refund Selesai)
7. Nama Produk
8. Nominal Produk (Rp)
9. Nominal Claim (Rp)
10. Metode Pembayaran (Transfer Bank, COD, QRIS, E-Wallet, Kartu, Lainnya)
11. Status Barang (Belum Dikirim Balik, Sudah Dikirim Balik, Diterima Penjual, Rusak, Baik)
12. Foto Produk (dari galeri atau kamera, bisa lebih dari 1 foto)

Setiap laporan mendapat nomor otomatis `RT-YYYYMMDD-001` (urut per hari berdasarkan Tanggal Kasus).

## Fitur

- Header rapi di beranda: logo, chip versi aplikasi, nama Pengguna (bisa diubah, tersimpan lokal), dan baris tombol aksi: Download PDF, Export Excel, Import Excel, Download Template
- Daftar laporan dengan tab SAAT INI / SELESAI / RETUR, urut terbaru dulu (Tanggal Kasus); kartu laporan menampilkan tanggal lengkap, nomor laporan, nominal Claim, dan status
- Pencarian (nama produk / nomor laporan / channel) dan filter (Status, Channel, Status Barang)
- Detail, ubah, dan hapus laporan (hapus ikut menghapus file foto)
- Ringkasan di beranda gaya kartu: total laporan, per status (Menunggu, Diproses, Selesai, Ditolak), breakdown per Status dan per Channel
- Kartu nominal di beranda: Total Nominal Claim dan Total Nominal Produk dengan angka besar, plus claim hari ini
- Export Excel (.xlsx asli: sheet "Retur" + sheet "Info"), Export CSV (semua field), dan Export PDF (ringkasan + daftar laporan + foto pertama tiap laporan)
- Import Excel (.xlsx/.csv): pemetaan kolom berdasarkan nama header, validasi per baris, dialog konfirmasi sebelum import
- Download Template (.xlsx): header 12 field + 1 baris contoh + sheet "Petunjuk", bisa diisi lalu di-import kembali
- Data tersimpan lokal di HP (SharedPreferences + salinan foto di direktori aplikasi), tetap ada setelah aplikasi ditutup — tanpa login, tanpa server

## Riwayat versi

- **v1.0.0+2** — header rapi (versi + pengguna), Export/Import Excel .xlsx, Download Template, tab SAAT INI/SELESAI/RETUR, kartu beranda gaya myne + kartu nominal, hardening anti-crash (logo errorBuilder, load data aman, layar error ramah)
- **v1.0.0+1** — rilis awal: form 12 field, foto produk, export CSV/PDF

## Cara build lokal

Butuh Flutter 3.50.0 dan JDK 17.

```bash
source ~/.bashrc
export GRADLE_USER_HOME=~/workspace/gradle-home
export JAVA_TOOL_OPTIONS=-Djava.net.preferIPv4Stack=true
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

APK hasil build ada di `build/app/outputs/flutter-apk/` (pilih `arm64-v8a` untuk kebanyakan HP Android).

## Signing release

Build release memakai keystore sendiri via `android/key.properties`. Keystore release dan file `key.properties` **TIDAK disertakan di repo ini** — buat keystore sendiri dan isi `android/key.properties` (file itu sudah di-`.gitignore`) sebelum build release.

## Rilis

APK siap instal tersedia di halaman [Releases](../../releases) repo ini.
