import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'brand_mark.dart';

/// Logo firme. Ako firma nije postavila logo, prikazuje znak aplikacije
/// i naziv firme.
class OrgLogo extends StatelessWidget {
  const OrgLogo({super.key, this.maxWidth = 240, this.maxHeight = 160});

  final double maxWidth;
  final double maxHeight;

  // Čuva samo poslednji dekodiran logo, da se ne dekodira pri svakom crtanju.
  static String? _cachedKey;
  static Uint8List? _cachedBytes;

  static Uint8List? _decode(String? b64) {
    if (b64 == null || b64.isEmpty) return null;
    if (b64 != _cachedKey) {
      _cachedKey = b64;
      _cachedBytes = base64Decode(b64);
    }
    return _cachedBytes;
  }

  @override
  Widget build(BuildContext context) {
    final org = context.watch<AuthProvider>().organization;
    final bytes = _decode(org?.logoBase64);

    if (bytes != null) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (context, error, stack) => const BrandMark(size: 96),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const BrandMark(size: 96),
        if (org != null) ...[
          const SizedBox(height: 14),
          Text(
            org.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    );
  }
}

/// Mala ikonica firme za gornju traku: ikonica, pa logo, pa znak aplikacije.
class OrgIcon extends StatelessWidget {
  const OrgIcon({super.key, this.size = 30});

  final double size;

  static String? _cachedKey;
  static Uint8List? _cachedBytes;

  static Uint8List? _decode(String? b64) {
    if (b64 == null || b64.isEmpty) return null;
    if (b64 != _cachedKey) {
      _cachedKey = b64;
      _cachedBytes = base64Decode(b64);
    }
    return _cachedBytes;
  }

  @override
  Widget build(BuildContext context) {
    final org = context.watch<AuthProvider>().organization;
    final bytes = _decode(org?.iconBase64 ?? org?.logoBase64);
    if (bytes == null) return BrandMark(size: size);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.2),
      child: SizedBox.square(
        dimension: size,
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stack) => BrandMark(size: size),
        ),
      ),
    );
  }
}
