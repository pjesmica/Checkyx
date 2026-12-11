/// Uloga u okviru firme.
enum UserRole { admin, worker }

extension UserRoleX on UserRole {
  String get label => switch (this) {
        UserRole.admin => 'Administrator',
        UserRole.worker => 'Kontrolor',
      };
}

/// Trenutno prijavljeni korisnik (bez lozinke).
class AppUser {
  const AppUser({
    required this.id,
    required this.orgId,
    required this.orgName,
    required this.email,
    required this.name,
    required this.role,
    this.gate = '',
  });

  final String id;
  final String orgId;
  final String orgName;
  final String email;
  final String name;
  final UserRole role;

  /// Ulaz/kapija na kojoj radi (prikazuje se u istoriji skeniranja).
  final String gate;

  bool get isAdmin => role == UserRole.admin;
}
