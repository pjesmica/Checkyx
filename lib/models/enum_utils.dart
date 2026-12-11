/// Pronalazi vrednost enuma po imenu (za čitanje iz JSON-a).
/// Ako ime ne postoji, vraća zadatu vrednost.
T enumFromName<T extends Enum>(List<T> values, String? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}
