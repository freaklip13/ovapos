import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';

class ProductImage extends ConsumerWidget {
  const ProductImage({
    super.key,
    this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.iconSize = 40,
  });

  final String? path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (path == null || path!.isEmpty) {
      return Icon(CupertinoIcons.cube_box, size: iconSize);
    }
    return FutureBuilder<File?>(
      future: ref.watch(imageServiceProvider).resolveImage(path),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return SizedBox(
            width: width,
            height: height,
            child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final file = snapshot.data;
        if (file == null) {
          // Tidak ada ikon broken image di Cupertino; pakai photo terdekat.
          return Icon(CupertinoIcons.photo, size: iconSize);
        }
        return Image.file(file, width: width, height: height, fit: fit);
      },
    );
  }
}
