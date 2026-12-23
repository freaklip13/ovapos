import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/utils/image_service.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory documents;
  late Directory sourceDir;
  late ImageService service;

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('ovapos_docs_');
    sourceDir = await Directory.systemTemp.createTemp('ovapos_src_');
    service = ImageService(documentsDirectory: () async => documents);
  });

  tearDown(() async {
    if (await documents.exists()) {
      await documents.delete(recursive: true);
    }
    if (await sourceDir.exists()) {
      await sourceDir.delete(recursive: true);
    }
  });

  Future<File> sourceFile(String name, List<int> bytes) async {
    final file = File(p.join(sourceDir.path, name));
    await file.writeAsBytes(bytes);
    return file;
  }

  test('saveProductImage menyimpan ke products/{id}.jpg dan mengembalikan path relatif', () async {
    final source = await sourceFile('a.jpg', [1, 2, 3]);
    final relative = await service.saveProductImage('p1', source);

    expect(relative, 'products/p1.jpg');
    expect(await File(p.join(documents.path, 'products', 'p1.jpg')).exists(), isTrue);
  });

  test('saveProductImage menimpa file lama', () async {
    final first = await sourceFile('a.jpg', [1, 2, 3]);
    await service.saveProductImage('p1', first);
    final second = await sourceFile('b.jpg', [9, 9, 9, 9]);
    await service.saveProductImage('p1', second);

    final saved = await File(p.join(documents.path, 'products', 'p1.jpg')).readAsBytes();
    expect(saved, [9, 9, 9, 9]);
  });

  test('resolveImage mengembalikan File bila ada, null bila tidak', () async {
    final source = await sourceFile('a.jpg', [1]);
    await service.saveProductImage('p1', source);

    expect(await service.resolveImage('products/p1.jpg'), isA<File>());
    expect(await service.resolveImage('products/tidak-ada.jpg'), isNull);
    expect(await service.resolveImage(null), isNull);
  });

  test('deleteProductImage menghapus file dan aman untuk path kosong', () async {
    final source = await sourceFile('a.jpg', [1]);
    await service.saveProductImage('p1', source);

    await service.deleteProductImage('products/p1.jpg');
    expect(await service.resolveImage('products/p1.jpg'), isNull);
    await service.deleteProductImage(null);
    await service.deleteProductImage('products/tidak-ada.jpg');
  });
}
