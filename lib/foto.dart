import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Foto produk disimpan sebagai salinan di direktori aplikasi
/// (bukan sekadar path galeri), supaya tetap tampil bila foto
/// asli di galeri dihapus.
class FotoHelper {
  static final ImagePicker _picker = ImagePicker();

  static Future<String?> ambilDariGaleri() async {
    final XFile? foto =
        await _picker.pickImage(source: ImageSource.gallery);
    if (foto == null) {
      return null;
    }
    return simpanSalinan(foto);
  }

  static Future<String?> ambilDariKamera() async {
    final XFile? foto =
        await _picker.pickImage(source: ImageSource.camera);
    if (foto == null) {
      return null;
    }
    return simpanSalinan(foto);
  }

  static Future<String> simpanSalinan(XFile foto) async {
    final Directory dir = await getApplicationDocumentsDirectory();
    final Directory folder = Directory('${dir.path}/retur_foto');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final String nama =
        '${DateTime.now().millisecondsSinceEpoch}_${foto.name}';
    final File salinan = await File(foto.path).copy(
        '${folder.path}/$nama');
    return salinan.path;
  }

  static Future<void> hapusFile(String path) async {
    try {
      final File file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Foto sudah tidak ada — bukan error.
    }
  }
}
