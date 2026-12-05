/// Model satu laporan retur barang.
class Retur {
  Retur({
    required this.id,
    required this.nomor,
    required this.tanggalOrder,
    required this.tanggalKasus,
    required this.kategoriKendala,
    required this.channel,
    required this.orderNo,
    required this.detail,
    this.followupDate,
    required this.status,
    required this.namaProduk,
    required this.nominalProduk,
    required this.nominalClaim,
    required this.metodePembayaran,
    required this.statusBarang,
    this.fotoPaths = const <String>[],
  });

  final String id;
  final String nomor;
  final DateTime tanggalOrder;
  final DateTime tanggalKasus;
  final String kategoriKendala;
  final String channel;
  final String orderNo;
  final String detail;
  final DateTime? followupDate;
  final String status;
  final String namaProduk;
  final double nominalProduk;
  final double nominalClaim;
  final String metodePembayaran;
  final String statusBarang;
  final List<String> fotoPaths;

  /// Prioritas otomatis berdasarkan Nominal Produk:
  /// P1 > 2jt, P2 1-2jt, P3 < 1jt.
  String get prioritas => hitungPrioritas(nominalProduk);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'nomor': nomor,
        'tanggalOrder': tanggalOrder.toIso8601String(),
        'tanggalKasus': tanggalKasus.toIso8601String(),
        'kategoriKendala': kategoriKendala,
        'channel': channel,
        'orderNo': orderNo,
        'detail': detail,
        'followupDate': followupDate?.toIso8601String(),
        'status': status,
        'namaProduk': namaProduk,
        'nominalProduk': nominalProduk,
        'nominalClaim': nominalClaim,
        'prioritas': prioritas,
        'metodePembayaran': metodePembayaran,
        'statusBarang': statusBarang,
        'fotoPaths': fotoPaths,
      };

  factory Retur.fromJson(Map<String, dynamic> json) => Retur(
        id: json['id'] as String? ?? '',
        nomor: json['nomor'] as String? ?? '',
        tanggalOrder:
            DateTime.tryParse(json['tanggalOrder'] as String? ?? '') ??
                DateTime.tryParse(json['tanggal'] as String? ?? '') ??
                DateTime.now(),
        tanggalKasus:
            DateTime.tryParse(json['tanggalKasus'] as String? ?? '') ??
                DateTime.tryParse(json['tanggal'] as String? ?? '') ??
                DateTime.now(),
        kategoriKendala: json['kategoriKendala'] as String? ?? '',
        channel: json['channel'] as String? ?? 'Shopee',
        orderNo: json['orderNo'] as String? ?? '',
        detail: json['detail'] as String? ??
            json['keterangan'] as String? ??
            '',
        followupDate: DateTime.tryParse(json['followupDate'] as String? ?? ''),
        status: json['status'] as String? ?? 'Open - Tinjauan',
        namaProduk: json['namaProduk'] as String? ??
            json['namaBarang'] as String? ??
            '',
        nominalProduk:
            (json['nominalProduk'] as num?)?.toDouble() ?? 0,
        nominalClaim: (json['nominalClaim'] as num?)?.toDouble() ??
            (json['totalNilai'] as num?)?.toDouble() ??
            0,
        metodePembayaran:
            json['metodePembayaran'] as String? ?? 'NON COD',
        statusBarang: json['statusBarang'] as String? ??
            json['kondisi'] as String? ??
            'Dijual kembali',
        fotoPaths: (json['fotoPaths'] as List<dynamic>?)
                ?.map((dynamic e) => e.toString())
                .toList() ??
            const <String>[],
      );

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
    bool clearFollowupDate = false,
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
        followupDate:
            clearFollowupDate ? null : (followupDate ?? this.followupDate),
        status: status ?? this.status,
        namaProduk: namaProduk ?? this.namaProduk,
        nominalProduk: nominalProduk ?? this.nominalProduk,
        nominalClaim: nominalClaim ?? this.nominalClaim,
        metodePembayaran: metodePembayaran ?? this.metodePembayaran,
        statusBarang: statusBarang ?? this.statusBarang,
        fotoPaths: fotoPaths ?? this.fotoPaths,
      );
}

/// Menghitung prioritas otomatis dari nominal produk.
String hitungPrioritas(double nominal) {
  if (nominal > 2000000) {
    return 'P1 (> 2jt)';
  } else if (nominal >= 1000000) {
    return 'P2 (1 - 2jt)';
  } else {
    return 'P3 (< 1jt)';
  }
}

/// Pilihan dropdown sesuai spesifikasi.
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
}

/// Nomor laporan otomatis: RT-YYYYMMDD-001, urut per hari
/// (berdasarkan Tanggal Kasus).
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

  int get totalMenunggu => semua
      .where((Retur r) => r.status.startsWith('Open -'))
      .length;

  int get totalDiproses => semua
      .where((Retur r) => r.status == 'Open - Proses Klaim')
      .length;

  int get totalDitolak => semua
      .where((Retur r) => r.status == 'Closed - Klaim Ditolak')
      .length;

  int get totalSelesai => semua
      .where(
        (Retur r) =>
            r.status.startsWith('Closed -') && r.status != 'Closed - Klaim Ditolak' ||
            r.status == 'Empty Box Paid',
      )
      .length;

  bool _hariIni(Retur r) {
    final DateTime kini = DateTime.now();
    return r.tanggalKasus.year == kini.year &&
        r.tanggalKasus.month == kini.month &&
        r.tanggalKasus.day == kini.day;
  }

  /// Total Nominal Claim dari laporan yang Tanggal Kasusnya hari ini.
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

  Map<String, int> get perChannel {
    final Map<String, int> hasil = <String, int>{};
    for (final Retur r in semua) {
      hasil[r.channel] = (hasil[r.channel] ?? 0) + 1;
    }
    return hasil;
  }
}
