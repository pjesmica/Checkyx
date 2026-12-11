import '../models/app_user.dart';

/// Demo nalog koji se prikazuje na ekranu za prijavu.
class DemoLogin {
  const DemoLogin({
    required this.orgId,
    required this.orgName,
    required this.name,
    required this.role,
    required this.email,
    required this.password,
  });

  final String orgId;
  final String orgName;
  final String name;
  final UserRole role;
  final String email;
  final String password;
}

/// Dve probne firme, da se vidi da jedna ne vidi podatke druge.
/// Obriši ovaj fajl (i seed metode) kada se poveže backend.
class DemoData {
  static const auroraId = 'org-aurora';
  static const novaId = 'org-nova';
  static const auroraName = 'Aurora Events';
  static const novaName = 'Nova Arena';

  static const logins = <DemoLogin>[
    DemoLogin(
      orgId: auroraId,
      orgName: auroraName,
      name: 'Ana Admin',
      role: UserRole.admin,
      email: 'admin@aurora.demo',
      password: 'Admin123!',
    ),
    DemoLogin(
      orgId: auroraId,
      orgName: auroraName,
      name: 'Marko Kontrolor',
      role: UserRole.worker,
      email: 'radnik@aurora.demo',
      password: 'Radnik123!',
    ),
    DemoLogin(
      orgId: novaId,
      orgName: novaName,
      name: 'Nina Admin',
      role: UserRole.admin,
      email: 'admin@nova.demo',
      password: 'Admin123!',
    ),
    DemoLogin(
      orgId: novaId,
      orgName: novaName,
      name: 'Luka Kontrolor',
      role: UserRole.worker,
      email: 'radnik@nova.demo',
      password: 'Radnik123!',
    ),
  ];
}
