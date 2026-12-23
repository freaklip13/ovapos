import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Ambil, kompres, simpan, dan hapus gambar produk.
class ImageService {
  ImageService({
    ImagePicker? picker,
    Future<Directory> Function()? documentsDirectory,
  })  : _picker = picker ?? ImagePicker(),
        _documentsDirectory = documentsDirectory ?? getApplicationDocumentsDirectory;

  final ImagePicker _picker;
  final Future<Directory> Function() _documentsDirectory;

  /// Ambil dari kamera/galeri, resize maks 800×800, JPEG quality 85.
  Future<File?> pickAndCompress({required ImageSource source}) async {
    final picked = await _picker.pickImage(source: source, imageQuality: 100);
    if (picked == null) {
      return null;
    }

    final decoded = img.decodeImage(await picked.readAsBytes());
    if (decoded == null) {
      return null;
    }

    var output = decoded;
    if (decoded.width > 800 || decoded.height > 800) {
      output = decoded.width >= decoded.height
          ? img.copyResize(decoded, width: 800, interpolation: img.Interpolation.linear)
          : img.copyResize(decoded, height: 800, interpolation: img.Interpolation.linear);
    }

    final jpeg = img.encodeJpg(output, quality: 85);
    final temp = await getTemporaryDirectory();
    final file = File(p.join(temp.path, 'product_${DateTime.now().microsecondsSinceEpoch}.jpg'));
    await file.writeAsBytes(jpeg);
    return file;
  }

  /// Simpan sebagai `products/{productId}.jpg`, kembalikan path relatif.
  Future<String> saveProductImage(String productId, File sourceFile) async {
    final docs = await _documentsDirectory();
    final dir = Directory(p.join(docs.path, 'products'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final destination = File(p.join(dir.path, '$productId.jpg'));
    await sourceFile.copy(destination.path);
    return 'products/$productId.jpg';
  }

  Future<void> deleteProductImage(String? relativePath) async {
    final file = await resolveImage(relativePath);
    if (file != null) {
      await file.delete();
    }
  }

  Future<File?> resolveImage(String? relativePath) async {
    if (relativePath == null || relativePath.isEmpty) {
      return null;
    }
    final docs = await _documentsDirectory();
    final file = File(p.joinAll([docs.path, ...relativePath.split('/')]));
    return await file.exists() ? file : null;
  }
}
