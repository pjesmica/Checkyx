import 'package:flutter/material.dart';

/// Sve boje aplikacije na jednom mestu.
///
/// Zelenu boju brenda menjaš samo ovde (brand / brandBright).
class AppColors {
  /// Zelena brenda na beloj pozadini (dugmad, aktivni elementi, linkovi).
  static const Color brand = Color(0xFF00A650);

  /// Svetla zelena za naglaske (okvir skenera, tamna tema).
  static const Color brandBright = Color(0xFF00E676);

  /// Veoma svetla zelena pozadina (kontejneri, označene stavke).
  static const Color brandSoft = Color(0xFFE3F8EA);

  /// Tamna zelena za tekst na svetlozelenoj pozadini.
  static const Color brandDeep = Color(0xFF005F2E);

  /// Boje ishoda skeniranja.
  static const Color success = Color(0xFF00B85C);
  static const Color danger = Color(0xFFE53935);
  static const Color warning = Color(0xFFF5A300);
  static const Color info = Color(0xFF2979FF);

  /// Pozadine ekrana rezultata (preko celog ekrana).
  static const Color resultValid = Color(0xFF00C853);
  static const Color resultInvalid = Color(0xFFE53935);
  static const Color resultBlocked = Color(0xFF8E1B1B);
  static const Color resultWarning = Color(0xFFFFB300);
  static const Color resultMatch = Color(0xFF00B0C8);

  /// Providna verzija boje (za pozadine znački i ikonica).
  static Color tint(Color color, [double opacity = 0.14]) =>
      color.withAlpha((opacity * 255).round());
}

/// Akcentne boje prilagođene temi: na svetloj pozadini tamnije nijanse,
/// na tamnoj svetlije, da tekst i ikonice uvek imaju dovoljan kontrast.
extension AppSchemeColors on ColorScheme {
  bool get _isDark => brightness == Brightness.dark;

  /// Plava (iskorišćene karte, preostalo, režim skeniranja).
  Color get info => _isDark ? const Color(0xFF6EA8FF) : const Color(0xFF1E63D6);

  /// Narandžasta (upozorenja, duplikati, narukvice).
  Color get warning =>
      _isDark ? const Color(0xFFFFB74D) : const Color(0xFFA35F00);

  /// Ljubičasta (ponovni ulaz).
  Color get accentPurple =>
      _isDark ? const Color(0xFFD59CE3) : const Color(0xFF8E24AA);

  /// Crvena (blokirano, greške).
  Color get danger => _isDark ? const Color(0xFFFF6B6B) : AppColors.danger;
}
