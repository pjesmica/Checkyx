import 'app_user.dart';

/// Nalog u bazi (administrator firme ili kontrolor).
/// Lozinka se nikad ne čuva u čistom obliku, samo salt + heš.
class Account {
  const Account({
    required this.id,
    required this.orgId,
    required this.name,
    required this.email,
    required this.passwordHash,
    required this.salt,
    required this.role,
    this.gate = '',
    required this.createdAt,
  });

  final String id;
  final String orgId;
  final String name;
  final String email;
  final String passwordHash;
  final String salt;
  final UserRole role;
  final String gate;
  final DateTime createdAt;

  Account copyWith({String? passwordHash, String? salt}) {
    return Account(
      id: id,
      orgId: orgId,
      name: name,
      email: email,
      passwordHash: passwordHash ?? this.passwordHash,
      salt: salt ?? this.salt,
      role: role,
      gate: gate,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'orgId': orgId,
        'name': name,
        'email': email,
        'passwordHash': passwordHash,
        'salt': salt,
        'role': role.name,
        'gate': gate,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      id: json['id'] as String,
      orgId: json['orgId'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      passwordHash: json['passwordHash'] as String,
      salt: json['salt'] as String,
      role: UserRole.values.byName(json['role'] as String),
      gate: (json['gate'] as String?) ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
