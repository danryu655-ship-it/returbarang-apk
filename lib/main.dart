import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'excel_io.dart';
import 'export.dart';
import 'foto.dart';
import 'retur.dart';
import 'store.dart';
import 'sync/sheets_sync.dart';

/// Error tak tertangani terakhir — bila terisi, aplikasi menampilkan
/// layar error ramah (bukan crash mentah ke Android).
final ValueNotifier<String?> kesalahanFatal = ValueNotifier<String?>(null);

/// Kunci SharedPreferences untuk pilihan mode gelap.
const String keyTemaGelap = 'tema_gelap';

/// Mode tema aplikasi — diubah dari halaman Pengaturan dan tersimpan
/// di SharedPreferences; dimuat sebelum runApp di main().
final ValueNotifier<ThemeMode> modeTema = ValueNotifier<ThemeMode>(
  ThemeMode.light,
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  modeTema.value = (prefs.getBool(keyTemaGelap) ?? false)
      ? ThemeMode.dark
      : ThemeMode.light;
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    kesalahanFatal.value = details.exceptionAsString();
  };
  runZonedGuarded(() => runApp(const ReturBarangApp()), (
    Object error,
    StackTrace stack,
  ) {
    kesalahanFatal.value = error.toString();
  });
}

/// Menangkap error fatal dan menampilkan layar ramah dengan tombol
/// "Muat ulang", supaya aplikasi tidak langsung tertutup oleh Android.
class _PenangkapError extends StatelessWidget {
  const _PenangkapError({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: kesalahanFatal,
      builder: (BuildContext context, String? pesan, Widget? _) {
        if (pesan == null) {
          return child;
        }
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  const Text(
                    'Terjadi kesalahan',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Aplikasi menemui masalah: $pesan\n'
                    'Coba tutup dan buka lagi. Data laporan yang sudah '
                    'tersimpan tidak ikut terhapus.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => kesalahanFatal.value = null,
                    child: const Text('Muat ulang'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ReturBarangApp extends StatelessWidget {
  const ReturBarangApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: modeTema,
      builder: (BuildContext context, ThemeMode mode, Widget? _) {
        return MaterialApp(
          title: 'Retur Barang',
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: Colors.teal,
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          themeMode: mode,
          builder: (BuildContext context, Widget? child) =>
              _PenangkapError(child: child ?? const SizedBox.shrink()),
          home: const BerandaPage(),
        );
      },
    );
  }
}

Color warnaStatus(String status) {
  if (status == 'Closed - Claim paid' || status == 'Empty Box Paid') {
    return Colors.green;
  }
  if (status == 'Closed - Klaim Ditolak' ||
      status == 'Closed - Hilang/Rusak') {
    return Colors.red;
  }
  if (status == 'Open - Proses Klaim') {
    return Colors.blue;
  }
  if (status == 'Closed - Delivered' ||
      status == 'Closed - Complete RTS') {
    return Colors.teal;
  }
  return Colors.orange;
}

/// Status yang tampil di kartu daftar = Case Status apa adanya.
String statusTampil(Retur r) => r.status;

Color warnaStatusTampil(Retur r) => warnaStatus(r.status);

/// Beranda: ringkasan + daftar laporan + pencarian + filter + export.
class BerandaPage extends StatefulWidget {
  const BerandaPage({super.key});

  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> {
  final ReturStore _store = ReturStore();
  bool _memuat = true;
  String _cari = '';
  String _filterStatus = 'Semua';
  String _filterChannel = 'Semua';
  String _filterStatusBarang = 'Semua';
  String _tab = 'RETUR';
  bool _tampilkanFilter = false;
  String _versi = 'v1.0.0+11';
  String _pengguna = ReturStore.namaPenggunaDefault;

  @override
  void initState() {
    super.initState();
    _muatUlang();
    _muatInfoAplikasi();
  }

  Future<void> _muatInfoAplikasi() async {
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) {
        final String v = info.buildNumber.isEmpty
            ? 'v${info.version}'
            : 'v${info.version}+${info.buildNumber}';
        if (mounted) {
          setState(() => _versi = v);
        }
      }
    } catch (_) {
      // Diuji di widget test / platform tanpa plugin: pakai fallback.
    }
  }

  Future<void> _muatUlang() async {
    final bool rusak = await _store.muat();
    if (!mounted) {
      return;
    }
    setState(() {
      _memuat = false;
      _pengguna = _store.pengguna;
    });
    if (rusak) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data lama rusak, dimulai dari kosong.')),
      );
    }
  }

  /// Tab daftar: SAAT INI = semua status Open,
  /// SELESAI = semua status Closed, RETUR = semua laporan.
  bool _cocokTab(Retur r) {
    switch (_tab) {
      case 'SAAT INI':
        return r.status.startsWith('Open');
      case 'SELESAI':
        return r.status.startsWith('Closed') ||
            r.status == 'Empty Box Paid';
      case 'RETUR':
      default:
        return true;
    }
  }

  List<Retur> get _tersaring {
    final String q = _cari.trim().toLowerCase();
    return _store.semua.where((Retur r) {
      if (!_cocokTab(r)) {
        return false;
      }
      if (_filterStatus != 'Semua' && r.status != _filterStatus) {
        return false;
      }
      if (_filterChannel != 'Semua' && r.channel != _filterChannel) {
        return false;
      }
      if (_filterStatusBarang != 'Semua' &&
          r.statusBarang != _filterStatusBarang) {
        return false;
      }
      if (q.isEmpty) {
        return true;
      }
      return r.namaProduk.toLowerCase().contains(q) ||
          r.nomor.toLowerCase().contains(q) ||
          r.orderNo.toLowerCase().contains(q) ||
          r.channel.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _bukaForm([Retur? lama]) async {
    final bool? berubah = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) =>
            FormReturPage(store: _store, lama: lama),
      ),
    );
    if (berubah == true) {
      await _muatUlang();
    }
  }

  Future<void> _jalankanAksi(
    Future<void> Function() aksi,
    String sukses,
  ) async {
    try {
      await aksi();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(sukses)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    }
  }

  Future<void> _exportPdf() => _jalankanAksi(
    () => exportPdf(_store.semua, pengguna: _pengguna),
    'PDF laporan berhasil dibuat.',
  );

  Future<void> _exportExcel() => _jalankanAksi(
    () => exportExcel(_store.semua, pengguna: _pengguna),
    'File Excel berhasil dibuat.',
  );

  Future<void> _exportCsv() =>
      _jalankanAksi(() => exportCsv(_store.semua), 'CSV berhasil dibuat.');

  Future<void> _exportTemplate() =>
      _jalankanAksi(exportTemplateExcel, 'Template Excel berhasil dibuat.');

  /// Sinkronisasi ke Google Sheets: kirim seluruh laporan. Mengembalikan
  /// hasil; pemanggil (halaman Pengaturan) yang menampilkan SnackBar.
  /// Bila berhasil, simpan waktu sinkronisasi terakhir.
  Future<SheetsSyncResult> _sinkronisasiSheets() async {
    final SheetsSyncResult hasil = await SheetsSync.backup(
      SheetsSync.buildPayload(
        semua: _store.semua,
        pengguna: _pengguna,
        version: _versi,
      ),
    );
    if (hasil.ok) {
      try {
        final SharedPreferences prefs =
            await SharedPreferences.getInstance();
        await prefs.setString(
          keySheetsTerakhir,
          DateTime.now().toIso8601String(),
        );
      } catch (_) {
        // Waktu terakhir tidak tersimpan — sinkronisasi tetap sukses.
      }
    }
    return hasil;
  }

  /// Import Excel/CSV: pilih file -> parse -> konfirmasi -> import.
  /// Tidak pernah import diam-diam tanpa konfirmasi.
  Future<void> _importExcel() async {
    try {
      final FilePickerResult? hasil = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['xlsx', 'csv'],
      );
      if (hasil == null || hasil.files.single.path == null) {
        return;
      }
      final String path = hasil.files.single.path!;
      final HasilImport parsed;
      if (path.toLowerCase().endsWith('.csv')) {
        parsed = parseCsvImport(await File(path).readAsString(), _store.semua);
      } else {
        parsed = parseExcelImport(await File(path).readAsBytes(), _store.semua);
      }
      if (!mounted) {
        return;
      }
      if (parsed.valid.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Tidak ada baris valid untuk di-import '
              '(${parsed.dilewati} baris dilewati).',
            ),
          ),
        );
        return;
      }
      final bool? lanjut = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const Text('Import Excel?'),
          content: Text(
            '${parsed.valid.length} baris valid akan ditambahkan '
            'sebagai laporan baru.\n'
            '${parsed.dilewati} baris dilewati (tidak valid).\n'
            'Lanjut import?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Import'),
            ),
          ],
        ),
      );
      if (lanjut != true) {
        return;
      }
      await _store.tambahBanyak(parsed.valid);
      await _muatUlang();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Berhasil import ${parsed.valid.length} laporan.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Import gagal: $e')));
      }
    }
  }

  Future<void> _ubahPengguna() async {
    final TextEditingController kontrol = TextEditingController(
      text: _pengguna,
    );
    final String? baru = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Nama Pengguna'),
        content: TextField(
          controller: kontrol,
          decoration: const InputDecoration(
            labelText: 'Nama pengguna',
            border: OutlineInputBorder(),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(kontrol.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (baru != null && baru.isNotEmpty) {
      await _store.simpanPengguna(baru);
      if (mounted) {
        setState(() => _pengguna = _store.pengguna);
      }
    }
  }

  Future<void> _bukaPengaturan() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => HalamanPengaturan(
          versi: _versi,
          onDownloadPdf: _exportPdf,
          onExportExcel: _exportExcel,
          onImportExcel: _importExcel,
          onDownloadTemplate: _exportTemplate,
          onExportCsv: _exportCsv,
          onSinkronisasiSheets: _sinkronisasiSheets,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final RingkasanRetur ringkasan = RingkasanRetur(_store.semua);
    final List<Retur> daftar = _tersaring;
    final List<String> channelFilter = <String>[
      'Semua',
      ...ReturOptions.channel,
      ...ringkasan.perChannel.keys.where(
        (String c) => !ReturOptions.channel.contains(c),
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Retur Barang'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Pengaturan',
            onPressed: _bukaPengaturan,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _bukaForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Retur'),
      ),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: RefreshIndicator(
                onRefresh: _muatUlang,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    // Header: logo + judul + versi + pengguna.
                    Card(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.asset(
                                    'assets/logo.png',
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (
                                          BuildContext context,
                                          Object e,
                                          StackTrace? stack,
                                        ) => const SizedBox(
                                          width: 56,
                                          height: 56,
                                          child: Icon(
                                            Icons.inventory_2,
                                            size: 40,
                                          ),
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      const Text(
                                        'Retur Barang',
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: <Widget>[
                                          ActionChip(
                                            avatar: const Icon(
                                              Icons.person,
                                              size: 16,
                                            ),
                                            label: Text(_pengguna),
                                            tooltip:
                                                'Ketuk untuk ubah nama pengguna',
                                            onPressed: _ubahPengguna,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Kartu ringkasan gaya myne: grid biru muda.
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.15,
                      children: <Widget>[
                        _KartuBiru(
                          ikon: Icons.inventory_2,
                          angka: '${ringkasan.totalLaporan}',
                          label: 'Laporan',
                        ),
                        _KartuBiru(
                          ikon: Icons.schedule,
                          angka: '${ringkasan.totalOpen}',
                          label: 'Open',
                        ),
                        _KartuBiru(
                          ikon: Icons.check_circle,
                          angka: '${ringkasan.totalClosed}',
                          label: 'Closed',
                        ),
                        _KartuBiru(
                          ikon: Icons.priority_high,
                          angka: '${ringkasan.totalP1}',
                          label: 'P1',
                        ),
                        _KartuBiru(
                          ikon: Icons.today,
                          angka: '${ringkasan.jumlahHariIni}',
                          label: 'Hari Ini',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Kartu nominal: angka besar dan jelas (menggabungkan
                    // kartu ungu lebar "Total Nominal Claim" ke sini,
                    // supaya tidak ada dua kartu dengan isi yang sama).
                    _KartuNominal(
                      ringkasan: ringkasan,
                      onTap: () => setState(() => _tab = 'RETUR'),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Per Case Status',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...ringkasan.perStatus.entries.map(
                      (MapEntry<String, int> e) => _BarisRingkasan(
                        label: e.key,
                        nilai: '${e.value} laporan',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Per Marketplace',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (ringkasan.perMarketplace.isEmpty)
                      const Text('Belum ada laporan.')
                    else
                      ...ringkasan.perMarketplace.entries.map(
                        (MapEntry<String, int> e) => _BarisRingkasan(
                          label: e.key,
                          nilai: '${e.value} laporan',
                        ),
                      ),
                    const SizedBox(height: 16),
                    // Tab daftar (gaya referensi "Daftar Belanja").
                    Row(
                      children: <Widget>[
                        for (final String tab in <String>[
                          'SAAT INI',
                          'SELESAI',
                          'RETUR',
                        ])
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() => _tab = tab),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: _tab == tab
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.primary
                                          : Colors.grey.shade300,
                                      width: _tab == tab ? 3 : 1,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  tab,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: _tab == tab
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: _tab == tab
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: InputDecoration(
                        labelText: 'Cari produk atau invoice',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: Icon(
                            Icons.filter_list,
                            color:
                                _tampilkanFilter ||
                                    _filterStatus != 'Semua' ||
                                    _filterChannel != 'Semua' ||
                                    _filterStatusBarang != 'Semua'
                                ? Theme.of(context).colorScheme.primary
                                : null,
                          ),
                          tooltip: 'Filter',
                          onPressed: () => setState(
                            () => _tampilkanFilter = !_tampilkanFilter,
                          ),
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (String v) => setState(() => _cari = v),
                    ),
                    if (_tampilkanFilter) ...<Widget>[
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _filterStatus,
                              decoration: const InputDecoration(
                                labelText: 'Case Status',
                                border: OutlineInputBorder(),
                              ),
                              items: <String>['Semua', ...ReturOptions.status]
                                  .map(
                                    (String s) => DropdownMenuItem<String>(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (String? v) =>
                                  setState(() => _filterStatus = v ?? 'Semua'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _filterChannel,
                              decoration: const InputDecoration(
                                labelText: 'Marketplace',
                                border: OutlineInputBorder(),
                              ),
                              items: channelFilter
                                  .map(
                                    (String s) => DropdownMenuItem<String>(
                                      value: s,
                                      child: Text(s),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (String? v) =>
                                  setState(() => _filterChannel = v ?? 'Semua'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: _filterStatusBarang,
                        decoration: const InputDecoration(
                          labelText: 'Status Barang',
                          border: OutlineInputBorder(),
                        ),
                        items: <String>['Semua', ...ReturOptions.statusBarang]
                            .map(
                              (String s) => DropdownMenuItem<String>(
                                value: s,
                                child: Text(s),
                              ),
                            )
                            .toList(),
                        onChanged: (String? v) =>
                            setState(() => _filterStatusBarang = v ?? 'Semua'),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (daftar.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Center(child: Text('Belum ada laporan retur.')),
                      )
                    else
                      ...daftar.map(
                        (Retur r) => Card(
                          child: InkWell(
                            onTap: () async {
                              final bool? berubah = await Navigator.of(context)
                                  .push<bool>(
                                    MaterialPageRoute<bool>(
                                      builder: (BuildContext context) =>
                                          DetailReturPage(
                                            store: _store,
                                            retur: r,
                                          ),
                                    ),
                                  );
                              if (berubah == true) {
                                await _muatUlang();
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  _ThumbnailFoto(
                                    path: r.fotoPaths.isEmpty
                                        ? null
                                        : r.fotoPaths.first,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          formatTanggalPanjang(r.tanggalKasus),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          r.nomor,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${r.channel} \u2022 ${r.namaProduk}',
                                          style: TextStyle(
                                            color: Colors.grey.shade700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: <Widget>[
                                      Text(
                                        formatRupiah(r.nominalClaim),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        statusTampil(r),
                                        style: TextStyle(
                                          color: warnaStatusTampil(r),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Halaman Pengaturan: mode tampilan (gelap/terang), menu Data
/// (Download PDF, Export Excel, Import Excel, Download Template,
/// Export CSV, Sinkronisasi ke Sheets), serta versi aplikasi +
/// daftar "Yang baru".
/// Aksi Data memakai handler dari _BerandaPageState yang diteruskan
/// sebagai callback — logika export/import/sinkronisasi tetap di sana.
/// Stateful karena menampilkan waktu sinkronisasi Sheets terakhir.
class HalamanPengaturan extends StatefulWidget {
  const HalamanPengaturan({
    super.key,
    required this.versi,
    required this.onDownloadPdf,
    required this.onExportExcel,
    required this.onImportExcel,
    required this.onDownloadTemplate,
    required this.onExportCsv,
    required this.onSinkronisasiSheets,
  });

  final String versi;
  final VoidCallback onDownloadPdf;
  final VoidCallback onExportExcel;
  final VoidCallback onImportExcel;
  final VoidCallback onDownloadTemplate;
  final VoidCallback onExportCsv;

  /// Menjalankan sinkronisasi ke Sheets; mengembalikan hasilnya
  /// untuk ditampilkan di halaman ini.
  final Future<SheetsSyncResult> Function() onSinkronisasiSheets;

  @override
  State<HalamanPengaturan> createState() => _HalamanPengaturanState();
}

class _HalamanPengaturanState extends State<HalamanPengaturan> {
  DateTime? _sheetsTerakhir;
  bool _menyinkron = false;

  @override
  void initState() {
    super.initState();
    _muatSheetsTerakhir();
  }

  Future<void> _muatSheetsTerakhir() async {
    try {
      final SharedPreferences prefs =
          await SharedPreferences.getInstance();
      final String? raw = prefs.getString(keySheetsTerakhir);
      final DateTime? waktu = raw == null ? null : DateTime.tryParse(raw);
      if (mounted) {
        setState(() => _sheetsTerakhir = waktu);
      }
    } catch (_) {
      // Tampilan "Belum pernah" tetap dipakai.
    }
  }

  String _teksSheetsTerakhir() {
    final DateTime? waktu = _sheetsTerakhir;
    if (waktu == null) {
      return 'Belum pernah disinkronkan';
    }
    return 'Terakhir: ${formatTanggal(waktu)} '
        '${waktu.hour.toString().padLeft(2, '0')}:'
        '${waktu.minute.toString().padLeft(2, '0')}';
  }

  /// Jalankan sinkronisasi tanpa menutup halaman Pengaturan, supaya
  /// hasil + waktu terakhir langsung terlihat di sini.
  Future<void> _sinkronkan() async {
    if (_menyinkron) {
      return;
    }
    setState(() => _menyinkron = true);
    final SheetsSyncResult hasil =
        await widget.onSinkronisasiSheets();
    await _muatSheetsTerakhir();
    if (!mounted) {
      return;
    }
    setState(() => _menyinkron = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hasil.ok ? hasil.message : 'Gagal: ${hasil.message}',
        ),
      ),
    );
  }

  Future<void> _setModeGelap(bool gelap) async {
    modeTema.value = gelap ? ThemeMode.dark : ThemeMode.light;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyTemaGelap, gelap);
  }

  Widget _aksiData({
    required BuildContext context,
    required IconData ikon,
    required String label,
    required VoidCallback aksi,
  }) {
    return ListTile(
      leading: Icon(ikon),
      title: Text(label),
      onTap: () {
        Navigator.of(context).pop();
        aksi();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const Text(
              'Mode Tampilan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            ValueListenableBuilder<ThemeMode>(
              valueListenable: modeTema,
              builder: (BuildContext context, ThemeMode mode, Widget? _) {
                return SwitchListTile(
                  title: const Text('Mode Gelap'),
                  subtitle: const Text('Tema gelap untuk seluruh aplikasi'),
                  value: mode == ThemeMode.dark,
                  onChanged: _setModeGelap,
                );
              },
            ),
            const Divider(),
            const Text(
              'Data',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            _aksiData(
              context: context,
              ikon: Icons.picture_as_pdf,
              label: 'Download PDF',
              aksi: widget.onDownloadPdf,
            ),
            _aksiData(
              context: context,
              ikon: Icons.table_chart,
              label: 'Export Excel',
              aksi: widget.onExportExcel,
            ),
            _aksiData(
              context: context,
              ikon: Icons.file_upload,
              label: 'Import Excel',
              aksi: widget.onImportExcel,
            ),
            _aksiData(
              context: context,
              ikon: Icons.download,
              label: 'Download Template',
              aksi: widget.onDownloadTemplate,
            ),
            _aksiData(
              context: context,
              ikon: Icons.description,
              label: 'Export CSV',
              aksi: widget.onExportCsv,
            ),
            ListTile(
              leading: const Icon(Icons.cloud_upload),
              title: const Text('Sinkronisasi ke Sheets'),
              subtitle: Text(_teksSheetsTerakhir()),
              trailing: _menyinkron
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              onTap: _menyinkron ? null : _sinkronkan,
            ),
            const Divider(),
            Text(
              'Versi ${widget.versi}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Yang baru',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text('• v1.0.0+6 — perbaikan crash saat dibuka.'),
            const Text(
              '• v1.0.0+7 — tombol Simpan tidak lagi tertutup '
              'navigation bar.',
            ),
            const Text(
              '• v1.0.0+8 — halaman Pengaturan, mode gelap/terang, '
              'menu Data.',
            ),
            const Text(
              '• v1.0.0+9 — sinkronisasi Google Sheets.',
            ),
            const Text(
              '• v1.0.0+10 — sinkronisasi ke Google Sheets aktif.',
            ),
            const Text(
              '• v1.0.0+11 — format baru: Marketplace, Order No, '
              'Case Status, Prioritas otomatis dari Nominal; Nominal '
              'dan Claim Paid jadi dua kolom terpisah; sync Sheets '
              '16 kolom.',
            ),
          ],
        ),
      ),
    );
  }
}

class _ThumbnailFoto extends StatelessWidget {
  const _ThumbnailFoto({this.path});

  final String? path;

  @override
  Widget build(BuildContext context) {
    if (path == null) {
      return const SizedBox(
        width: 56,
        height: 56,
        child: Icon(Icons.image_not_supported),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.file(
        File(path!),
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object e, StackTrace? stack) =>
            const SizedBox(
              width: 56,
              height: 56,
              child: Icon(Icons.broken_image),
            ),
      ),
    );
  }
}

/// Kartu ringkasan kecil gaya myne: biru muda, ikon di kiri atas,
/// angka besar di kanan atas, label kecil di bawah.
class _KartuBiru extends StatelessWidget {
  const _KartuBiru({
    required this.ikon,
    required this.angka,
    required this.label,
  });

  final IconData ikon;
  final String angka;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFD9ECFB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(ikon, size: 22),
              const Spacer(),
              Text(
                angka,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(label, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}

/// Kartu nominal: Total Nominal Claim (angka paling besar/tebal),
/// Total Nominal Produk, dan claim hari ini. Ketuk kartu untuk
/// pindah ke tab RETUR (daftar laporan).
class _KartuNominal extends StatelessWidget {
  const _KartuNominal({required this.ringkasan, required this.onTap});

  final RingkasanRetur ringkasan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFEAF4FD),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Row(
                children: <Widget>[
                  Icon(Icons.account_balance_wallet),
                  SizedBox(width: 8),
                  Text(
                    'Nominal',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text('Total Claim Paid'),
              Text(
                formatRupiah(ringkasan.totalNominalClaim),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text('Total Nominal'),
              Text(
                formatRupiah(ringkasan.totalNominalProduk),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Divider(),
              Text(
                'Hari ini: ${formatRupiah(ringkasan.claimHariIni)} '
                '(${ringkasan.jumlahHariIni} laporan)',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarisRingkasan extends StatelessWidget {
  const _BarisRingkasan({required this.label, required this.nilai});

  final String label;
  final String nilai;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label),
          Text(nilai, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

/// Form tambah / ubah retur — format baru v+11, urutan spesifikasi user:
/// 1 Order Date, 2 Submission Date, 3 Kategori Kendala, 4 Marketplace,
/// 5 Order No, 6 Case Detail, 7 Follow up Date, 8 Case Status,
/// 9 Product Name, 10 Nominal, 11 Claim Paid, 12 Prioritas (otomatis),
/// 13 Payment Method, 14 status barang, 15 Foto Produk.
class FormReturPage extends StatefulWidget {
  const FormReturPage({super.key, required this.store, this.lama});

  final ReturStore store;
  final Retur? lama;

  @override
  State<FormReturPage> createState() => _FormReturPageState();
}

class _FormReturPageState extends State<FormReturPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _kategoriKendala;
  late final TextEditingController _orderNo;
  late final TextEditingController _detail;
  late final TextEditingController _namaProduk;
  late final TextEditingController _nominalProduk;
  late final TextEditingController _nominalClaim;
  late DateTime _tanggalOrder;
  late DateTime _tanggalKasus;
  late DateTime _followupDate;
  late String _channel;
  late String _status;
  late String _metodePembayaran;
  late String _statusBarang;
  late String _nomor;
  late List<String> _fotoPaths;

  @override
  void initState() {
    super.initState();
    final Retur? lama = widget.lama;
    _tanggalOrder = lama?.tanggalOrder ?? DateTime.now();
    _tanggalKasus = lama?.tanggalKasus ?? DateTime.now();
    _followupDate = lama?.followupDate ?? _tanggalKasus;
    _channel = lama != null && ReturOptions.channel.contains(lama.channel)
        ? lama.channel
        : 'Shopee';
    _status = lama != null && ReturOptions.status.contains(lama.status)
        ? lama.status
        : 'Open - Tinjauan';
    _metodePembayaran =
        lama != null &&
                ReturOptions.metodePembayaran.contains(lama.metodePembayaran)
            ? lama.metodePembayaran
            : 'NON COD';
    _statusBarang =
        lama != null && ReturOptions.statusBarang.contains(lama.statusBarang)
            ? lama.statusBarang
            : 'Internal Keep';
    _nomor =
        lama?.nomor ?? nomorReturBerikutnya(widget.store.semua, _tanggalKasus);
    _kategoriKendala =
        TextEditingController(text: lama?.kategoriKendala ?? '');
    _orderNo = TextEditingController(text: lama?.orderNo ?? '');
    _detail = TextEditingController(text: lama?.detail ?? '');
    _namaProduk = TextEditingController(text: lama?.namaProduk ?? '');
    _nominalProduk = TextEditingController(
      text: lama == null ? '' : lama.nominalProduk.round().toString(),
    );
    _nominalClaim = TextEditingController(
      text: lama == null ? '' : lama.nominalClaim.round().toString(),
    );
    _fotoPaths = List<String>.of(lama?.fotoPaths ?? <String>[]);
  }

  @override
  void dispose() {
    _kategoriKendala.dispose();
    _orderNo.dispose();
    _detail.dispose();
    _namaProduk.dispose();
    _nominalProduk.dispose();
    _nominalClaim.dispose();
    super.dispose();
  }

  /// Prioritas saat ini, dihitung live dari isi field Nominal.
  String get _prioritasSekarang {
    final double? n =
        double.tryParse(_nominalProduk.text.replaceAll(',', '.'));
    return Retur.hitungPrioritas(n ?? 0);
  }

  Future<void> _pilihTanggal(String jenis) async {
    final DateTime awal = switch (jenis) {
      'order' => _tanggalOrder,
      'followup' => _followupDate,
      _ => _tanggalKasus,
    };
    final DateTime? dipilih = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (dipilih != null) {
      setState(() {
        switch (jenis) {
          case 'order':
            _tanggalOrder = dipilih;
          case 'followup':
            _followupDate = dipilih;
          default:
            _tanggalKasus = dipilih;
            if (widget.lama == null) {
              _nomor =
                  nomorReturBerikutnya(widget.store.semua, _tanggalKasus);
            }
        }
      });
    }
  }

  Future<void> _tambahFoto(bool kamera) async {
    final String? path = kamera
        ? await FotoHelper.ambilDariKamera()
        : await FotoHelper.ambilDariGaleri();
    if (path != null && mounted) {
      setState(() => _fotoPaths.add(path));
    }
  }

  Future<void> _hapusFoto(int index) async {
    final String path = _fotoPaths[index];
    setState(() => _fotoPaths.removeAt(index));
    await FotoHelper.hapusFile(path);
  }

  String? _validasiNominal(String? v) {
    if (v == null || v.trim().isEmpty) {
      return 'Nominal wajib diisi';
    }
    final double? n = double.tryParse(v.replaceAll(',', '.'));
    if (n == null || n < 0) {
      return 'Nominal harus angka >= 0';
    }
    return null;
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final Retur retur = Retur(
      id: widget.lama?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      nomor: _nomor,
      tanggalOrder: _tanggalOrder,
      tanggalKasus: _tanggalKasus,
      kategoriKendala: _kategoriKendala.text.trim(),
      channel: _channel,
      orderNo: _orderNo.text.trim(),
      detail: _detail.text.trim(),
      followupDate: _followupDate,
      followup: widget.lama?.followup ?? '',
      status: _status,
      namaProduk: _namaProduk.text.trim(),
      nominalProduk: double.parse(_nominalProduk.text.replaceAll(',', '.')),
      nominalClaim: double.parse(_nominalClaim.text.replaceAll(',', '.')),
      metodePembayaran: _metodePembayaran,
      statusBarang: _statusBarang,
      fotoPaths: List<String>.of(_fotoPaths),
    );
    if (widget.lama == null) {
      await widget.store.tambah(retur);
    } else {
      await widget.store.ubah(retur);
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool edit = widget.lama != null;
    return Scaffold(
      appBar: AppBar(title: Text(edit ? 'Ubah Retur' : 'Tambah Retur')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text(
                'Nomor laporan: $_nomor',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              // 1. Order Date
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Order Date *'),
                subtitle: Text(formatTanggal(_tanggalOrder)),
                trailing: const Icon(Icons.calendar_today),
                onTap: () => _pilihTanggal('order'),
              ),
              // 2. Submission Date
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Submission Date *'),
                subtitle: Text(formatTanggal(_tanggalKasus)),
                trailing: const Icon(Icons.calendar_today),
                onTap: () => _pilihTanggal('submission'),
              ),
              // 3. Kategori Kendala
              TextFormField(
                controller: _kategoriKendala,
                decoration: const InputDecoration(
                  labelText: 'Kategori Kendala',
                  hintText: 'Contoh: barang cacat, salah kirim',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              // 4. Marketplace
              DropdownButtonFormField<String>(
                initialValue: _channel,
                decoration: const InputDecoration(
                  labelText: 'Marketplace *',
                  border: OutlineInputBorder(),
                ),
                items: ReturOptions.channel
                    .map(
                      (String s) =>
                          DropdownMenuItem<String>(value: s, child: Text(s)),
                    )
                    .toList(),
                onChanged: (String? v) =>
                    setState(() => _channel = v ?? 'Shopee'),
              ),
              const SizedBox(height: 12),
              // 5. Order No
              TextFormField(
                controller: _orderNo,
                decoration: const InputDecoration(
                  labelText: 'Order No',
                  hintText: 'Nomor order marketplace',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              // 6. Case Detail
              TextFormField(
                controller: _detail,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Case Detail *',
                  hintText: 'Rincian kasus retur',
                  border: OutlineInputBorder(),
                ),
                validator: (String? v) => (v == null || v.trim().isEmpty)
                    ? 'Case Detail wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              // 7. Follow up Date
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Follow up Date'),
                subtitle: Text(formatTanggal(_followupDate)),
                trailing: const Icon(Icons.calendar_today),
                onTap: () => _pilihTanggal('followup'),
              ),
              // 8. Case Status
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Case Status *',
                  border: OutlineInputBorder(),
                ),
                items: ReturOptions.status
                    .map(
                      (String s) =>
                          DropdownMenuItem<String>(value: s, child: Text(s)),
                    )
                    .toList(),
                onChanged: (String? v) =>
                    setState(() => _status = v ?? 'Open - Tinjauan'),
              ),
              const SizedBox(height: 12),
              // 9. Product Name
              TextFormField(
                controller: _namaProduk,
                decoration: const InputDecoration(
                  labelText: 'Product Name *',
                  border: OutlineInputBorder(),
                ),
                validator: (String? v) => (v == null || v.trim().isEmpty)
                    ? 'Product Name wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              // 10. Nominal
              TextFormField(
                controller: _nominalProduk,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nominal (Rp) *',
                  border: OutlineInputBorder(),
                ),
                validator: _validasiNominal,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              // 11. Claim Paid
              TextFormField(
                controller: _nominalClaim,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Claim Paid (Rp) *',
                  border: OutlineInputBorder(),
                ),
                validator: _validasiNominal,
              ),
              const SizedBox(height: 12),
              // 12. Prioritas — otomatis dari Nominal, hanya tampil.
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Prioritas (otomatis)'),
                subtitle: Text(
                  _prioritasSekarang,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              // 13. Payment Method
              DropdownButtonFormField<String>(
                initialValue: _metodePembayaran,
                decoration: const InputDecoration(
                  labelText: 'Payment Method *',
                  border: OutlineInputBorder(),
                ),
                items: ReturOptions.metodePembayaran
                    .map(
                      (String s) =>
                          DropdownMenuItem<String>(value: s, child: Text(s)),
                    )
                    .toList(),
                onChanged: (String? v) =>
                    setState(() => _metodePembayaran = v ?? 'NON COD'),
              ),
              const SizedBox(height: 12),
              // 14. status barang
              DropdownButtonFormField<String>(
                initialValue: _statusBarang,
                decoration: const InputDecoration(
                  labelText: 'status barang *',
                  border: OutlineInputBorder(),
                ),
                items: ReturOptions.statusBarang
                    .map(
                      (String s) =>
                          DropdownMenuItem<String>(value: s, child: Text(s)),
                    )
                    .toList(),
                onChanged: (String? v) =>
                    setState(() => _statusBarang = v ?? 'Internal Keep'),
              ),
              const SizedBox(height: 12),
              // 15. Foto Produk
              const Text(
                'Foto Produk',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (_fotoPaths.isEmpty)
                const Text(
                  'Belum ada foto. Foto tersimpan di HP dan tetap tampil setelah aplikasi ditutup.',
                ),
              if (_fotoPaths.isNotEmpty)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: _fotoPaths.length,
                  itemBuilder: (BuildContext context, int i) => Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(_fotoPaths[i]),
                          fit: BoxFit.cover,
                          errorBuilder:
                              (
                                BuildContext context,
                                Object e,
                                StackTrace? stack,
                              ) => const Icon(Icons.broken_image),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          tooltip: 'Hapus foto',
                          onPressed: () => _hapusFoto(i),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _tambahFoto(false),
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Galeri'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _tambahFoto(true),
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Kamera'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _simpan,
                child: Text(edit ? 'Simpan Perubahan' : 'Simpan Retur'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Detail laporan: lihat semua field + foto, ubah, hapus
/// (dengan konfirmasi; file foto ikut dihapus).
class DetailReturPage extends StatefulWidget {
  const DetailReturPage({super.key, required this.store, required this.retur});

  final ReturStore store;
  final Retur retur;

  @override
  State<DetailReturPage> createState() => _DetailReturPageState();
}

class _DetailReturPageState extends State<DetailReturPage> {
  late Retur _retur;

  @override
  void initState() {
    super.initState();
    _retur = widget.retur;
  }

  Future<void> _hapus() async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus laporan retur?'),
        content: Text(
          'Laporan ${_retur.nomor} (${_retur.namaProduk}) akan dihapus.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin == true) {
      for (final String path in _retur.fotoPaths) {
        await FotoHelper.hapusFile(path);
      }
      await widget.store.hapus(_retur.id);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    }
  }

  Widget _baris(String label, String nilai) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(width: 150, child: Text(label)),
        Expanded(
          child: Text(
            nilai,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_retur.nomor),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Hapus',
            onPressed: _hapus,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final NavigatorState navigator = Navigator.of(context);
          final bool? berubah = await navigator.push<bool>(
            MaterialPageRoute<bool>(
              builder: (BuildContext context) =>
                  FormReturPage(store: widget.store, lama: _retur),
            ),
          );
          if (berubah == true) {
            await widget.store.muat();
            if (mounted) {
              setState(() {
                _retur = widget.store.semua.firstWhere(
                  (Retur r) => r.id == _retur.id,
                  orElse: () => _retur,
                );
              });
              navigator.pop(true);
            }
          }
        },
        icon: const Icon(Icons.edit),
        label: const Text('Ubah'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _baris('Nomor', _retur.nomor),
            _baris('Order Date', formatTanggal(_retur.tanggalOrder)),
            _baris(
              'Submission Date',
              formatTanggal(_retur.tanggalKasus),
            ),
            _baris(
              'Kategori Kendala',
              _retur.kategoriKendala.isEmpty ? '-' : _retur.kategoriKendala,
            ),
            _baris('Marketplace', _retur.channel),
            _baris('Order No', _retur.orderNo.isEmpty ? '-' : _retur.orderNo),
            _baris('Case Detail', _retur.detail),
            _baris('Follow up Date', formatTanggal(_retur.followupDate)),
            _baris('Case Status', _retur.status),
            _baris('Product Name', _retur.namaProduk),
            _baris('Nominal', formatRupiah(_retur.nominalProduk)),
            _baris('Claim Paid', formatRupiah(_retur.nominalClaim)),
            _baris('Prioritas', _retur.prioritas),
            _baris('Payment Method', _retur.metodePembayaran),
            _baris('status barang', _retur.statusBarang),
            const SizedBox(height: 8),
            const Text(
              'Foto Produk',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_retur.fotoPaths.isEmpty)
              const Text('Tidak ada foto.')
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: _retur.fotoPaths.length,
                itemBuilder: (BuildContext context, int i) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    File(_retur.fotoPaths[i]),
                    fit: BoxFit.cover,
                    errorBuilder:
                        (BuildContext context, Object e, StackTrace? stack) =>
                            const Icon(Icons.broken_image),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
