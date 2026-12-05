Retur Barang
Aplikasi Android untuk mencatat laporan retur barang — offline-first, data tersimpan di HP. Dibuat dengan Flutter.
Form laporan
Setiap laporan mendapat nomor otomatis RT-YYYYMMDD-001 (urut per hari berdasarkan Submission Date).
Order Date
Submission Date
Kategori Kendala
Marketplace — dropdown: Shopee, Tiktok by Tokopedia, Zalora, Clone Shopee, Lazada, Blibli, Clone Tiktok by Tokopedia, Shopee 2 (IDF), KOL
Order No
Case Detail
Follow up Date
Case Status — dropdown: Open - Tinjauan, Open - Tunggu Pengembalian Barang, Open - Proses Klaim, Open - Tunggu Pembayaran Klaim, Closed - Claim paid, Closed - Klaim Ditolak, Closed - Delivered, Closed - Complete RTS, Closed - Hilang/Rusak, Empty Box Paid
Product Name
Nominal (Rp)
Claim Paid (Rp)
Prioritas — otomatis dari Nominal: P1 kalau di atas Rp 2.000.000, P2 kalau Rp 1.000.000–2.000.000, P3 kalau di bawah Rp 1.000.000
Payment Method — dropdown: COD, NON COD
status barang — dropdown: Dijual kembali, Live Display, PWS Jual sebagai Tester, Internal Keep, Rusak/Hilang, Decant, retur klaim ke PWS
Foto Produk (dari galeri atau kamera, bisa lebih dari 1 foto)
Fitur
Daftar laporan dengan tab SAAT INI (semua status Open) / SELESAI (semua status Closed) / RETUR (semua), urut terbaru dulu (Submission Date); kartu laporan menampilkan tanggal lengkap, nomor laporan, Nominal, dan status
Pencarian (nama produk / nomor laporan / Order No) dan filter (Case Status, Marketplace, status barang)
Detail, ubah, dan hapus laporan (hapus ikut menghapus file foto)
Ringkasan di beranda gaya kartu: total laporan, Open, Closed, plus kartu nominal (Total Nominal, Total Claim Paid, dan laporan hari ini)
Export Excel (.xlsx asli: sheet "Retur" + sheet "Info"), Export CSV (semua field), dan Export PDF (ringkasan + daftar laporan + foto pertama tiap laporan)
Import Excel (.xlsx/.csv): pemetaan kolom berdasarkan nama header, validasi per baris, dialog konfirmasi sebelum import
Download Template (.xlsx): header field + 1 baris contoh + sheet "Petunjuk", bisa diisi lalu di-import kembali
Mode gelap/terang dan halaman Pengaturan (tombol "i" di kanan atas): menu Data, versi APK, dan daftar hasil update
Sinkronisasi ke Google Sheets (satu arah, aplikasi ke Sheet): Pengaturan → Data → "Sinkronisasi ke Sheets". Data lokal tetap sumber kebenaran; foto tidak ikut ke Sheet (hanya jumlah foto yang terkirim)
Data tersimpan lokal di HP (SharedPreferences + salinan foto di direktori aplikasi), tetap ada setelah aplikasi ditutup — tanpa login, tanpa server
Sinkronisasi Google Sheets
Sinkronisasi memakai Google Apps Script yang di-deploy sebagai Web App (Execute as: Me, Who has access: Anyone). URL Web App diisi saat build lewat --dart-define=SHEETS_WEBAPP_URL=<url /exec>. Kalau belum dikonfigurasi, tombol sinkronisasi menampilkan pesan "belum dikonfigurasi" dan tidak mengirim apa pun.
Skrip dan skema kolom ada di docs/sheets-sync-apps-script.gs dan docs/sheets-sync-schema.md.
Riwayat versi
v1.0.0+11 — format baru: Marketplace, Order No, Case Status, Prioritas otomatis dari Nominal; Nominal dan Claim Paid jadi dua kolom terpisah
v1.0.0+10 — sinkronisasi ke Google Sheets aktif (URL Web App masuk ke APK)
v1.0.0+9 — kode sinkronisasi Sheets di aplikasi + chip versi dihapus dari header
v1.0.0+8 — halaman Pengaturan lewat tombol "i": mode gelap/terang, menu Data, versi + changelog
v1.0.0+7 — SafeArea: tombol "Simpan Retur" tidak lagi tertutup navigation bar
v1.0.0+6 — crash saat dibuka selesai (perbaikan package MainActivity)
v1.0.0+2 — header rapi (versi + pengguna), Export/Import Excel .xlsx, Download Template, tab SAAT INI/SELESAI/RETUR, kartu beranda + kartu nominal, hardening anti-crash
v1.0.0+1 — rilis awal: form laporan, foto produk, export CSV/PDF
Cara build lokal
Butuh Flutter 3.35.7 dan JDK 17.
source ~/.bashrc
export GRADLE_USER_HOME=~/workspace/gradle-home
export JAVA_TOOL_OPTIONS=-Djava.net.preferIPv4Stack=true

flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=SHEETS_WEBAPP_URL=<url /exec>
APK hasil build ada di build/app/outputs/flutter-apk/.
Signing release
Build release memakai keystore sendiri via android/key.properties. Keystore release dan file key.properties TIDAK disertakan di repo ini — buat keystore sendiri dan isi android/key.properties (file itu sudah di-.gitignore) sebelum build release.
Rilis
APK siap instal tersedia di halaman Releases repo ini.
