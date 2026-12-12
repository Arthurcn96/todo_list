import 'dart:ui';

import 'package:flutter/material.dart';

/// Texto que, quando [blurred] é verdadeiro, vira um borrão.
class BlurredText extends StatelessWidget {
  const BlurredText({
    super.key,
    required this.text,
    required this.blurred,
    this.style,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final bool blurred;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  static const _sigma = 4.5;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: blurred ? _sigma : 0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (context, sigma, child) {
        if (sigma <= 0.01) return child!;

        return ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: TileMode.decal,
          ),
          child: child,
        );
      },
      child: Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: overflow,
      ),
    );
  }
}
