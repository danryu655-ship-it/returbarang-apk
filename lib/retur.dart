/// Model satu laporan retur barang — format baru v1.0.0+11 (16 kolom).
///
/// Urutan kolom (sama persis dengan tab "Template Baru" di Sheet):
/// Nomor, Order Date, Submission Date, Kategori Kendala, Marketplace,
/// Order No, Case Detail, Follow up Date, Case Status, Product Name,
/// Nominal, Claim Paid, Prioritas (otomatis), Payment Method,
/// status barang, Jumlah Foto.
///
/// Nama field internal dipertahankan dari v+10 (tanggalKasus =
/// Submission Date, channel = Marketplace, nominalProduk = Nominal,
/// nominalClaim = Claim Paid) supaya data lama yang tersimpan di HP
/// tetap bisa dibaca. Nilai lama yang tidak ada di daftar baru
/// dinormalisasi di [ReturOptions] (lihat di bawah).
class Retur {
  Retur({
    required this.id,
    required this.nomor,
    required this.tanggalOrder,
    required this.tanggalKasus,
    this.kategoriKendala = '',
    required this.channel,
    this.orderNo = '',
    required this.detail,
    DateTime? followupDate,
    this.followup = '',
    required this.status,
    required this.namaProduk,
    required this.nominalProduk,
    required this.nominalClaim,
    required this.metodePembayaran,
    required this.statusBarang,
    this.fotoPaths = const <String>[],
  }) : followupDate = followupDate ?? tanggalKasus;

  final String id;
  final String nomor;

  /// Order Date.
  final DateTime tanggalOrder;

  /// Submission Date (dipakai untuk nomor otomatis + urutan terbaru).
  final DateTime tanggalKasus;

  /// Kategori Kendala (teks bebas).
  final String kategoriKendala;

  /// Marketplace (dulu: channel).
  final String channel;

  /// Order No.
  final String orderNo;

  /// Case Detail.
  final String detail;

  /// Follow up Date.
  final DateTime followupDate;

  /// Catatan followup teks dari format lama — dipertahankan di JSON
  /// supaya data lama tidak hilang, tapi tidak lagi ditampilkan di
  /// form/export/sync (digantikan Follow up Date).
  final String followup;

  /// Case Status.
  final String status;
  final String namaProduk;

  /// Nominal (Rp) — dipakai untuk menghitung Prioritas.
  final double nominalProduk;

  /// Claim Paid (Rp) — kolom terpisah dari Nominal.
  final double nominalClaim;
  final String metodePembayaran;
  final String statusBarang;
  final List<String> fotoPaths;

  /// Prioritas otomatis dari Nominal: P1 kalau > Rp 2.000.000,
  /// P2 kalau Rp 1.000.000–2.000.000, P3 kalau < Rp 1.000.000.
  String get prioritas => hitungPrioritas(nominalProduk);

  static String hitungPrioritas(double nominal) {
    if (nominal > 2000000) {
      return 'P1';
    }
    if (nominal >= 1000000) {
      return 'P2';
    }
    return 'P3';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'nomor': nomor,
        'tanggalOrder': tanggalOrder.toIso8601String(),
        'tanggalKasus': tanggalKasus.toIso8601String(),
        'kategoriKendala': kategoriKendala,
        'channel': channel,
        'marketplace': channel,
        'orderNo': orderNo,
        'detail': detail,
        'followupDate': followupDate.toIso8601String(),
        'followup': followup,
        'status': status,
        'namaProduk': namaProduk,
        'nominalProduk': nominalProduk,
        'nominalClaim': nominalClaim,
        'metodePembayaran': metodePembayaran,
        'statusBarang': statusBarang,
        'fotoPaths': fotoPaths,
      };

  factory Retur.fromJson(Map<String, dynamic> json) {
    final DateTime tanggalKasus =
        DateTime.tryParse(json['tanggalKasus'] as String? ?? '') ??
            DateTime.tryParse(json['submissionDate'] as String? ?? '') ??
            DateTime.tryParse(json['tanggal'] as String? ?? '') ??
            DateTime.now();
    return Retur(
      id: json['id'] as String? ?? '',
      nomor: json['nomor'] as String? ?? '',
      tanggalOrder:
          DateTime.tryParse(json['tanggalOrder'] as String? ?? '') ??
              DateTime.tryParse(json['orderDate'] as String? ?? '') ??
              DateTime.now(),
      tanggalKasus: tanggalKasus,
      kategoriKendala: json['kategoriKendala'] as String? ??
          json['kategori'] as String? ??
          '',
      channel: ReturOptions.normalisasiMarketplace(
        json['marketplace'] as String? ??
            json['channel'] as String? ??
            'Shopee',
      ),
      orderNo: json['orderNo'] as String? ??
          json['order_no'] as String? ??
          '',
      detail: json['detail'] as String? ??
          json['keterangan'] as String? ??
          '',
      followupDate: DateTime.tryParse(
            json['followupDate'] as String? ?? '',
          ) ??
          DateTime.tryParse(json['followup_date'] as String? ?? '') ??
          tanggalKasus,
      followup: json['followup'] as String? ?? '',
      status: ReturOptions.normalisasiStatus(
        json['status'] as String? ?? 'Open - Tinjauan',
      ),
      namaProduk: json['namaProduk'] as String? ??
          json['namaBarang'] as String? ??
          '',
      nominalProduk:
          (json['nominalProduk'] as num?)?.toDouble() ??
              (json['nominal'] as num?)?.toDouble() ??
              0,
      nominalClaim: (json['nominalClaim'] as num?)?.toDouble() ??
          (json['claimPaid'] as num?)?.toDouble() ??
          (json['totalNilai'] as num?)?.toDouble() ??
          0,
      metodePembayaran: ReturOptions.normalisasiMetode(
        json['metodePembayaran'] as String? ?? 'NON COD',
      ),
      statusBarang: ReturOptions.normalisasiStatusBarang(
        json['statusBarang'] as String? ??
            json['kondisi'] as String? ??
            'Internal Keep',
      ),
      fotoPaths: (json['fotoPaths'] as List<dynamic>?)
              ?.map((dynamic e) => e.toString())
              .toList() ??
          const <String>[],
    );
  }

  Retur copyWith({
    String? id,
    String? nomor,
    DateTime? tanggalOrder,
    DateTime? tanggalKasus,
    String? kategoriKendala,
    String? channel,
    String? orderNo,
    String? detail,
    DateTime? followupDate,
    String? followup,
    String? status,
    String? namaProduk,
    double? nominalProduk,
    double? nominalClaim,
    String? metodePembayaran,
    String? statusBarang,
    List<String>? fotoPaths,
  }) =>
      Retur(
        id: id ?? this.id,
        nomor: nomor ?? this.nomor,
        tanggalOrder: tanggalOrder ?? this.tanggalOrder,
        tanggalKasus: tanggalKasus ?? this.tanggalKasus,
        kategoriKendala: kategoriKendala ?? this.kategoriKendala,
        channel: channel ?? this.channel,
        orderNo: orderNo ?? this.orderNo,
        detail: detail ?? this.detail,
        followupDate: followupDate ?? this.followupDate,
        followup: followup ?? this.followup,
        status: status ?? this.status,
        namaProduk: namaProduk ?? this.namaProduk,
        nominalProduk: nominalProduk ?? this.nominalProduk,
        nominalClaim: nominalClaim ?? this.nominalClaim,
        metodePembayaran: metodePembayaran ?? this.metodePembayaran,
        statusBarang: statusBarang ?? this.statusBarang,
        fotoPaths: fotoPaths ?? this.fotoPaths,
      );
}

/// Pilihan dropdown format baru (Bahasa Indonesia / sesuai Sheet).
class ReturOptions {
  static const List<String> channel = <String>[
    'Shopee',
    'Tiktok by Tokopedia',
    'Zalora',
    'Clone Shopee',
    'Lazada',
    'Blibli',
    'Clone Tiktok by Tokopedia',
    'Shopee 2 (IDF)',
    'KOL',
  ];

  /// Alias: Marketplace = channel.
  static const List<String> marketplace = channel;

  static const List<String> status = <String>[
    'Open - Tinjauan',
    'Open - Tunggu Pengembalian Barang',
    'Open - Proses Klaim',
    'Open - Tunggu Pembayaran Klaim',
    'Closed - Claim paid',
    'Closed - Klaim Ditolak',
    'Closed - Delivered',
    'Closed - Complete RTS',
    'Closed - Hilang/Rusak',
    'Empty Box Paid',
  ];

  static const List<String> metodePembayaran = <String>[
    'COD',
    'NON COD',
  ];

  static const List<String> statusBarang = <String>[
    'Dijual kembali',
    'Live Display',
    'PWS Jual sebagai Tester',
    'Internal Keep',
    'Rusak/Hilang',
    'Decant',
    'retur klaim ke PWS',
  ];

  /// Normalisasi nilai lama (v+10) ke daftar baru. Nilai yang tidak
  /// dikenal memakai default yang aman (bukan ditebak maknanya).
  static String normalisasiMarketplace(String nilai) {
    final String v = nilai.trim();
    if (channel.contains(v)) {
      return v;
    }
    switch (v) {
      case 'Tokopedia':
      case 'TikTok Shop':
        return 'Tiktok by Tokopedia';
      default:
        return 'Shopee';
    }
  }

  static String normalisasiStatus(String nilai) {
    final String v = nilai.trim();
    if (status.contains(v)) {
      return v;
    }
    switch (v) {
      case 'Menunggu':
        return 'Open - Tinjauan';
      case 'Diproses':
        return 'Open - Proses Klaim';
      case 'Disetujui':
      case 'Refund Selesai':
        return 'Closed - Claim paid';
      case 'Ditolak':
        return 'Closed - Klaim Ditolak';
      case 'Selesai':
        return 'Closed - Delivered';
      default:
        return 'Open - Tinjauan';
    }
  }

  static String normalisasiMetode(String nilai) {
    final String v = nilai.trim().toUpperCase();
    if (v == 'COD') {
      return 'COD';
    }
    return 'NON COD';
  }

  static String normalisasiStatusBarang(String nilai) {
    final String v = nilai.trim();
    if (statusBarang.contains(v)) {
      return v;
    }
    switch (v) {
      case 'Rusak':
        return 'Rusak/Hilang';
      default:
        return 'Internal Keep';
    }
  }
}

/// Nomor laporan otomatis: RT-YYYYMMDD-001, urut per hari
/// (berdasarkan Submission Date).
String nomorReturBerikutnya(List<Retur> semua, DateTime tanggal) {
  final String prefix =
      'RT-${tanggal.year}${tanggal.month.toString().padLeft(2, '0')}${tanggal.day.toString().padLeft(2, '0')}-';
  var urutan = 1;
  for (final Retur r in semua) {
    if (r.nomor.startsWith(prefix)) {
      final String akhir = r.nomor.substring(prefix.length);
      final int? n = int.tryParse(akhir);
      if (n != null && n >= urutan) {
        urutan = n + 1;
      }
    }
  }
  return '$prefix${urutan.toString().padLeft(3, '0')}';
}

/// Format tanggal Indonesia panjang: 20 Maret 2026.
String formatTanggalPanjang(DateTime d) {
  const List<String> bulan = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${d.day} ${bulan[d.month - 1]} ${d.year}';
}

/// Format tanggal Indonesia: 04 Des 2026.
String formatTanggal(DateTime d) {
  const List<String> bulan = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${d.day.toString().padLeft(2, '0')} ${bulan[d.month - 1]} ${d.year}';
}

/// Format rupiah tanpa desimal: Rp 1.250.000
String formatRupiah(double nilai) {
  final bool negatif = nilai < 0;
  var sisa = nilai.abs().round();
  if (sisa == 0) {
    return 'Rp 0';
  }
  final StringBuffer out = StringBuffer();
  var hitung = 0;
  while (sisa > 0) {
    if (hitung > 0 && hitung % 3 == 0) {
      out.write('.');
    }
    out.write(sisa % 10);
    sisa ~/= 10;
    hitung++;
  }
  final String terbalik = out.toString().split('').reversed.join();
  return '${negatif ? '- ' : ''}Rp $terbalik';
}

/// Ringkasan untuk beranda.
class RingkasanRetur {
  RingkasanRetur(this.semua);

  final List<Retur> semua;

  int get totalLaporan => semua.length;

  bool _isOpen(Retur r) => r.status.startsWith('Open');
  bool _isClosed(Retur r) =>
      r.status.startsWith('Closed') || r.status == 'Empty Box Paid';

  int get totalOpen => semua.where(_isOpen).length;
  int get totalClosed => semua.where(_isClosed).length;
  int get totalP1 =>
      semua.where((Retur r) => r.prioritas == 'P1').length;

  bool _hariIni(Retur r) {
    final DateTime kini = DateTime.now();
    return r.tanggalKasus.year == kini.year &&
        r.tanggalKasus.month == kini.month &&
        r.tanggalKasus.day == kini.day;
  }

  /// Total Claim Paid dari laporan yang Submission Date-nya hari ini.
  double get claimHariIni => semua
      .where(_hariIni)
      .fold<double>(0, (double s, Retur r) => s + r.nominalClaim);

  int get jumlahHariIni => semua.where(_hariIni).length;

  double get totalNominalClaim =>
      semua.fold<double>(0, (double s, Retur r) => s + r.nominalClaim);

  double get totalNominalProduk =>
      semua.fold<double>(0, (double s, Retur r) => s + r.nominalProduk);

  Map<String, int> get perStatus {
    final Map<String, int> hasil = <String, int>{};
    for (final String s in ReturOptions.status) {
      hasil[s] = 0;
    }
    for (final Retur r in semua) {
      hasil[r.status] = (hasil[r.status] ?? 0) + 1;
    }
    return hasil;
  }

  Map<String, int> get perMarketplace {
    final Map<String, int> hasil = <String, int>{};
    for (final Retur r in semua) {
      hasil[r.channel] = (hasil[r.channel] ?? 0) + 1;
    }
    return hasil;
  }

  /// Alias lama (v+10): perChannel = perMarketplace.
  Map<String, int> get perChannel => perMarketplace;
}
