import 'dart:io';

import 'package:flutter/material.dart';

class AlmanacLocalImage extends StatelessWidget {
  const AlmanacLocalImage({
    super.key,
    required this.path,
    this.fit,
    this.cacheWidth,
    this.cacheHeight,
    this.filterQuality = FilterQuality.low,
  });

  final String path;
  final BoxFit? fit;
  final int? cacheWidth;
  final int? cacheHeight;
  final FilterQuality filterQuality;

  @override
  Widget build(BuildContext context) {
    final file = File(path);
    if (!file.existsSync()) {
      return const Center(child: Icon(Icons.image_not_supported_outlined));
    }
    return Image.file(
      file,
      fit: fit,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      filterQuality: filterQuality,
    );
  }
}
