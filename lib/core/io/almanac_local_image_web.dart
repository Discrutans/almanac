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
    return const Center(child: Icon(Icons.image_not_supported_outlined));
  }
}
