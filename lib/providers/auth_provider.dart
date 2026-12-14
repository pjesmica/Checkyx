import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../consts/demo_data.dart';
import '../models/account.dart';
import '../models/app_user.dart';
import '../models/organization.dart';

/// Firme, nalozi i prijava.
///
/// Sve se za sada čuva lokalno. Na backendu ista pravila važe na serveru:
/// orgId dolazi iz JWT tokena (nikad od klijenta), a svaka metoda koja menja
/// naloge proverava da je pozivalac administrator ISTE firme.
class AuthProvider extends ChangeNotifier {
  /// [demoLogos]: logo i ikonica demo organizacija (base64), po id-u firme.
  AuthProvider(this._prefs, {this.demoLogos = const {}}) {
    _load();
  }

  final Map<String, ({String logo, String icon})> demoLogos;

  final SharedPreferences _prefs;
  static const _kOrgs = 'orgs';
  static const _kAccounts = 'accounts';
  static const _kSession = 'session_user_id';
  static int _seq = 0;

  List<Organization> _orgs = [];
  List<Account> _accounts = [];
  Account? _current;

  bool get isLoggedIn => _current != null;
  bool get isAdmin => _current?.role == UserRole.admin;

  AppUser? get user {
    final a = _current;
    if (a == null) return null;
    return AppUser(
      id: a.id,
      orgId: a.orgId,
      orgName: organization?.name ?? '',
      email: a.email,
      name: a.name,
      role: a.role,
      gate: a.gate,
    );
  }

  Organization? get organization {
    final a = _current;
    if (a == null) return null;
    for (final o in _orgs) {
      if (o.id == a.orgId) return o;
    }
    return null;
  }

  /// Nalozi firme. Vraća se prazna lista svima osim administratoru.
  List<Account> get employees {
    final a = _current;
    if (a == null || a.role != UserRole.admin) return const [];
    return _accounts.where((x) => x.orgId == a.orgId).toList();
  }

  // ---------------------------------------------------------------- prijava

  /// Vraća poruku greške ili null ako je uspelo.
  Future<String?> login(String email, String password) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final e = _normalize(email);
    final account = _accounts.where((a) => a.email == e).firstOrNull;
    // Ista poruka za nepostojeći email i pogrešnu lozinku.
    if (account == null ||
        _hash(password, account.salt) != account.passwordHash) {
      return 'Pogrešan email ili lozinka.';
    }
    _current = account;
    _prefs.setString(_kSession, account.id);
    notifyListeners();
    return null;
  }

  void logout() {
    _current = null;
    _prefs.remove(_kSession);
    notifyListeners();
  }

  // ---------------------------------------------------------------- firma

  /// Registruje novu firmu; prvi nalog postaje njen administrator
  /// i odmah je prijavljen. Vraća poruku greške ili null.
  Future<String?> registerOrganization({
    required String orgName,
    required String adminName,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final e = _normalize(email);
    if (_emailTaken(e)) return 'Nalog sa ovim emailom već postoji.';

    final org = Organization(
      id: _newId('org'),
      name: orgName.trim(),
      createdAt: DateTime.now(),
    );
    final admin = _buildAccount(
      orgId: org.id,
      name: adminName,
      email: e,
      password: password,
      role: UserRole.admin,
    );
    _orgs.add(org);
    _accounts.add(admin);
    _current = admin;
    _prefs.setString(_kSession, admin.id);
    _save();
    notifyListeners();
    return null;
  }

  String? renameOrganization(String name) {
    final a = _requireAdmin();
    if (a == null) return 'Nemate dozvolu.';
    if (name.trim().isEmpty) return 'Unesite naziv firme.';
    final i = _orgs.indexWhere((o) => o.id == a.orgId);
    if (i == -1) return 'Firma nije pronađena.';
    _orgs[i] = _orgs[i].copyWith(name: name.trim());
    _save();
    notifyListeners();
    return null;
  }

  /// Postavlja logo firme; [bytes] null briše logo.
  String? setOrganizationLogo(Uint8List? bytes) {
    final a = _requireAdmin();
    if (a == null) return 'Nemate dozvolu.';
    final i = _orgs.indexWhere((o) => o.id == a.orgId);
    if (i == -1) return 'Firma nije pronađena.';
    _orgs[i] = bytes == null
        ? _orgs[i].copyWith(clearLogo: true)
        : _orgs[i].copyWith(logoBase64: base64Encode(bytes));
    _save();
    notifyListeners();
    return null;
  }

  // ---------------------------------------------------------------- zaposleni

  String? addEmployee({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String gate = '',
  }) {
    final admin = _requireAdmin();
    if (admin == null) return 'Nemate dozvolu.';
    final e = _normalize(email);
    if (_emailTaken(e)) return 'Nalog sa ovim emailom već postoji.';
    _accounts.add(_buildAccount(
      orgId: admin.orgId, // uvek firma administratora, nikad iz forme
      name: name,
      email: e,
      password: password,
      role: role,
      gate: gate,
    ));
    _save();
    notifyListeners();
    return null;
  }

  String? removeEmployee(String id) {
    final admin = _requireAdmin();
    if (admin == null) return 'Nemate dozvolu.';
    if (id == admin.id) return 'Ne možete obrisati sopstveni nalog.';
    final i = _accounts.indexWhere((a) => a.id == id && a.orgId == admin.orgId);
    if (i == -1) return 'Nalog nije pronađen.';
    _accounts.removeAt(i);
    _save();
    notifyListeners();
    return null;
  }

  String? resetPassword(String id, String newPassword) {
    final admin = _requireAdmin();
    if (admin == null) return 'Nemate dozvolu.';
    final i = _accounts.indexWhere((a) => a.id == id && a.orgId == admin.orgId);
    if (i == -1) return 'Nalog nije pronađen.';
    final salt = _newSalt();
    _accounts[i] = _accounts[i]
        .copyWith(salt: salt, passwordHash: _hash(newPassword, salt));
    _save();
    notifyListeners();
    return null;
  }

  // ---------------------------------------------------------------- pomoćno

  /// Vraća trenutni nalog samo ako je administrator (provera na svakom pozivu).
  Account? _requireAdmin() {
    final a = _current;
    if (a == null || a.role != UserRole.admin) return null;
    return a;
  }

  String _normalize(String email) => email.trim().toLowerCase();

  bool _emailTaken(String normalizedEmail) =>
      _accounts.any((a) => a.email == normalizedEmail);

  Account _buildAccount({
    required String orgId,
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String gate = '',
  }) {
    final salt = _newSalt();
    return Account(
      id: _newId('acc'),
      orgId: orgId,
      name: name.trim(),
      email: email,
      passwordHash: _hash(password, salt),
      salt: salt,
      role: role,
      gate: gate,
      createdAt: DateTime.now(),
    );
  }

  String _newSalt() {
    final rnd = Random.secure();
    return base64UrlEncode(List<int>.generate(16, (_) => rnd.nextInt(256)));
  }

  /// Samo za lokalnu demonstraciju. Backend treba da koristi bcrypt/argon2.
  String _hash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  String _newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  // ---------------------------------------------------------------- čuvanje

  void _save() {
    _prefs.setString(_kOrgs, jsonEncode(_orgs.map((e) => e.toJson()).toList()));
    _prefs.setString(
        _kAccounts, jsonEncode(_accounts.map((e) => e.toJson()).toList()));
  }

  void _load() {
    final rawAccounts = _prefs.getString(_kAccounts);
    if (rawAccounts == null) {
      _seedDemo();
      return;
    }
    try {
      _orgs = (jsonDecode(_prefs.getString(_kOrgs) ?? '[]') as List)
          .map((e) => Organization.fromJson(e as Map<String, dynamic>))
          .toList();
      _accounts = (jsonDecode(rawAccounts) as List)
          .map((e) => Account.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      _seedDemo();
      return;
    }
    final sessionId = _prefs.getString(_kSession);
    if (sessionId != null) {
      _current = _accounts.where((a) => a.id == sessionId).firstOrNull;
    }
  }

  void _seedDemo() {
    final now = DateTime.now();
    _orgs = [
      for (final (id, name) in [
        (DemoData.arenaId, DemoData.arenaName),
        (DemoData.snpId, DemoData.snpName),
      ])
        Organization(
          id: id,
          name: name,
          createdAt: now,
          logoBase64: demoLogos[id]?.logo,
          iconBase64: demoLogos[id]?.icon,
        ),
    ];
    _accounts = [
      for (final d in DemoData.logins)
        _buildAccount(
          orgId: d.orgId,
          name: d.name,
          email: d.email,
          password: d.password,
          role: d.role,
        ),
    ];
    _current = null;
    _prefs.remove(_kSession);
    _save();
  }
}
