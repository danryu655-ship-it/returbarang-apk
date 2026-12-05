import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'retur.dart';

/// Penyimpanan lokal (SharedPreferences, JSON) — pola yang sama seperti
/// proyek ACPM. Data tetap ada setelah aplikasi ditutup.
class ReturStore {
  static const String key = 'retur_barang_list_v1';
  static const String keyPengguna = 'retur_barang_pengguna';
  static const String namaPenggunaDefault = 'Danryu';

  List<Retur> _items = <Retur>[];
  String _pengguna = namaPenggunaDefault;

  List<Retur> get semua {
    final List<Retur> salinan = List<Retur>.of(_items);
    salinan.sort((Retur a, Retur b) {
      final int byTanggal = b.tanggalKasus.compareTo(a.tanggalKasus);
      if (byTanggal != 0) {
        return byTanggal;
      }
      return b.nomor.compareTo(a.nomor);
    });
    return salinan;
  }

  String get pengguna => _pengguna;

  /// Muat data + nama pengguna. Mengembalikan true bila data lama
  /// rusak (JSON tidak bisa dibaca) — pemanggil menampilkan
  /// peringatan, aplikasi tetap jalan dari daftar kosong.
  /// Tidak pernah melempar exception ke pemanggil.
  Future<bool> muat() async {
    var rusak = false;
    try {
      final SharedPreferences prefs =
          await SharedPreferences.getInstance();
      _pengguna = prefs.getString(keyPengguna) ?? namaPenggunaDefault;
      if (_pengguna.trim().isEmpty) {
        _pengguna = namaPenggunaDefault;
      }
      final String? raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) {
        _items = <Retur>[];
        return false;
      }
      try {
        final List<dynamic> data = jsonDecode(raw) as List<dynamic>;
        _items = data
            .map((dynamic e) =>
                Retur.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _items = <Retur>[];
        rusak = true;
      }
    } catch (_) {
      _items = <Retur>[];
      rusak = true;
    }
    return rusak;
  }

  Future<void> simpanPengguna(String nama) async {
    _pengguna = nama.trim().isEmpty ? namaPenggunaDefault : nama.trim();
    try {
      final SharedPreferences prefs =
          await SharedPreferences.getInstance();
      await prefs.setString(keyPengguna, _pengguna);
    } catch (_) {
      // Nama tetap dipakai di memori sesi ini.
    }
  }

  Future<void> _simpan() async {
    try {
      final SharedPreferences prefs =
          await SharedPreferences.getInstance();
      final String raw = jsonEncode(
          _items.map((Retur r) => r.toJson()).toList());
      await prefs.setString(key, raw);
    } catch (_) {
      // Gagal simpan lokal — data tetap ada di memori sesi ini.
    }
  }

  Future<void> tambah(Retur retur) async {
    _items.add(retur);
    await _simpan();
  }

  /// Tambah banyak laporan sekaligus (hasil Import Excel).
  Future<void> tambahBanyak(List<Retur> laporan) async {
    _items.addAll(laporan);
    await _simpan();
  }

  Future<void> ubah(Retur retur) async {
    final int i = _items.indexWhere((Retur r) => r.id == retur.id);
    if (i >= 0) {
      _items[i] = retur;
      await _simpan();
    }
  }

  Future<void> hapus(String id) async {
    _items.removeWhere((Retur r) => r.id == id);
    await _simpan();
  }
}
