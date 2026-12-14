import 'package:flutter/material.dart';

/// Sve boje aplikacije na jednom mestu.
///
/// Zelenu boju brenda menjaš samo ovde (brand / brandBright).
class AppColors {
  /// Zelena brenda, iz loga (#00A650), malo zatamnjena da beli tekst na dugmadi bude čitljiv.
  static const Color brand = Color(0xFF008A45);

  /// Svetlija zelena za crnu pozadinu skenera (okvir, dugme na kameri).
  static const Color brandBright = Color(0xFF00B85A);

  /// Veoma svetla zelena pozadina (označene stavke).
  static const Color brandSoft = Color(0xFFE2F2E8);

  /// Tamna zelena za tekst na svetlozelenoj pozadini.
  static const Color brandDeep = Color(0xFF005A2C);

  /// Neutralne boje: topla "papirna" pozadina, mastilo i tanke linije.
  static const Color paper = Color(0xFFF5F4F0);
  static const Color ink = Color(0xFF1C1B19);
  static const Color muted = Color(0xFF6B6862);
  static const Color line = Color(0xFFE2DFD8);

  /// Boje ishoda skeniranja.
  static const Color success = Color(0xFF23824F);
  static const Color danger = Color(0xFFC23B2E);
  static const Color warning = Color(0xFFB7791F);
  static const Color info = Color(0xFF2F5D9E);

  /// Pozadine ekrana rezultata (preko celog ekrana).
  static const Color resultValid = Color(0xFF1F8A4F);
  static const Color resultInvalid = Color(0xFFC8362A);
  static const Color resultBlocked = Color(0xFF7A1F1A);
  static const Color resultWarning = Color(0xFFD9961A);
  static const Color resultMatch = Color(0xFF1F7F8C);

  /// Providna verzija boje (za pozadine znački i ikonica).
  static Color tint(Color color, [double opacity = 0.10]) =>
      color.withAlpha((opacity * 255).round());
}

/// Akcentne boje (tamnije nijanse, da tekst i ikonice imaju dovoljan kontrast
/// na svetloj pozadini).
extension AppSchemeColors on ColorScheme {
  /// Plava (iskorišćene karte, preostalo, režim skeniranja).
  Color get info => AppColors.info;

  /// Narandžasta (upozorenja, duplikati, narukvice).
  Color get warning => const Color(0xFF94600F);

  /// Ljubičasta (ponovni ulaz).
  Color get accentPurple => const Color(0xFF6E3F86);

  /// Crvena (blokirano, greške).
  Color get danger => AppColors.danger;
}
