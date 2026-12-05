import 'dart:convert';

import 'package:excel/excel.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retur_barang/excel_io.dart';
import 'package:retur_barang/export.dart';
import 'package:retur_barang/main.dart';
import 'package:retur_barang/retur.dart';
import 'package:retur_barang/sync/sheets_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

Retur _contohLaporan() => Retur(
  id: '1',
  nomor: 'RT-20261204-001',
  tanggalOrder: DateTime(2026, 12, 3),
  tanggalKasus: DateTime(2026, 12, 4),
  channel: 'Shopee',
  detail: 'Barang cacat, jahitan lepas.',
  followup: 'Sudah chat penjual.',
  status: 'Menunggu',
  namaProduk: 'Kemeja Batik',
  nominalProduk: 150000,
  nominalClaim: 120000,
  metodePembayaran: 'Transfer Bank',
  statusBarang: 'Belum Dikirim Balik',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('nomor laporan otomatis urut per hari (Tanggal Kasus)', () {
    final DateTime tgl = DateTime(2026, 12, 4);
    expect(nomorReturBerikutnya(<Retur>[], tgl), 'RT-20261204-001');
    expect(
      nomorReturBerikutnya(<Retur>[_contohLaporan()], tgl),
      'RT-20261204-002',
    );
    expect(
      nomorReturBerikutnya(<Retur>[_contohLaporan()], DateTime(2026, 12, 5)),
      'RT-20261205-001',
    );
  });

  test('ringkasan: total Nominal Claim dan Nominal Produk', () {
    final RingkasanRetur r = RingkasanRetur(<Retur>[
      _contohLaporan(),
      _contohLaporan(),
    ]);
    expect(r.totalLaporan, 2);
    expect(r.totalNominalClaim, 240000);
    expect(r.totalNominalProduk, 300000);
    expect(r.perStatus['Menunggu'], 2);
    expect(r.perChannel['Shopee'], 2);
    expect(formatRupiah(120000), 'Rp 120.000');
  });

  test('CSV export memuat semua field spesifikasi', () {
    final String csv = buatCsv(<Retur>[_contohLaporan()]);
    for (final String h in <String>[
      'Nomor Laporan',
      'Tanggal Order',
      'Tanggal Kasus',
      'Channel',
      'Detail',
      'Followup',
      'Status',
      'Nama Produk',
      'Nominal Produk (Rp)',
      'Nominal Claim (Rp)',
      'Metode Pembayaran',
      'Status Barang',
    ]) {
      expect(csv, contains(h));
    }
    expect(csv, contains('Kemeja Batik'));
    expect(csv, contains('RT-20261204-001'));
    expect(csv, contains('120000'));
  });

  test('PDF export menghasilkan file untuk 1 laporan', () async {
    final List<int> bytes = await buatPdf(<Retur>[_contohLaporan()]);
    expect(bytes.isNotEmpty, true);
    // Header file PDF.
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  testWidgets(
    'form tambah 1 laporan (12 field baru) dan ringkasan total Nominal Claim berubah',
    (WidgetTester tester) async {
      // Viewport tinggi supaya seluruh form (termasuk tombol Simpan di
      // bawah) ter-render sekaligus — ListView tidak membangun item
      // di luar layar.
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.pumpWidget(const ReturBarangApp());
      await tester.pumpAndSettle();

      expect(find.text('Laporan'), findsOneWidget);
      expect(find.text('Rp 0'), findsWidgets);

      await tester.tap(find.text('Tambah Retur'));
      await tester.pumpAndSettle();

      // Field wajib diisi; dropdown dan tanggal sudah punya nilai default.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Detail *'),
        'Barang cacat, jahitan lepas.',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama Produk *'),
        'Kemeja Batik',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nominal Produk (Rp) *'),
        '150000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nominal Claim (Rp) *'),
        '120000',
      );

      await tester.tap(find.text('Simpan Retur'));
      await tester.pumpAndSettle();

      // Kembali ke beranda: 1 laporan, total Nominal Claim Rp 120.000.
      expect(find.text('Shopee \u2022 Kemeja Batik'), findsOneWidget);
      expect(find.text('Rp 120.000'), findsWidgets);
      expect(find.text('1'), findsWidgets);
    },
  );

  test('Export Excel (.xlsx): header 12 field + sheet Info pengguna', () {
    final List<int> bytes = buatExcel(<Retur>[
      _contohLaporan(),
    ], pengguna: 'Danryu');
    expect(bytes.isNotEmpty, true);
    final Excel excel = Excel.decodeBytes(bytes);
    final Sheet? sheet = excel.tables['Retur'];
    expect(sheet, isNotNull);
    final List<String> header = sheet!.rows.first
        .map((Data? d) => (d?.value as TextCellValue?)?.value.text ?? '')
        .toList();
    expect(header, headerExcel);
    expect(sheet.rows.length, 2);
    expect(
      (sheet.rows[1][7]?.value as TextCellValue?)?.value.text,
      'Kemeja Batik',
    );
    final Sheet? info = excel.tables['Info'];
    expect(info, isNotNull);
    expect(
      info!.rows.any(
        (List<Data?> r) => r.any(
          (Data? d) =>
              (d?.value as TextCellValue?)?.value.text == 'Pengguna: Danryu',
        ),
      ),
      true,
    );
  });

  test('Round-trip Excel: export lalu import kembali jadi 1 laporan', () {
    final List<int> bytes = buatExcel(<Retur>[_contohLaporan()]);
    final HasilImport hasil = parseExcelImport(bytes, <Retur>[]);
    expect(hasil.valid.length, 1);
    expect(hasil.dilewati, 0);
    expect(hasil.valid.first.namaProduk, 'Kemeja Batik');
    expect(hasil.valid.first.nominalClaim, 120000);
    expect(hasil.valid.first.nomor, 'RT-20261204-001');
    // Nomor duplikat -> dibuatkan nomor baru otomatis.
    final HasilImport ulang = parseExcelImport(bytes, <Retur>[
      _contohLaporan(),
    ]);
    expect(ulang.valid.length, 1);
    expect(ulang.valid.first.nomor, 'RT-20261204-002');
  });

  test('Round-trip Template: template diisi contoh, bisa di-import', () {
    final List<int> bytes = buatTemplateExcel();
    final HasilImport hasil = parseExcelImport(bytes, <Retur>[]);
    expect(hasil.valid.length, 1);
    expect(hasil.dilewati, 0);
    expect(hasil.valid.first.namaProduk, 'Kemeja Batik (contoh)');
  });

  test('Import Excel: baris tidak valid dilewati, baris valid masuk', () {
    final Excel excel = Excel.createExcel();
    excel.rename('Sheet1', 'Retur');
    final Sheet sheet = excel['Retur'];
    sheet.appendRow(headerExcel.map((String h) => TextCellValue(h)).toList());
    // Baris tidak valid: tanpa nama produk.
    sheet.appendRow(<CellValue?>[
      TextCellValue('RT-20261204-001'),
      DateCellValue.fromDateTime(DateTime(2026, 12, 4)),
      DateCellValue.fromDateTime(DateTime(2026, 12, 4)),
      TextCellValue('Shopee'),
      TextCellValue('x'),
      TextCellValue(''),
      TextCellValue('Menunggu'),
      TextCellValue(''),
      IntCellValue(1000),
      IntCellValue(1000),
      TextCellValue('COD'),
      TextCellValue('Baik'),
      IntCellValue(0),
    ]);
    // Baris valid.
    sheet.appendRow(<CellValue?>[
      TextCellValue('RT-20261204-009'),
      DateCellValue.fromDateTime(DateTime(2026, 12, 4)),
      DateCellValue.fromDateTime(DateTime(2026, 12, 4)),
      TextCellValue('Tokopedia'),
      TextCellValue('Rusak saat kirim.'),
      TextCellValue(''),
      TextCellValue('Diproses'),
      TextCellValue('Tas Kulit'),
      IntCellValue(200000),
      IntCellValue(180000),
      TextCellValue('QRIS'),
      TextCellValue('Rusak'),
      IntCellValue(0),
    ]);
    final HasilImport hasil = parseExcelImport(excel.save()!, <Retur>[]);
    expect(hasil.valid.length, 1);
    expect(hasil.dilewati, 1);
    expect(hasil.valid.first.namaProduk, 'Tas Kulit');
  });

  test('Round-trip CSV: export lalu import kembali jadi 1 laporan', () {
    final String csv = buatCsv(<Retur>[_contohLaporan()]);
    final HasilImport hasil = parseCsvImport(csv, <Retur>[]);
    expect(hasil.valid.length, 1);
    expect(hasil.dilewati, 0);
    expect(hasil.valid.first.namaProduk, 'Kemeja Batik');
  });

  testWidgets(
    'header beranda: nama pengguna saja (tanpa chip versi), aksi di halaman Pengaturan',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => modeTema.value = ThemeMode.light);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await tester.pumpWidget(const ReturBarangApp());
      await tester.pumpAndSettle();

      // Chip versi dihapus dari header (versi hanya di Pengaturan).
      expect(find.text('v1.0.0+2'), findsNothing);
      expect(find.text('Danryu'), findsOneWidget);
      // Aksi export/import tidak lagi tampil di header — pindah ke
      // halaman Pengaturan (tombol gir di AppBar).
      expect(find.text('Download PDF'), findsNothing);
      expect(find.text('Export Excel'), findsNothing);
      expect(find.text('Import Excel'), findsNothing);
      expect(find.text('Download Template'), findsNothing);
      expect(find.byIcon(Icons.settings), findsOneWidget);

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();

      // Halaman Pengaturan: mode gelap, menu Data, versi + changelog.
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Mode Gelap'), findsOneWidget);
      expect(find.text('Download PDF'), findsOneWidget);
      expect(find.text('Export Excel'), findsOneWidget);
      expect(find.text('Import Excel'), findsOneWidget);
      expect(find.text('Download Template'), findsOneWidget);
      expect(find.text('Export CSV'), findsOneWidget);
      expect(find.text('Sinkronisasi ke Sheets'), findsOneWidget);
      expect(
        find.text('Belum pernah disinkronkan'),
        findsOneWidget,
      );
      expect(find.text('Versi v1.0.0+2'), findsOneWidget);
      expect(find.text('Yang baru'), findsOneWidget);

      // Toggle mode gelap: tersimpan + mengubah mode tema aplikasi.
      expect(modeTema.value, ThemeMode.light);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(modeTema.value, ThemeMode.dark);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('tema_gelap'), isTrue);
    },
  );

  testWidgets('tab SAAT INI / SELESAI / RETUR memfilter + format kartu', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final Retur a = _contohLaporan();
    final Retur b = _contohLaporan().copyWith(
      id: '2',
      nomor: 'RT-20261203-001',
      tanggalOrder: DateTime(2026, 12, 2),
      tanggalKasus: DateTime(2026, 12, 3),
      channel: 'Tokopedia',
      status: 'Disetujui',
      namaProduk: 'Tas Kulit',
      nominalClaim: 75000,
      statusBarang: 'Diterima Penjual',
    );
    final Retur c = _contohLaporan().copyWith(
      id: '3',
      nomor: 'RT-20261202-001',
      tanggalOrder: DateTime(2026, 12, 1),
      tanggalKasus: DateTime(2026, 12, 2),
      channel: 'Lazada',
      status: 'Ditolak',
      namaProduk: 'Sepatu Lari',
      nominalClaim: 50000,
      statusBarang: 'Rusak',
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'retur_barang_list_v1': jsonEncode(<Map<String, dynamic>>[
        a.toJson(),
        b.toJson(),
        c.toJson(),
      ]),
    });
    await tester.pumpWidget(const ReturBarangApp());
    await tester.pumpAndSettle();

    // Placeholder pencarian + tab default RETUR (semua laporan).
    expect(find.text('Cari produk atau invoice'), findsOneWidget);
    expect(find.text('Shopee \u2022 Kemeja Batik'), findsOneWidget);
    expect(find.text('Tokopedia \u2022 Tas Kulit'), findsOneWidget);
    expect(find.text('Lazada \u2022 Sepatu Lari'), findsOneWidget);

    // Format kartu: tanggal panjang, nomor tebal, nominal, status tampil.
    expect(find.text('4 Desember 2026'), findsOneWidget);
    expect(find.text('RT-20261204-001'), findsOneWidget);
    expect(find.text('Rp 120.000'), findsOneWidget);
    expect(find.text('Pengembalian Barang'), findsOneWidget);
    expect(find.text('Disetujui'), findsNWidgets(2));
    // 'Ditolak': kartu biru + baris Per Status + status kartu laporan.
    expect(find.text('Ditolak'), findsNWidgets(3));

    // Tab SAAT INI: hanya Menunggu (+ Diproses).
    await tester.tap(find.text('SAAT INI'));
    await tester.pumpAndSettle();
    expect(find.text('Shopee \u2022 Kemeja Batik'), findsOneWidget);
    expect(find.text('Tokopedia \u2022 Tas Kulit'), findsNothing);
    expect(find.text('Lazada \u2022 Sepatu Lari'), findsNothing);

    // Tab SELESAI: hanya Disetujui (+ Selesai / Refund Selesai).
    await tester.tap(find.text('SELESAI'));
    await tester.pumpAndSettle();
    expect(find.text('Shopee \u2022 Kemeja Batik'), findsNothing);
    expect(find.text('Tokopedia \u2022 Tas Kulit'), findsOneWidget);
    expect(find.text('Lazada \u2022 Sepatu Lari'), findsNothing);

    // Tab RETUR: semua kembali tampil.
    await tester.tap(find.text('RETUR'));
    await tester.pumpAndSettle();
    expect(find.text('Shopee \u2022 Kemeja Batik'), findsOneWidget);
    expect(find.text('Tokopedia \u2022 Tas Kulit'), findsOneWidget);
    expect(find.text('Lazada \u2022 Sepatu Lari'), findsOneWidget);
  });

  testWidgets('kartu beranda myne + nominal menampilkan angka benar', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // Tanggal relatif terhadap hari ini (bukan hardcode), supaya tes
    // tetap hijau di hari lain: laporan "a" adalah laporan hari ini.
    final DateTime hariIni = DateTime.now();
    final DateTime kemarin = hariIni.subtract(const Duration(days: 1));
    final DateTime lusa = hariIni.subtract(const Duration(days: 2));
    final Retur a = _contohLaporan().copyWith(
      tanggalOrder: kemarin,
      tanggalKasus: hariIni,
    );
    final Retur b = _contohLaporan().copyWith(
      id: '2',
      nomor: 'RT-20261203-001',
      tanggalOrder: lusa,
      tanggalKasus: kemarin,
      channel: 'Tokopedia',
      status: 'Disetujui',
      namaProduk: 'Tas Kulit',
      nominalClaim: 75000,
      statusBarang: 'Diterima Penjual',
    );
    final Retur c = _contohLaporan().copyWith(
      id: '3',
      nomor: 'RT-20261202-001',
      tanggalOrder: lusa,
      tanggalKasus: lusa,
      channel: 'Lazada',
      status: 'Ditolak',
      namaProduk: 'Sepatu Lari',
      nominalClaim: 50000,
      statusBarang: 'Rusak',
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'retur_barang_list_v1': jsonEncode(<Map<String, dynamic>>[
        a.toJson(),
        b.toJson(),
        c.toJson(),
      ]),
    });
    await tester.pumpWidget(const ReturBarangApp());
    await tester.pumpAndSettle();

    // Kartu biru myne: label + angka (3 laporan, 1 Menunggu,
    // 0 Diproses, 0 Selesai, 1 Ditolak).
    expect(find.text('Laporan'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(2));
    expect(find.text('0'), findsNWidgets(2));

    // Kartu nominal: Claim 120.000 + 75.000 + 50.000 = Rp 245.000;
    // Produk 150.000 x 3 = Rp 450.000; hari ini:
    // Rp 120.000 (1 laporan).
    expect(find.text('Total Nominal Claim'), findsOneWidget);
    expect(find.text('Rp 245.000'), findsWidgets);
    expect(find.text('Total Nominal Produk'), findsOneWidget);
    expect(find.text('Rp 450.000'), findsOneWidget);
    expect(find.text('Hari ini: Rp 120.000 (1 laporan)'), findsOneWidget);
  });

  test('sinkronisasi Sheets: payload memuat 1 tab Retur + kolom skema',
      () {
    final Map<String, dynamic> payload = SheetsSync.buildPayload(
      semua: <Retur>[_contohLaporan()],
      pengguna: 'Danryu',
      version: 'v1.0.0+9',
    );
    expect(payload['type'], 'backup');
    expect(payload['app'], 'ReturBarang');
    expect(payload['version'], 'v1.0.0+9');
    expect(payload['pengguna'], 'Danryu');
    final Map<String, dynamic> tabs =
        payload['tabs'] as Map<String, dynamic>;
    expect(tabs.keys.toList(), <String>['Retur']);
    final List<dynamic> baris = tabs['Retur'] as List<dynamic>;
    expect(baris.length, 1);
    final Map<String, dynamic> row = baris.first as Map<String, dynamic>;
    // Kolom persis skema docs/sheets-sync-schema.md (urutan dijaga).
    expect(row.keys.toList(), SheetsSync.kolomRetur);
    expect(row['nomor'], 'RT-20261204-001');
    expect(row['id'], '1');
    expect(row['tanggal_order'], '2026-12-03T00:00:00.000');
    expect(row['tanggal_kasus'], '2026-12-04T00:00:00.000');
    expect(row['channel'], 'Shopee');
    expect(row['status'], 'Menunggu');
    expect(row['nama_produk'], 'Kemeja Batik');
    expect(row['nominal_produk'], 150000);
    expect(row['nominal_claim'], 120000);
    // Foto TIDAK dikirim — hanya jumlahnya.
    expect(row.containsKey('fotoPaths'), false);
    expect(row['jumlah_foto'], 0);
  });

  test('sinkronisasi Sheets: tanpa URL tampil belum dikonfigurasi', () async {
    expect(SheetsSync.isConfigured, false);
    final SheetsSyncResult hasil = await SheetsSync.backup(
      SheetsSync.buildPayload(
        semua: <Retur>[_contohLaporan()],
        pengguna: 'Danryu',
        version: 'v1.0.0+9',
      ),
    );
    expect(hasil.ok, false);
    expect(hasil.isNotConfigured, true);
  });
}
