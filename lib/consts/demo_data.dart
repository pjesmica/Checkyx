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

/// Dve probne organizacije, da se vidi da jedna ne vidi podatke druge.
/// Obriši ovaj fajl (i seed metode) kada se poveže backend.
class DemoData {
  /// Kad se demo podaci promene, povećaj broj: pri sledećem pokretanju
  /// stari lokalni podaci se brišu i pravi se nov demo.
  static const version = 3;

  static const arenaId = 'org-arena-cineplex';
  static const snpId = 'org-snp';
  static const arenaName = 'Arena Cineplex';
  static const snpName = 'Srpsko narodno pozorište';

  /// Logo (pozadina ekrana za skeniranje) i ikonica (gornja traka) za svaku
  /// demo organizaciju. Učitavaju se iz assets/demo/ pri pokretanju.
  static const logoAssets = <String, ({String logo, String icon})>{
    arenaId: (
      logo: 'assets/demo/arena_logo.png',
      icon: 'assets/demo/arena_icon.png',
    ),
    snpId: (
      logo: 'assets/demo/snp_logo.png',
      icon: 'assets/demo/snp_icon.png',
    ),
  };

  /// Nalozi prikazani na ekranu za prijavu: po jedan admin i jedan radnik
  /// za svaku organizaciju. Ostali nalozi postoje, ali se ne prikazuju.
  static List<DemoLogin> get shownLogins {
    final seen = <String>{};
    return [
      for (final d in logins)
        if (seen.add('${d.orgId}/${d.role.name}')) d,
    ];
  }

  static const logins = <DemoLogin>[
    DemoLogin(
      orgId: arenaId,
      orgName: arenaName,
      name: 'Admin1',
      role: UserRole.admin,
      email: 'admin1@arenacineplex.demo',
      password: 'Admin123!',
    ),
    DemoLogin(
      orgId: arenaId,
      orgName: arenaName,
      name: 'Admin2',
      role: UserRole.admin,
      email: 'admin2@arenacineplex.demo',
      password: 'Admin123!',
    ),
    DemoLogin(
      orgId: arenaId,
      orgName: arenaName,
      name: 'AC1',
      role: UserRole.worker,
      email: 'ac1@arenacineplex.demo',
      password: 'Radnik123!',
    ),
    DemoLogin(
      orgId: arenaId,
      orgName: arenaName,
      name: 'AC2',
      role: UserRole.worker,
      email: 'ac2@arenacineplex.demo',
      password: 'Radnik123!',
    ),
    DemoLogin(
      orgId: arenaId,
      orgName: arenaName,
      name: 'AC3',
      role: UserRole.worker,
      email: 'ac3@arenacineplex.demo',
      password: 'Radnik123!',
    ),
    DemoLogin(
      orgId: arenaId,
      orgName: arenaName,
      name: 'AC4',
      role: UserRole.worker,
      email: 'ac4@arenacineplex.demo',
      password: 'Radnik123!',
    ),
    DemoLogin(
      orgId: arenaId,
      orgName: arenaName,
      name: 'AC5',
      role: UserRole.worker,
      email: 'ac5@arenacineplex.demo',
      password: 'Radnik123!',
    ),
    DemoLogin(
      orgId: snpId,
      orgName: snpName,
      name: 'Administrator',
      role: UserRole.admin,
      email: 'administrator@snp.demo',
      password: 'Admin123!',
    ),
    DemoLogin(
      orgId: snpId,
      orgName: snpName,
      name: 'SNP1',
      role: UserRole.worker,
      email: 'snp1@snp.demo',
      password: 'Radnik123!',
    ),
    DemoLogin(
      orgId: snpId,
      orgName: snpName,
      name: 'SNP2',
      role: UserRole.worker,
      email: 'snp2@snp.demo',
      password: 'Radnik123!',
    ),
    DemoLogin(
      orgId: snpId,
      orgName: snpName,
      name: 'SNP3',
      role: UserRole.worker,
      email: 'snp3@snp.demo',
      password: 'Radnik123!',
    ),
  ];
}
