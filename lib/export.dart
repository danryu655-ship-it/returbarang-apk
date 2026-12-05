import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'retur.dart';
import 'excel_io.dart';

String _csvCell(String nilai) {
  if (nilai.contains(',') ||
      nilai.contains('"') ||
      nilai.contains('\n')) {
    return '"${nilai.replaceAll('"', '""')}"';
  }
  return nilai;
}

/// Export CSV ramah Excel — semua field format baru (16 kolom).
String buatCsv(List<Retur> items) {
  final StringBuffer out = StringBuffer();
  out.writeln(
      'Nomor,Order Date,Submission Date,Kategori Kendala,Marketplace,Order No,Case Detail,Follow up Date,Case Status,Product Name,Nominal (Rp),Claim Paid (Rp),Prioritas,Payment Method,status barang,Jumlah Foto');
  for (final Retur r in items) {
    out.writeln(<String>[
      _csvCell(r.nomor),
      _csvCell(formatTanggal(r.tanggalOrder)),
      _csvCell(formatTanggal(r.tanggalKasus)),
      _csvCell(r.kategoriKendala),
      _csvCell(r.channel),
      _csvCell(r.orderNo),
      _csvCell(r.detail),
      _csvCell(formatTanggal(r.followupDate)),
      _csvCell(r.status),
      _csvCell(r.namaProduk),
      r.nominalProduk.round().toString(),
      r.nominalClaim.round().toString(),
      _csvCell(r.prioritas),
      _csvCell(r.metodePembayaran),
      _csvCell(r.statusBarang),
      r.fotoPaths.length.toString(),
    ].join(','));
  }
  return out.toString();
}

/// Export PDF laporan retur barang — semua field + foto pertama
/// tiap laporan bila ada (foto yang gagal dibaca dilewati, PDF
/// tetap jadi). Foto dimuat dulu sebelum dokumen dibangun karena
/// builder PDF bersifat sinkron.
Future<List<int>> buatPdf(List<Retur> items,
    {String pengguna = 'Danryu'}) async {
  final RingkasanRetur ringkasan = RingkasanRetur(items);
  final Map<String, Uint8List?> fotoPertama = <String, Uint8List?>{};
  for (final Retur r in items) {
    if (r.fotoPaths.isNotEmpty) {
      try {
        fotoPertama[r.id] =
            await File(r.fotoPaths.first).readAsBytes();
      } catch (_) {
        fotoPertama[r.id] = null;
      }
    }
  }
  final pw.Document doc = pw.Document();
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (pw.Context context) => <pw.Widget>[
        pw.Text('Laporan Retur Barang',
            style: pw.TextStyle(
                fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text('Pengguna: $pengguna'),
        pw.Text('Tanggal export: ${formatTanggal(DateTime.now())}'),
        pw.SizedBox(height: 16),
        pw.Text('Ringkasan',
            style: pw.TextStyle(
                fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.Text('Total laporan: ${ringkasan.totalLaporan}'),
        pw.Text('Open: ${ringkasan.totalOpen}'),
        pw.Text('Closed: ${ringkasan.totalClosed}'),
        pw.Text(
            'Total Claim Paid: ${formatRupiah(ringkasan.totalNominalClaim)}'),
        pw.Text(
            'Total Nominal: ${formatRupiah(ringkasan.totalNominalProduk)}'),
        pw.SizedBox(height: 16),
        pw.Text('Daftar Laporan',
            style: pw.TextStyle(
                fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        if (items.isEmpty)
          pw.Text('Belum ada laporan retur.')
        else
          ...items.map((Retur r) => _blokPdf(r, fotoPertama[r.id])),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _blokPdf(Retur r, Uint8List? foto) {
  final List<pw.Widget> anak = <pw.Widget>[
    pw.Text('${r.nomor} - ${r.namaProduk}',
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
    pw.Text('Order Date: ${formatTanggal(r.tanggalOrder)}'),
    pw.Text('Submission Date: ${formatTanggal(r.tanggalKasus)}'),
    pw.Text('Kategori Kendala: ${r.kategoriKendala}'),
    pw.Text('Marketplace: ${r.channel}'),
    pw.Text('Order No: ${r.orderNo}'),
    pw.Text('Case Detail: ${r.detail}'),
    pw.Text('Follow up Date: ${formatTanggal(r.followupDate)}'),
    pw.Text('Case Status: ${r.status}'),
    pw.Text('Prioritas: ${r.prioritas}'),
    pw.Text('Nominal: ${formatRupiah(r.nominalProduk)}'),
    pw.Text('Claim Paid: ${formatRupiah(r.nominalClaim)}'),
    pw.Text('Payment Method: ${r.metodePembayaran}'),
    pw.Text('status barang: ${r.statusBarang}'),
  ];
  if (foto != null) {
    anak.add(pw.SizedBox(height: 6));
    anak.add(pw.Image(pw.MemoryImage(foto), width: 200));
  } else if (r.fotoPaths.isNotEmpty) {
    anak.add(pw.Text('Foto: ${r.fotoPaths.length} foto terlampir.'));
  }
  return pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 12),
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300)),
    child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start, children: anak),
  );
}

/// Simpan file ke folder dokumen lalu bagikan lewat share sheet.
Future<void> simpanDanBagikan(
    String namaFile, List<int> bytes, String mimeType) async {
  final Directory dir = await getApplicationDocumentsDirectory();
  final File file = File('${dir.path}/$namaFile');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(files: <XFile>[XFile(file.path, mimeType: mimeType)]),
  );
}

Future<void> exportCsv(List<Retur> items) async {
  final String stamp = DateTime.now()
      .toIso8601String()
      .substring(0, 10)
      .replaceAll('-', '');
  await simpanDanBagikan(
    'retur-barang-$stamp.csv',
    buatCsv(items).codeUnits,
    'text/csv',
  );
}

Future<void> exportPdf(List<Retur> items,
    {String pengguna = 'Danryu'}) async {
  final String stamp = DateTime.now()
      .toIso8601String()
      .substring(0, 10)
      .replaceAll('-', '');
  await simpanDanBagikan(
    'laporan-retur-barang-$stamp.pdf',
    await buatPdf(items, pengguna: pengguna),
    'application/pdf',
  );
}

/// Export Excel (.xlsx asli) — sheet "Retur" + sheet "Info".
Future<void> exportExcel(List<Retur> items,
    {String pengguna = 'Danryu'}) async {
  final String stamp = DateTime.now()
      .toIso8601String()
      .substring(0, 10)
      .replaceAll('-', '');
  await simpanDanBagikan(
    'retur-barang-$stamp.xlsx',
    buatExcel(items, pengguna: pengguna),
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );
}

/// Download template Excel (.xlsx) untuk diisi lalu di-import kembali.
Future<void> exportTemplateExcel() async {
  await simpanDanBagikan(
    'Template_Retur_Barang.xlsx',
    buatTemplateExcel(),
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  );
}
