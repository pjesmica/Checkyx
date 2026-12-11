import 'package:flutter/material.dart';

/// Znak aplikacije: zeleni kvadrat sa QR ikonicom.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        Icons.qr_code_scanner_rounded,
        size: size * 0.58,
        color: scheme.onPrimary,
      ),
    );
  }
}
