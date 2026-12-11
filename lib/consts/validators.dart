/// Validacije za forme (isti pristup kao MyValidators u Skriptarnici).
class Validators {
  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Unesite email adresu';
    if (!RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
        .hasMatch(v)) {
      return 'Unesite ispravnu email adresu';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Unesite lozinku';
    return null;
  }

  static String? notEmpty(String? value, String message) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  /// Najmanje 8 znakova, malo i veliko slovo, cifra i specijalni znak.
  static String? strongPassword(String? value) {
    final v = value ?? '';
    if (v.length < 8) return 'Lozinka mora imati najmanje 8 znakova';
    if (!RegExp(r'[a-z]').hasMatch(v)) return 'Dodajte bar jedno malo slovo';
    if (!RegExp(r'[A-Z]').hasMatch(v)) return 'Dodajte bar jedno veliko slovo';
    if (!RegExp(r'[0-9]').hasMatch(v)) return 'Dodajte bar jednu cifru';
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(v)) {
      return 'Dodajte bar jedan specijalni znak';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value != original) return 'Lozinke se ne poklapaju';
    return null;
  }

  static String? positiveInt(String? value) {
    final n = int.tryParse((value ?? '').trim());
    if (n == null || n < 1) return 'Unesite broj veći od 0';
    if (n > 999) return 'Najviše 999';
    return null;
  }
}
