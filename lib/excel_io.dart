import 'package:excel/excel.dart';

import 'retur.dart';

/// Header kolom Excel/CSV — format baru v+11, SAMA PERSIS dengan
/// header tab "Template Baru" di Sheet (16 kolom). Dipakai export,
/// template, DAN import (import memetakan kolom berdasarkan NAMA
/// header, bukan urutan — header lama v+10 tetap diterima sebagai
/// alias, lihat [_aliasHeader]).
const List<String> headerExcel = <String>[
  'Nomor',
  'Order Date',
  'Submission Date',
  'Kategori Kendala',
  'Marketplace',
  'Order No',
  'Case Detail',
  'Follow up Date',
  'Case Status',
  'Product Name',
  'Nominal (Rp)',
  'Claim Paid (Rp)',
  'Prioritas',
  'Payment Method',
  'status barang',
  'Jumlah Foto',
];

String _tanggalIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

List<CellValue?> _barisData(Retur r) => <CellValue?>[
      TextCellValue(r.nomor),
      DateCellValue.fromDateTime(r.tanggalOrder),
      DateCellValue.fromDateTime(r.tanggalKasus),
      TextCellValue(r.kategoriKendala),
      TextCellValue(r.channel),
      TextCellValue(r.orderNo),
      TextCellValue(r.detail),
      DateCellValue.fromDateTime(r.followupDate),
      TextCellValue(r.status),
      TextCellValue(r.namaProduk),
      IntCellValue(r.nominalProduk.round()),
      IntCellValue(r.nominalClaim.round()),
      TextCellValue(r.prioritas),
      TextCellValue(r.metodePembayaran),
      TextCellValue(r.statusBarang),
      IntCellValue(r.fotoPaths.length),
    ];

void _tulisHeader(Sheet sheet) {
  sheet.appendRow(
      headerExcel.map((String h) => TextCellValue(h)).toList());
  for (var i = 0; i < headerExcel.length; i++) {
    sheet
        .cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0))
        .cellStyle = CellStyle(bold: true);
  }
}

/// Export .xlsx ASLI: sheet "Retur" (header + data) + sheet "Info"
/// (pengguna, tanggal export, ringkasan).
List<int> buatExcel(List<Retur> items, {String pengguna = 'Danryu'}) {
  final Excel excel = Excel.createExcel();
  excel.rename('Sheet1', 'Retur');
  final Sheet sheet = excel['Retur'];
  _tulisHeader(sheet);
  for (final Retur r in items) {
    sheet.appendRow(_barisData(r));
  }
  final RingkasanRetur ringkasan = RingkasanRetur(items);
  final Sheet info = excel['Info'];
  info.appendRow(<CellValue?>[
    TextCellValue('Laporan Retur Barang'),
  ]);
  info.appendRow(<CellValue?>[
    TextCellValue('Pengguna: $pengguna'),
  ]);
  info.appendRow(<CellValue?>[
    TextCellValue('Tanggal export: ${_tanggalIso(DateTime.now())}'),
  ]);
  info.appendRow(<CellValue?>[
    TextCellValue('Total laporan: ${ringkasan.totalLaporan}'),
  ]);
  info.appendRow(<CellValue?>[
    TextCellValue(
        'Total Claim Paid: ${formatRupiah(ringkasan.totalNominalClaim)}'),
  ]);
  info.appendRow(<CellValue?>[
    TextCellValue(
        'Total Nominal: ${formatRupiah(ringkasan.totalNominalProduk)}'),
  ]);
  return excel.save() ?? excel.encode() ?? <int>[];
}

/// Template .xlsx: sheet "Retur" (header + 1 baris contoh) +
/// sheet "Petunjuk" (cara isi + format tanggal/nominal).
List<int> buatTemplateExcel() {
  final Excel excel = Excel.createExcel();
  excel.rename('Sheet1', 'Retur');
  final Sheet sheet = excel['Retur'];
  _tulisHeader(sheet);
  final DateTime hariIni = DateTime.now();
  sheet.appendRow(<CellValue?>[
    TextCellValue('RT-20261204-001'),
    DateCellValue.fromDateTime(hariIni),
    DateCellValue.fromDateTime(hariIni),
    TextCellValue('Contoh: barang cacat'),
    TextCellValue('Shopee'),
    TextCellValue('SPX123456789 (contoh)'),
    TextCellValue('Contoh: barang cacat, jahitan lepas.'),
    DateCellValue.fromDateTime(hariIni),
    TextCellValue('Open - Tinjauan'),
    TextCellValue('Kemeja Batik (contoh)'),
    IntCellValue(1500000),
    IntCellValue(1200000),
    TextCellValue('P2'),
    TextCellValue('NON COD'),
    TextCellValue('Internal Keep'),
    IntCellValue(0),
  ]);
  final Sheet petunjuk = excel['Petunjuk'];
  for (final String baris in <String>[
    'Cara mengisi Template Retur Barang:',
    '1. Isi baris di bawah header pada sheet "Retur". Jangan ubah teks header.',
    '2. Tanggal ditulis YYYY-MM-DD, contoh: 2026-12-04.',
    '3. Nominal dan Claim Paid ditulis angka saja tanpa "Rp" dan tanpa titik, contoh: 1500000.',
    '4. Prioritas OTOMATIS dari Nominal (P1 > 2.000.000, P2 1.000.000-2.000.000, P3 < 1.000.000) — boleh dikosongkan, dihitung saat import.',
    '5. Marketplace: Shopee, Tiktok by Tokopedia, Zalora, Clone Shopee, Lazada, Blibli, Clone Tiktok by Tokopedia, Shopee 2 (IDF), KOL.',
    '6. Case Status: Open - Tinjauan, Open - Tunggu Pengembalian Barang, Open - Proses Klaim, Open - Tunggu Pembayaran Klaim, Closed - Claim paid, Closed - Klaim Ditolak, Closed - Delivered, Closed - Complete RTS, Closed - Hilang/Rusak, Empty Box Paid.',
    '7. Payment Method: COD, NON COD.',
    '8. status barang: Dijual kembali, Live Display, PWS Jual sebagai Tester, Internal Keep, Rusak/Hilang, Decant, retur klaim ke PWS.',
    '9. Kolom "Nomor" boleh dikosongkan — nomor dibuat otomatis saat import. Bila diisi dan sudah ada, dibuatkan nomor baru.',
    '10. Kolom "Jumlah Foto" hanya info — foto tidak ikut ter-import.',
    '11. Simpan file, lalu di aplikasi pilih Import Excel dan pilih file ini.',
  ]) {
    petunjuk.appendRow(
        <CellValue?>[TextCellValue(baris)]);
  }
  return excel.save() ?? excel.encode() ?? <int>[];
}

// ---------- Import ----------

/// Hasil parsing import: laporan valid + jumlah baris dilewati.
class HasilImport {
  HasilImport({required this.valid, required this.dilewati});

  final List<Retur> valid;
  final int dilewati;
}

String _teksSel(Data? sel) {
  final CellValue? v = sel?.value;
  if (v == null) {
    return '';
  }
  if (v is TextCellValue) {
    return v.value.text ?? '';
  }
  if (v is DateCellValue) {
    return _tanggalIso(v.asDateTimeLocal());
  }
  if (v is IntCellValue) {
    return v.value.toString();
  }
  if (v is DoubleCellValue) {
    return v.value.toString();
  }
  if (v is BoolCellValue) {
    return v.value.toString();
  }
  return v.toString();
}

const Map<String, int> _bulanIndo = <String, int>{
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'mei': 5,
  'jun': 6,
  'jul': 7,
  'agu': 8,
  'sep': 9,
  'okt': 10,
  'nov': 11,
  'des': 12,
};

DateTime? parseTanggal(Object? nilai) {
  if (nilai == null) {
    return null;
  }
  if (nilai is DateTime) {
    return nilai;
  }
  if (nilai is DateCellValue) {
    return nilai.asDateTimeLocal();
  }
  if (nilai is num) {
    // Nomor seri tanggal Excel (hari sejak 1899-12-30).
    final int serial = nilai.round();
    if (serial > 20000 && serial < 80000) {
      return DateTime(1899, 12, 30).add(Duration(days: serial));
    }
    return null;
  }
  final String s = nilai.toString().trim();
  if (s.isEmpty) {
    return null;
  }
  final DateTime? iso = DateTime.tryParse(s);
  if (iso != null) {
    return iso;
  }
  final List<String> pisah = s.split(RegExp(r'[/\-.]'));
  if (pisah.length == 3) {
    final int? d = int.tryParse(pisah[0]);
    final int? m = int.tryParse(pisah[1]);
    final int? y = int.tryParse(pisah[2]);
    if (d != null && m != null && y != null && y > 1900 && y < 2200) {
      return DateTime(y, m, d);
    }
  }
  // "04 Des 2026"
  final List<String> kata = s.split(RegExp(r'\s+'));
  if (kata.length == 3) {
    final int? d = int.tryParse(kata[0]);
    final int? m = _bulanIndo[kata[1].toLowerCase()];
    final int? y = int.tryParse(kata[2]);
    if (d != null && m != null && y != null) {
      return DateTime(y, m, d);
    }
  }
  return null;
}

double? parseNominal(Object? nilai) {
  if (nilai == null) {
    return 0;
  }
  if (nilai is num) {
    return nilai.toDouble();
  }
  final String s = nilai
      .toString()
      .replaceAll(RegExp(r'[Rr]p'), '')
      .replaceAll('.', '')
      .replaceAll(' ', '')
      .replaceAll(',', '.')
      .trim();
  if (s.isEmpty) {
    return 0;
  }
  return double.tryParse(s);
}

String _normalisasiHeader(String h) => h
    .toLowerCase()
    .replaceAll('(rp)', '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Alias header lama v+10 -> nama kunci baru (setelah dinormalisasi).
String _aliasHeader(String h) {
  switch (h) {
    case 'nomor laporan':
      return 'nomor';
    case 'tanggal order':
      return 'order date';
    case 'tanggal kasus':
      return 'submission date';
    case 'channel':
      return 'marketplace';
    case 'detail':
      return 'case detail';
    case 'status':
      return 'case status';
    case 'nama produk':
      return 'product name';
    case 'nominal produk':
      return 'nominal';
    case 'nominal claim':
      return 'claim paid';
    case 'metode pembayaran':
      return 'payment method';
    case 'status barang':
      return 'status barang';
    default:
      return h;
  }
}

/// Ambil nilai dari baris dengan beberapa kemungkinan kunci.
Object? _ambil(Map<String, Object?> baris, List<String> kunci) {
  for (final String k in kunci) {
    if (baris.containsKey(k)) {
      return baris[k];
    }
  }
  return null;
}

/// Petakan baris mentah (nama header -> nilai) menjadi Retur.
/// Mengembalikan null bila baris tidak valid (dan alasannya diabaikan
/// pemanggil — baris dihitung sebagai dilewati).
Retur? _returDariBaris(
  Map<String, Object?> baris,
  Set<String> nomorYangAda,
  List<Retur> yangAda,
  List<Retur> validSejauhIni,
  int indeksUnik,
) {
  final String namaProduk =
      (_ambil(baris, <String>['product name']) ?? '').toString().trim();
  if (namaProduk.isEmpty) {
    return null;
  }
  final DateTime? tanggalOrder =
      parseTanggal(_ambil(baris, <String>['order date']));
  final DateTime? tanggalKasus =
      parseTanggal(_ambil(baris, <String>['submission date']));
  if (tanggalOrder == null || tanggalKasus == null) {
    return null;
  }
  final double? nominalProduk =
      parseNominal(_ambil(baris, <String>['nominal']));
  final double? nominalClaim =
      parseNominal(_ambil(baris, <String>['claim paid']));
  if (nominalProduk == null ||
      nominalClaim == null ||
      nominalProduk < 0 ||
      nominalClaim < 0) {
    return null;
  }
  String nomor = (_ambil(baris, <String>['nomor']) ?? '').toString().trim();
  final List<Retur> semua = <Retur>[...yangAda, ...validSejauhIni];
  if (nomor.isEmpty || nomorYangAda.contains(nomor)) {
    nomor = nomorReturBerikutnya(semua, tanggalKasus);
  }
  final DateTime followupDate =
      parseTanggal(_ambil(baris, <String>['follow up date'])) ?? tanggalKasus;
  final String channel =
      (_ambil(baris, <String>['marketplace']) ?? '').toString().trim();
  final String status =
      (_ambil(baris, <String>['case status']) ?? '').toString().trim();
  final String metode =
      (_ambil(baris, <String>['payment method']) ?? '').toString().trim();
  final String statusBarang =
      (_ambil(baris, <String>['status barang']) ?? '').toString().trim();
  return Retur(
    id: '${DateTime.now().millisecondsSinceEpoch}-$indeksUnik',
    nomor: nomor,
    tanggalOrder: tanggalOrder,
    tanggalKasus: tanggalKasus,
    kategoriKendala:
        (_ambil(baris, <String>['kategori kendala']) ?? '')
            .toString()
            .trim(),
    channel: channel.isEmpty
        ? 'Shopee'
        : ReturOptions.normalisasiMarketplace(channel),
    orderNo:
        (_ambil(baris, <String>['order no']) ?? '').toString().trim(),
    detail:
        (_ambil(baris, <String>['case detail']) ?? '').toString().trim(),
    followupDate: followupDate,
    followup:
        (_ambil(baris, <String>['followup']) ?? '').toString().trim(),
    status: status.isEmpty
        ? 'Open - Tinjauan'
        : ReturOptions.normalisasiStatus(status),
    namaProduk: namaProduk,
    nominalProduk: nominalProduk,
    nominalClaim: nominalClaim,
    metodePembayaran:
        metode.isEmpty ? 'NON COD' : ReturOptions.normalisasiMetode(metode),
    statusBarang: statusBarang.isEmpty
        ? 'Internal Keep'
        : ReturOptions.normalisasiStatusBarang(statusBarang),
  );
}

HasilImport parseExcelImport(List<int> bytes, List<Retur> yangAda) {
  final Excel excel;
  try {
    excel = Excel.decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('File bukan Excel (.xlsx) yang valid.');
  }
  Sheet? sheet = excel.tables['Retur'];
  sheet ??= excel.tables.values.firstWhere(
    (Sheet s) => s.rows.any((List<Data?> baris) => baris.any(
        (Data? sel) =>
            _aliasHeader(_normalisasiHeader(_teksSel(sel))) ==
                'product name')),
    orElse: () => excel.tables.values.first,
  );
  // Cari baris header (baris yang memuat "Product Name").
  var indeksHeader = -1;
  for (var i = 0; i < sheet.rows.length; i++) {
    if (sheet.rows[i].any((Data? sel) =>
        _aliasHeader(_normalisasiHeader(_teksSel(sel))) ==
            'product name')) {
      indeksHeader = i;
      break;
    }
  }
  if (indeksHeader < 0) {
    throw const FormatException(
        'Header tidak ditemukan — pakai Template Retur Barang.');
  }
  final Map<String, int> kolom = <String, int>{};
  for (var c = 0; c < sheet.rows[indeksHeader].length; c++) {
    final String h =
        _aliasHeader(_normalisasiHeader(_teksSel(sheet.rows[indeksHeader][c])));
    if (h.isNotEmpty) {
      kolom[h] = c;
    }
  }
  final Set<String> nomorYangAda =
      yangAda.map((Retur r) => r.nomor).toSet();
  final List<Retur> valid = <Retur>[];
  var dilewati = 0;
  for (var i = indeksHeader + 1; i < sheet.rows.length; i++) {
    final List<Data?> baris = sheet.rows[i];
    if (baris.every((Data? sel) => _teksSel(sel).trim().isEmpty)) {
      continue;
    }
    final Map<String, Object?> nilai = <String, Object?>{};
    for (final MapEntry<String, int> e in kolom.entries) {
      final Data? sel =
          e.value < baris.length ? baris[e.value] : null;
      final CellValue? v = sel?.value;
      if (v is DateCellValue) {
        nilai[e.key] = v.asDateTimeLocal();
      } else if (v is IntCellValue) {
        nilai[e.key] = v.value;
      } else if (v is DoubleCellValue) {
        nilai[e.key] = v.value;
      } else {
        nilai[e.key] = _teksSel(sel);
      }
    }
    final Retur? r = _returDariBaris(
        nilai, nomorYangAda, yangAda, valid, i);
    if (r == null) {
      dilewati++;
    } else {
      valid.add(r);
      nomorYangAda.add(r.nomor);
    }
  }
  return HasilImport(valid: valid, dilewati: dilewati);
}

List<String> _pecahBarisCsv(String baris) {
  final List<String> hasil = <String>[];
  final StringBuffer kini = StringBuffer();
  var dalamKutip = false;
  for (var i = 0; i < baris.length; i++) {
    final String c = baris[i];
    if (c == '"') {
      if (dalamKutip && i + 1 < baris.length && baris[i + 1] == '"') {
        kini.write('"');
        i++;
      } else {
        dalamKutip = !dalamKutip;
      }
    } else if (c == ',' && !dalamKutip) {
      hasil.add(kini.toString());
      kini.clear();
    } else {
      kini.write(c);
    }
  }
  hasil.add(kini.toString());
  return hasil;
}

/// Import CSV (format yang sama dengan export CSV aplikasi).
HasilImport parseCsvImport(String teks, List<Retur> yangAda) {
  final List<String> barisTeks =
      teks.split(RegExp(r'\r?\n')).where((String b) => b.trim().isNotEmpty).toList();
  if (barisTeks.isEmpty) {
    throw const FormatException('File CSV kosong.');
  }
  final List<String> header =
      _pecahBarisCsv(barisTeks.first).map((String h) => _aliasHeader(_normalisasiHeader(h))).toList();
  if (!header.contains('product name')) {
    throw const FormatException(
        'Header tidak ditemukan — pakai Template Retur Barang.');
  }
  final Set<String> nomorYangAda =
      yangAda.map((Retur r) => r.nomor).toSet();
  final List<Retur> valid = <Retur>[];
  var dilewati = 0;
  for (var i = 1; i < barisTeks.length; i++) {
    final List<String> sel = _pecahBarisCsv(barisTeks[i]);
    if (sel.every((String s) => s.trim().isEmpty)) {
      continue;
    }
    final Map<String, Object?> nilai = <String, Object?>{};
    for (var c = 0; c < header.length && c < sel.length; c++) {
      nilai[header[c]] = sel[c];
    }
    final Retur? r =
        _returDariBaris(nilai, nomorYangAda, yangAda, valid, i);
    if (r == null) {
      dilewati++;
    } else {
      valid.add(r);
      nomorYangAda.add(r.nomor);
    }
  }
  return HasilImport(valid: valid, dilewati: dilewati);
}
