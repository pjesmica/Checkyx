/// Firma (kompanija) koja koristi aplikaciju.
/// Svi podaci (baze, barkodovi, istorija, nalozi) vezani su za jednu firmu.
class Organization {
  const Organization({
    required this.id,
    required this.name,
    required this.createdAt,
    this.logoBase64,
    this.iconBase64,
  });

  final String id;
  final String name;
  final DateTime createdAt;

  /// Logo firme (PNG/JPG kodiran u base64), prikazuje se na ekranu skeniranja.
  final String? logoBase64;

  /// Mala kvadratna ikonica firme (gornja traka). Ako je nema, koristi se logo.
  final String? iconBase64;

  /// Kad se postavi novi logo, stara ikonica se briše ([clearLogo] briše oba),
  /// da ikonica ne bi ostala od prethodnog loga.
  Organization copyWith({
    String? name,
    String? logoBase64,
    String? iconBase64,
    bool clearLogo = false,
  }) {
    final logoChanged = clearLogo || logoBase64 != null;
    return Organization(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      logoBase64: clearLogo ? null : (logoBase64 ?? this.logoBase64),
      iconBase64: iconBase64 ?? (logoChanged ? null : this.iconBase64),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        if (logoBase64 != null) 'logo': logoBase64,
        if (iconBase64 != null) 'icon': iconBase64,
      };

  factory Organization.fromJson(Map<String, dynamic> json) {
    return Organization(
      id: json['id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      logoBase64: json['logo'] as String?,
      iconBase64: json['icon'] as String?,
    );
  }
}
