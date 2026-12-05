// lib/core/widgets/wordrive_logo.dart
import 'package:flutter/material.dart';

/// Wordrive'ın altın "W" logosu (uygulama ikonuyla aynı görsel).
class WordriveLogo extends StatelessWidget {
  const WordriveLogo({super.key, this.size = 40});

  static const asset = 'assets/branding/wordrive_logo.png';

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Wordrive',
      );
}
