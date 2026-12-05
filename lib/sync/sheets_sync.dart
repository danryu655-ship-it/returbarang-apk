import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../retur.dart';

/// Kunci SharedPreferences untuk waktu sinkronisasi Sheets terakhir
/// yang sukses (ISO 8601).
const String keySheetsTerakhir = 'sheets_terakhir';

/// Sinkronisasi ke Google Sheets — BUKAN database live.
///
/// Pola yang sama dengan backup Sheets DasboardReport
/// (`lib/sync/sheets_backup.dart`): data lokal (SharedPreferences JSON)
/// tetap menjadi sumber kebenaran; tombol "Sinkronisasi ke Sheets" di
/// halaman Pengaturan mengirim SATU payload JSON (semua laporan) ke
/// Web App Apps Script yang URL-nya diisi via
/// `--dart-define=SHEETS_WEBAPP_URL=...` (lihat
/// docs/sheets-sync-schema.md + docs/sheets-sync-apps-script.gs).
///
/// Apps Script menulis ulang tab "Retur" dengan aturan sinkronisasi
/// hapusan: baris yang nomornya tidak ada lagi di payload DIHAPUS dari
/// Sheet, jadi Sheet selalu menjadi cermin data lokal.
///
/// - Bila URL belum dikonfigurasi, [backup] mengembalikan
///   [SheetsSyncResult.notConfigured] dan TIDAK mengirim apa pun.
/// - Foto produk TIDAK dikirim — hanya jumlahnya (kolom Jumlah Foto).
/// - Tidak ada sinkronisasi dua arah: Sheets hanya menerima salinan
///   data; unduh/pulihkan dari Sheet belum dibuat.
class SheetsSync {
  /// Kolom tab "Retur" — SAMA PERSIS dengan header baris 1 tab
  /// "Template Baru" di Sheet (16 kolom format baru v+11).
  /// Jangan ubah tanpa mengubah Apps Script + Sheet-nya juga.
  /// PENTING: Web App yang sudah ter-deploy saat ini masih menjalankan
  /// skrip LAMA (14 kolom snake_case) — redeploy dulu skrip baru di
  /// docs/sheets-sync-apps-script.gs sebelum sync pertama dengan v+11,
  /// kalau tidak sync akan menulis baris kosong / menghapus data lama.
  static const List<String> kolomRetur = <String>[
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
    'Nominal',
    'Claim Paid',
    'Prioritas',
    'Payment Method',
    'status barang',
    'Jumlah Foto',
  ];

  /// Web App Apps Script — diisi saat build dengan
  /// --dart-define=SHEETS_WEBAPP_URL=URL /exec. Kosong bila belum
  /// dikonfigurasi (build tanpa dart-define).
  static const String webAppUrl = String.fromEnvironment(
    'SHEETS_WEBAPP_URL',
    defaultValue: '',
  );

  static bool get isConfigured => webAppUrl.trim().isNotEmpty;

  /// Satu laporan -> satu baris Sheet. Tanggal dalam ISO 8601,
  /// nominal sebagai angka, Prioritas dihitung otomatis dari Nominal,
  /// foto hanya jumlahnya.
  static Map<String, dynamic> mapRetur(Retur r) {
    return <String, dynamic>{
      'Nomor': r.nomor,
      'Order Date': r.tanggalOrder.toIso8601String(),
      'Submission Date': r.tanggalKasus.toIso8601String(),
      'Kategori Kendala': r.kategoriKendala,
      'Marketplace': r.channel,
      'Order No': r.orderNo,
      'Case Detail': r.detail,
      'Follow up Date': r.followupDate.toIso8601String(),
      'Case Status': r.status,
      'Product Name': r.namaProduk,
      'Nominal': r.nominalProduk,
      'Claim Paid': r.nominalClaim,
      'Prioritas': r.prioritas,
      'Payment Method': r.metodePembayaran,
      'status barang': r.statusBarang,
      'Jumlah Foto': r.fotoPaths.length,
    };
  }

  /// Bangun payload sinkronisasi dari data aplikasi (dipakai juga
  /// oleh tes). HARUS berisi SEMUA laporan yang masih ada — Apps
  /// Script menghapus baris yang nomornya tidak terkirim.
  static Map<String, dynamic> buildPayload({
    required List<Retur> semua,
    required String pengguna,
    required String version,
  }) {
    return <String, dynamic>{
      'type': 'backup',
      'app': 'ReturBarang',
      'version': version,
      'pengguna': pengguna,
      'exportedAt': DateTime.now().toIso8601String(),
      'tabs': <String, dynamic>{
        'Retur': semua.map(mapRetur).toList(),
      },
    };
  }

  /// POST JSON dengan mengikuti redirect secara manual — salinan
  /// pendekatan DasboardReport (sheets_backup.dart).
  ///
  /// Google Apps Script membalas POST ke URL /exec dengan HTTP 302
  /// menuju script.googleusercontent.com/macros/echo?... Endpoint itu
  /// HANYA mengizinkan GET (header respons `allow: HEAD, GET`) — POST
  /// ulang ke sana selalu dibalas 405. Jadi redirect 301/302/303
  /// WAJIB diikuti dengan GET, bukan POST ulang. POST pertama ke
  /// /exec-lah yang sudah menjalankan doPost; GET berikutnya hanya
  /// mengambil jawaban JSON {"ok":true} dari doPost itu. Hanya
  /// redirect 307/308 yang mempertahankan POST + body. Content-Type
  /// dipakai text/plain supaya sesuai cara web app mengirimnya.
  ///
  /// Mengembalikan status + body mentah dari respons terakhir.
  static Future<({int statusCode, String body})> postJson(
    Uri url,
    String body, {
    int maxRedirects = 5,
  }) async {
    var current = url;
    var isPost = true;
    final deadline = DateTime.now().add(const Duration(seconds: 45));
    HttpClient? client;
    try {
      client = HttpClient();
      for (var hop = 0; hop <= maxRedirects; hop++) {
        final remaining = deadline.difference(DateTime.now());
        if (remaining <= Duration.zero) {
          throw TimeoutException('sinkronisasi ke Google Sheets timeout',
              remaining);
        }
        final request = isPost
            ? await client.postUrl(current)
            : await client.getUrl(current);
        // Jangan biarkan HttpClient mengikuti redirect sendiri; kita yang
        // menentukan metodenya per kode redirect (lihat di bawah).
        request.followRedirects = false;
        if (isPost) {
          request.headers.contentType = ContentType(
            'text',
            'plain',
            charset: 'utf-8',
          );
          request.write(body);
        }
        final response = await request.close().timeout(remaining);
        final bytes = await response.fold<List<int>>(
          <int>[],
          (acc, chunk) => acc..addAll(chunk),
        );
        final respBody = utf8.decode(bytes, allowMalformed: true);
        final code = response.statusCode;
        final location =
            response.headers.value(HttpHeaders.locationHeader)?.trim();
        final isRedirect =
            (code == 301 ||
                    code == 302 ||
                    code == 303 ||
                    code == 307 ||
                    code == 308) &&
                location != null &&
                location.isNotEmpty;
        if (!isRedirect || hop == maxRedirects) {
          return (statusCode: code, body: respBody);
        }
        // 307/308: pertahankan POST + body. 301/302/303: ubah ke GET
        // tanpa body (cara browser/Postman, dan satu-satunya cara yang
        // diterima script.googleusercontent.com — POST ulang = HTTP 405).
        isPost = (code == 307 || code == 308);
        current = current.resolve(location);
      }
      // Tidak terjangkau (loop selalu return), tapi demi analyzer:
      return (statusCode: 302, body: '');
    } finally {
      client?.close(force: true);
    }
  }

  /// Kirim payload ke Apps Script. Mengembalikan hasil (sukses/gagal/
  /// alasan). [urlOverride] hanya untuk tes (URL server lokal); bila
  /// null, URL diambil dari --dart-define SHEETS_WEBAPP_URL.
  static Future<SheetsSyncResult> backup(
    Map<String, dynamic> payload, {
    Uri? urlOverride,
  }) async {
    if (urlOverride == null && !isConfigured) {
      return SheetsSyncResult.notConfigured;
    }
    final urlRaw = urlOverride?.toString() ?? webAppUrl;
    final body = jsonEncode(payload);
    try {
      final result = await postJson(Uri.parse(urlRaw), body);
      final code = result.statusCode;
      if (code < 200 || code >= 300) {
        if (code == 301 || code == 302) {
          return SheetsSyncResult.failed(
            'HTTP $code — URL Web App dialihkan (deployment mungkin sudah '
            'tidak aktif atau meminta login). Cek deployment Apps Script.',
          );
        }
        if (code == 405) {
          return SheetsSyncResult.failed(
            'HTTP 405 — server menolak POST. URL Web App kemungkinan '
            'bukan URL Apps Script /exec, atau deployment-nya tidak aktif '
            '/ tidak punya doPost. Cek Deploy > Manage deployments di '
            'Apps Script (Execute as Me, Anyone), deploy ulang, lalu '
            'rebuild APK dengan URL /exec yang baru.',
          );
        }
        return SheetsSyncResult.failed('HTTP $code');
      }
      // Sukses HTTP saja belum cukup: Apps Script harus menjawab JSON
      // {"ok":true}. Bila jawabannya HTML (mis. halaman login Google),
      // berarti deployment meminta login — bukan payload yang salah.
      try {
        final decoded = jsonDecode(result.body);
        if (decoded is Map && decoded['ok'] == true) {
          return SheetsSyncResult.success;
        }
        final err = decoded is Map ? decoded['error']?.toString() : null;
        return SheetsSyncResult.failed(
          err != null && err.isNotEmpty
              ? 'Apps Script: $err'
              : 'Apps Script menjawab ok=false.',
        );
      } catch (_) {
        final snippet =
            result.body.trim().replaceAll(RegExp(r'\s+'), ' ');
        final shown = snippet.length > 120
            ? '${snippet.substring(0, 120)}…'
            : snippet;
        return SheetsSyncResult.failed(
          'Web App tidak mengembalikan JSON (didapat: '
          '${shown.isEmpty ? 'respons kosong' : shown}). Cek deployment '
          'Apps Script — akses harus "Anyone".',
        );
      }
    } catch (e) {
      return SheetsSyncResult.failed(e.toString());
    }
  }
}

class SheetsSyncResult {
  final bool ok;
  final bool isNotConfigured;
  final String message;

  const SheetsSyncResult._(this.ok, this.isNotConfigured, this.message);

  static const SheetsSyncResult success = SheetsSyncResult._(
    true,
    false,
    'Sinkronisasi ke Google Sheets berhasil.',
  );

  static const SheetsSyncResult notConfigured = SheetsSyncResult._(
    false,
    true,
    'Sinkronisasi Google Sheets belum dikonfigurasi. Buat spreadsheet '
    '"Retur Barang" lalu deploy Apps Script (lihat '
    'docs/sheets-sync-schema.md) dan rebuild APK dengan URL /exec.',
  );

  factory SheetsSyncResult.failed(String reason) =>
      SheetsSyncResult._(false, false, reason);
}
