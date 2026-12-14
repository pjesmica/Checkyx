/// Firma (kompanija) koja koristi aplikaciju.
/// Svi podaci (baze, barkodovi, istorija, nalozi) vezani su za jednu firmu.
class Organization {
  const Organization({
    required this.id,
    required this.name,
    required this.createdAt,
    this.logoBase64,
  });

  final String id;
  final String name;
  final DateTime createdAt;

  /// Logo firme (PNG/JPG kodiran u base64), prikazuje se na ekranu skeniranja.
  final String? logoBase64;

  Organization copyWith({String? name, String? logoBase64, bool clearLogo = false}) {
    return Organization(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      logoBase64: clearLogo ? null : (logoBase64 ?? this.logoBase64),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        if (logoBase64 != null) 'logo': logoBase64,
      };

  factory Organization.fromJson(Map<String, dynamic> json) {
    return Organization(
      id: json['id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      logoBase64: json['logo'] as String?,
    );
  }
}
