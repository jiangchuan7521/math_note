import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';

/// 统一图片组件：支持内置资源（`asset:` 前缀）与本地文件。
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.borderRadius,
    this.iconSize = 28,
  });

  final String? path;
  final BoxFit fit;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(12);
    Widget child;
    final source = path?.trim() ?? '';
    if (source.isEmpty) {
      child = _placeholder();
    } else if (source.startsWith('asset:')) {
      child = Image.asset(
        source.substring('asset:'.length),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    } else {
      child = Image.file(
        File(source),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }

    Widget sized = child;
    if (width != null || height != null) {
      sized = SizedBox(width: width, height: height, child: child);
    }

    return ClipRRect(borderRadius: radius, child: sized);
  }

  Widget _placeholder() => Container(
        color: AppColors.lineSoft,
        alignment: Alignment.center,
        child: Icon(
          Icons.image_outlined,
          size: iconSize,
          color: AppColors.inkFaint,
        ),
      );
}
