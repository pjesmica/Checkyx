import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../consts/demo_data.dart';
import '../consts/formatters.dart';
import '../models/app_user.dart';
import '../models/event_db.dart';
import '../models/event_settings.dart';
import '../models/scan_log.dart';
import '../models/ticket.dart';
import '../models/validation_outcome.dart';
import '../services/import_parser.dart';
import '../services/webhook_service.dart';

/// Prvi korak uparivanja karte i narukvice: ili karta, ili razlog odbijanja.
class PairingStart {
  const PairingStart({this.ticket, this.error});

  final Ticket? ticket;
  final ValidationOutcome? error;
}

/// Baze događaja, karte, istorija skeniranja i SVA pravila ulaza.
///
/// VIŠE FIRMI: svaki zapis nosi orgId, svako čitanje je filtrirano na firmu
/// prijavljenog korisnika, a svaka izmena proverava da zapis pripada toj firmi.
/// Na backendu se ista pravila rade na serveru (orgId iz JWT-a), jer se
/// provera na klijentu može zaobići.
///
/// Za sada se sve čuva lokalno (shared_preferences). Kada se poveže backend,
/// menjaju se samo metode ovog provajdera; ekrani ostaju isti.
class EventsProvider extends ChangeNotifier {
  EventsProvider(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;
  static const _kEvents = 'cx_events';
  static const _kLogs = 'cx_logs';
  static const _kTicketsPrefix = 'cx_tickets_';
  static const _maxLogs = 3000;
  static int _seq = 0;

  List<EventDb> _events = [];
  final Map<String, List<Ticket>> _tickets = {};
  List<ScanLog> _logs = [];
  String? _orgId;
  String? _activeId;

  // ---------------------------------------------------------------- firma

  /// Poziva se iz ProxyProvider-a kada se promeni prijavljeni korisnik.
  /// Namerno bez notifyListeners (poziva se tokom build faze).
  void setOrg(String? orgId) {
    if (_orgId != orgId) {
      _orgId = orgId;
      _activeId = null;
    }
  }

  bool _inOrg(String orgId) => _orgId != null && orgId == _orgId;

  // ---------------------------------------------------------------- čitanje

  List<EventDb> get events =>
      List.unmodifiable(_events.where((e) => _inOrg(e.orgId)));

  EventDb? eventById(String id) {
    for (final e in _events) {
      if (e.id == id && _inOrg(e.orgId)) return e;
    }
    return null;
  }

  /// Izabrana baza (ili prva ako ništa nije izabrano).
  EventDb? get activeEvent {
    final id = _activeId;
    if (id != null) {
      final e = eventById(id);
      if (e != null) return e;
    }
    final list = events;
    return list.isEmpty ? null : list.first;
  }

  void selectEvent(String id) {
    if (eventById(id) == null) return;
    _activeId = id;
    notifyListeners();
  }

  List<Ticket> _ticketList(String dbId) {
    if (eventById(dbId) == null) return const <Ticket>[];
    return _tickets[dbId] ?? const <Ticket>[];
  }

  List<Ticket> ticketsOf(String dbId) => List.unmodifiable(_ticketList(dbId));

  Ticket? ticketById(String dbId, String ticketId) {
    for (final t in _ticketList(dbId)) {
      if (t.id == ticketId) return t;
    }
    return null;
  }

  /// Pretraga po barkodu, imenu vlasnika, kategoriji ili narukvici.
  List<Ticket> searchTickets(String dbId, String query, {int limit = 30}) {
    final q = query.trim().toLowerCase();
    final list = _ticketList(dbId);
    if (q.isEmpty) return list.take(limit).toList();
    final result = <Ticket>[];
    for (final t in list) {
      if (t.barcode.toLowerCase().contains(q) ||
          t.holderName.toLowerCase().contains(q) ||
          t.tier.toLowerCase().contains(q) ||
          (t.pairedWristband ?? '').toLowerCase().contains(q)) {
        result.add(t);
        if (result.length >= limit) break;
      }
    }
    return result;
  }

  EventStats statsOf(String dbId) {
    final list = _ticketList(dbId);
    var used = 0;
    var blocked = 0;
    for (final t in list) {
      if (t.isUsed) {
        used++;
      } else if (t.isBlocked) {
        blocked++;
      }
    }
    var invalid = 0;
    var scans = 0;
    for (final l in _logs) {
      if (l.dbId != dbId || !_inOrg(l.orgId)) continue;
      scans++;
      if (l.result == ScanResult.invalid) invalid++;
    }
    return EventStats(
      total: list.length,
      used: used,
      blocked: blocked,
      invalidScans: invalid,
      totalScans: scans,
    );
  }

  /// Zbir svih baza firme.
  EventStats get totals {
    var total = 0;
    var used = 0;
    var blocked = 0;
    var invalid = 0;
    var scans = 0;
    for (final e in events) {
      final s = statsOf(e.id);
      total += s.total;
      used += s.used;
      blocked += s.blocked;
      invalid += s.invalidScans;
      scans += s.totalScans;
    }
    return EventStats(
      total: total,
      used: used,
      blocked: blocked,
      invalidScans: invalid,
      totalScans: scans,
    );
  }

  /// Istorija skeniranja firme (najnovije prvo), opciono za jednu bazu.
  List<ScanLog> logs({String? dbId}) => _logs
      .where((l) => _inOrg(l.orgId) && (dbId == null || l.dbId == dbId))
      .toList();

  /// Broj uspešnih ulazaka po satu u danu (0–23) za jednu bazu.
  List<int> hourlyEntries(String dbId) {
    final counts = List<int>.filled(24, 0);
    for (final l in _logs) {
      if (l.dbId != dbId || !_inOrg(l.orgId)) continue;
      if (l.result == ScanResult.valid) counts[l.scannedAt.hour]++;
    }
    return counts;
  }

  // ---------------------------------------------------------------- baze

  /// Pravi novu bazu u firmi prijavljenog korisnika.
  EventDb createEvent({
    required String name,
    String venue = '',
    String description = '',
    String eventDate = '',
    required List<ImportRow> rows,
    PassType defaultPassType = PassType.single,
    int defaultMaxScans = 2,
    String defaultTier = '',
  }) {
    final org = _orgId;
    if (org == null) throw StateError('Nema prijavljene firme.');
    final now = DateTime.now();
    final event = EventDb(
      id: _newId('ev'),
      orgId: org,
      name: name.trim(),
      venue: venue.trim(),
      description: description.trim(),
      eventDate: eventDate.trim(),
      createdAt: now,
      updatedAt: now,
    );
    _events.insert(0, event);
    _tickets[event.id] = [
      for (final row in rows)
        _buildTicket(
          row: row,
          orgId: org,
          dbId: event.id,
          defaultType: defaultPassType,
          defaultMax: defaultMaxScans,
          defaultTier: defaultTier,
        ),
    ];
    _activeId = event.id;
    _commit(events: true, ticketsDbId: event.id);
    return event;
  }

  void updateEventInfo(
    String id, {
    required String name,
    String venue = '',
    String description = '',
    String eventDate = '',
  }) {
    final i = _events.indexWhere((e) => e.id == id && _inOrg(e.orgId));
    if (i == -1) return;
    _events[i] = _events[i].copyWith(
      name: name.trim(),
      venue: venue.trim(),
      description: description.trim(),
      eventDate: eventDate.trim(),
    );
    _commit(events: true);
  }

  void updateSettings(String id, EventSettings settings) {
    final i = _events.indexWhere((e) => e.id == id && _inOrg(e.orgId));
    if (i == -1) return;
    _events[i] = _events[i].copyWith(settings: settings);
    _commit(events: true);
  }

  void deleteEvent(String id) {
    final event = eventById(id);
    if (event == null) return;
    _events.removeWhere((e) => e.id == id && _inOrg(e.orgId));
    _tickets.remove(id);
    _prefs.remove('$_kTicketsPrefix$id');
    if (_activeId == id) _activeId = null;
    _commit(events: true);
  }

  /// Vraća sve karte u stanje "nije skenirana" (istorija ostaje).
  void resetEvent(String id) {
    if (eventById(id) == null) return;
    final list = _tickets[id];
    if (list == null) return;
    _tickets[id] = [for (final t in list) t.reset()];
    _commit(ticketsDbId: id);
  }

  // ---------------------------------------------------------------- karte

  Ticket _buildTicket({
    required ImportRow row,
    required String orgId,
    required String dbId,
    required PassType defaultType,
    required int defaultMax,
    required String defaultTier,
  }) {
    var type = row.passType ?? defaultType;
    final rowMax = row.maxScans;
    if (rowMax != null && rowMax > 1 && type == PassType.single) {
      type = PassType.limitedMulti;
    }
    var max = rowMax ?? defaultMax;
    if (type == PassType.single) max = 1;
    if (type.unlimited) max = 999;
    if (type == PassType.limitedMulti && max < 2) max = 2;
    return Ticket(
      id: _newId('tkt'),
      orgId: orgId,
      dbId: dbId,
      barcode: row.barcode,
      passType: type,
      maxScans: max,
      tier: row.tier.isNotEmpty ? row.tier : defaultTier,
      holderName: row.holder,
      notes: row.notes,
      createdAt: DateTime.now(),
    );
  }

  /// Dodaje nove karte u postojeću bazu. Vraća broj dodatih.
  int appendTickets(
    String dbId,
    List<ImportRow> rows, {
    PassType defaultPassType = PassType.single,
    int defaultMaxScans = 2,
    String defaultTier = '',
  }) {
    final event = eventById(dbId);
    if (event == null) return 0;
    final list = _tickets.putIfAbsent(dbId, () => <Ticket>[]);
    final known = {for (final t in list) t.barcode.toLowerCase()};
    var added = 0;
    for (final row in rows) {
      if (!known.add(row.barcode.toLowerCase())) continue;
      list.add(_buildTicket(
        row: row,
        orgId: event.orgId,
        dbId: dbId,
        defaultType: defaultPassType,
        defaultMax: defaultMaxScans,
        defaultTier: defaultTier,
      ));
      added++;
    }
    if (added > 0) _commit(ticketsDbId: dbId);
    return added;
  }

  /// Vraća poruku greške ili null ako je uspelo.
  String? addTicket(
    String dbId, {
    required String barcode,
    String holderName = '',
    String tier = '',
    PassType passType = PassType.single,
    int maxScans = 2,
  }) {
    final event = eventById(dbId);
    if (event == null) return 'Baza nije pronađena.';
    final code = barcode.trim();
    if (code.length < 2) return 'Unesite barkod (bar 2 znaka).';
    if (_codeTaken(dbId, code)) return 'Ovaj barkod već postoji u bazi.';
    final row = ImportRow(
      barcode: code,
      holder: holderName.trim(),
      tier: tier.trim(),
      passType: passType,
      maxScans: passType == PassType.limitedMulti ? maxScans : null,
    );
    _tickets.putIfAbsent(dbId, () => <Ticket>[]).add(_buildTicket(
          row: row,
          orgId: event.orgId,
          dbId: dbId,
          defaultType: passType,
          defaultMax: maxScans,
          defaultTier: '',
        ));
    _commit(ticketsDbId: dbId);
    return null;
  }

  bool _codeTaken(String dbId, String code, {String? exceptId}) {
    final lower = code.toLowerCase();
    for (final t in _ticketList(dbId)) {
      if (t.id == exceptId) continue;
      if (t.barcode.toLowerCase() == lower) return true;
      if ((t.pairedWristband ?? '').toLowerCase() == lower) return true;
    }
    return false;
  }

  /// Vraća poruku greške ili null ako je uspelo.
  String? updateTicket(
    String dbId,
    String ticketId, {
    required String barcode,
    String holderName = '',
    String tier = '',
    String notes = '',
    required PassType passType,
    int maxScans = 2,
  }) {
    final list = _tickets[dbId];
    if (list == null || eventById(dbId) == null) return 'Baza nije pronađena.';
    final i = list.indexWhere((t) => t.id == ticketId);
    if (i == -1) return 'Karta nije pronađena.';
    final code = barcode.trim();
    if (code.length < 2) return 'Unesite barkod (bar 2 znaka).';
    if (_codeTaken(dbId, code, exceptId: ticketId)) {
      return 'Ovaj barkod već postoji u bazi.';
    }
    var max = maxScans;
    if (passType == PassType.single) max = 1;
    if (passType.unlimited) max = 999;
    if (passType == PassType.limitedMulti && max < 2) max = 2;
    list[i] = list[i].copyWith(
      barcode: code,
      holderName: holderName.trim(),
      tier: tier.trim(),
      notes: notes.trim(),
      passType: passType,
      maxScans: max,
    );
    _commit(ticketsDbId: dbId);
    return null;
  }

  void resetTicket(String dbId, String ticketId) {
    final list = _tickets[dbId];
    if (list == null || eventById(dbId) == null) return;
    final i = list.indexWhere((t) => t.id == ticketId);
    if (i == -1) return;
    list[i] = list[i].reset();
    _commit(ticketsDbId: dbId);
  }

  /// Blokira kartu (sa razlogom) ili je odblokira.
  void toggleBlock(String dbId, String ticketId, {String reason = ''}) {
    final list = _tickets[dbId];
    if (list == null || eventById(dbId) == null) return;
    final i = list.indexWhere((t) => t.id == ticketId);
    if (i == -1) return;
    final t = list[i];
    if (t.isBlocked) {
      list[i] = t.copyWith(
        status: t.scanCount > 0 ? TicketStatus.used : TicketStatus.unused,
        blockedReason: '',
      );
    } else {
      list[i] = t.copyWith(status: TicketStatus.blocked, blockedReason: reason.trim());
    }
    _commit(ticketsDbId: dbId);
  }

  void removeWristband(String dbId, String ticketId) {
    final list = _tickets[dbId];
    if (list == null || eventById(dbId) == null) return;
    final i = list.indexWhere((t) => t.id == ticketId);
    if (i == -1) return;
    list[i] = list[i].copyWith(clearWristband: true);
    _commit(ticketsDbId: dbId);
  }

  void deleteTicket(String dbId, String ticketId) {
    final list = _tickets[dbId];
    if (list == null || eventById(dbId) == null) return;
    list.removeWhere((t) => t.id == ticketId);
    _commit(ticketsDbId: dbId);
  }

  // ---------------------------------------------------------------- validacija

  String? _filterReason(String barcode, EventSettings s) {
    final prefix = s.smartPrefix.trim();
    if (prefix.isNotEmpty && !barcode.startsWith(prefix)) {
      return 'Filter odbija kod: mora počinjati sa "$prefix".';
    }
    final pattern = s.smartRegex.trim();
    if (pattern.isNotEmpty) {
      try {
        if (!RegExp(pattern).hasMatch(barcode)) {
          return 'Filter odbija kod: ne odgovara obrascu "$pattern".';
        }
      } catch (_) {
        // Neispravan regex se ignoriše.
      }
    }
    return null;
  }

  int _indexOf(List<Ticket> list, String barcode) {
    final code = barcode.trim();
    for (var i = 0; i < list.length; i++) {
      if (list[i].barcode == code) return i;
    }
    final lower = code.toLowerCase();
    for (var i = 0; i < list.length; i++) {
      final t = list[i];
      if (t.barcode.toLowerCase() == lower) return i;
      final w = t.pairedWristband;
      if (w != null && w.trim().toLowerCase() == lower) return i;
    }
    return -1;
  }

  String _gateOf(AppUser u) => u.gate.isNotEmpty
      ? u.gate
      : (u.isAdmin ? 'Admin ulaz' : 'Ulaz');

  ScanLog _addLog({
    required EventDb event,
    required String barcode,
    required ScanResult result,
    required AppUser user,
    required String details,
    ServiceWorkflow? workflow,
    ScanningMode? mode,
    Ticket? ticket,
    int? scanCount,
    PostScanData? postScan,
    String compareA = '',
    String compareB = '',
    String wristband = '',
  }) {
    final log = ScanLog(
      id: _newId('log'),
      orgId: event.orgId,
      dbId: event.id,
      eventName: event.name,
      barcode: barcode,
      result: result,
      scannedAt: DateTime.now(),
      userId: user.id,
      userName: user.name.isNotEmpty ? user.name : user.email,
      userEmail: user.email,
      gate: _gateOf(user),
      workflow: workflow,
      mode: mode,
      passType: ticket?.passType,
      scanCount: scanCount ?? ticket?.scanCount,
      details: details,
      postScan: (postScan == null || postScan.isEmpty) ? null : postScan,
      compareA: compareA,
      compareB: compareB,
      wristbandCode: wristband,
    );
    _logs.insert(0, log);
    if (_logs.length > _maxLogs) {
      _logs.removeRange(_maxLogs, _logs.length);
    }
    WebhookService.dispatch(event.settings, log);
    return log;
  }

  ValidationOutcome _notFound(String barcode) {
    return ValidationOutcome(
      result: ScanResult.invalid,
      barcode: barcode.trim(),
      eventName: '',
      timestamp: DateTime.now(),
      details: 'Baza ne postoji ili pripada drugoj firmi.',
    );
  }

  /// Može li karta još da uđe (bez menjanja stanja).
  bool _canEnter(Ticket t, EventSettings s) {
    final count = t.scanCount > 0 ? t.scanCount : (t.isUsed ? 1 : 0);
    switch (t.passType) {
      case PassType.multipass:
      case PassType.staffPass:
        return true;
      case PassType.limitedMulti:
        return count < (t.maxScans > 0 ? t.maxScans : 2);
      case PassType.single:
        return count < 1 || s.allowMultipleScans;
    }
  }

  /// Glavna funkcija: proverava skenirani barkod prema pravilima baze.
  ValidationOutcome validate({
    required String dbId,
    required String barcode,
    required AppUser user,
    PostScanData? postScan,
    ServiceWorkflow? workflow,
    ScanningMode? mode,
  }) {
    final event = eventById(dbId);
    if (event == null) return _notFound(barcode);
    final outcome = _validateCore(
      event,
      barcode,
      user,
      postScan: postScan,
      workflowOverride: workflow,
      mode: mode,
    );
    _commit(ticketsDbId: dbId);
    return outcome;
  }

  ValidationOutcome _validateCore(
    EventDb event,
    String rawBarcode,
    AppUser user, {
    PostScanData? postScan,
    ServiceWorkflow? workflowOverride,
    ScanningMode? mode,
  }) {
    final barcode = rawBarcode.trim();
    final settings = event.settings;
    final workflow = workflowOverride ?? settings.workflow;
    final now = DateTime.now();
    final list = _tickets.putIfAbsent(event.id, () => <Ticket>[]);
    final userName = user.name.isNotEmpty ? user.name : user.email;

    ValidationOutcome outcome(
      ScanResult result, {
      Ticket? ticket,
      String details = '',
      int? scanCount,
      int? maxScans,
      int? remaining,
      bool reentry = false,
      DateTime? originalAt,
      String originalBy = '',
      int? cooldownLeft,
      bool keepOpen = false,
    }) {
      return ValidationOutcome(
        result: result,
        barcode: barcode,
        eventName: event.name,
        timestamp: now,
        ticket: ticket,
        details: details,
        workflow: workflow,
        passType: ticket?.passType,
        scanCount: scanCount,
        maxScans: maxScans,
        remainingScans: remaining,
        isReentry: reentry,
        originalScannedAt: originalAt,
        originalScannedBy: originalBy,
        cooldownSecondsLeft: cooldownLeft,
        postScan: postScan,
        screenMs: settings.resultScreenMs,
        autoAdvance: settings.autoAdvance && !keepOpen,
        scannedBy: user.email,
      );
    }

    void log(ScanResult result, String details, {Ticket? ticket, int? count}) {
      _addLog(
        event: event,
        barcode: barcode,
        result: result,
        user: user,
        details: details,
        workflow: workflow,
        mode: mode,
        ticket: ticket,
        scanCount: count,
        postScan: postScan,
      );
    }

    // 1. Pametni filteri (prefiks / regex)
    final reason = _filterReason(barcode, settings);
    if (reason != null) {
      log(ScanResult.invalid, reason);
      return outcome(ScanResult.invalid, details: reason);
    }

    // 2. Samo evidencija: beleži bilo koji kod, bez provere u bazi
    if (workflow == ServiceWorkflow.recordOnly) {
      final note = postScan?.note ?? '';
      log(
        ScanResult.valid,
        note.isNotEmpty ? 'Samo evidencija: $note' : 'Zabeleženo u evidenciju',
      );
      return outcome(
        ScanResult.valid,
        details: 'Kod je zabeležen u evidenciju (samo evidencija).',
      );
    }

    // 3. Pronalaženje karte (po barkodu ili po uparenoj narukvici)
    final idx = _indexOf(list, barcode);
    if (idx == -1) {
      const d = 'Ovaj barkod ne postoji u izabranoj bazi.';
      log(ScanResult.invalid, d);
      return outcome(ScanResult.invalid, details: d);
    }
    final ticket = list[idx];
    final priorBy = ticket.scannedByEmail.isNotEmpty
        ? ticket.scannedByEmail
        : ticket.scannedByName;
    final currentScans =
        ticket.scanCount > 0 ? ticket.scanCount : (ticket.isUsed ? 1 : 0);
    final limit = ticket.maxScans > 0 ? ticket.maxScans : 2;

    // 4. Samo provera: ne menja stanje karte
    if (workflow == ServiceWorkflow.validateOnly) {
      var result = ScanResult.valid;
      var d = 'Karta postoji u bazi i može da uđe (samo provera, ne troši se).';
      if (ticket.isBlocked) {
        result = ScanResult.blocked;
        d = ticket.blockedReason.isNotEmpty
            ? 'Blokirana: ${ticket.blockedReason}'
            : 'Blokirana: karta je ukinuta ili prijavljena kao izgubljena.';
      } else if (!_canEnter(ticket, settings)) {
        result = ScanResult.alreadyUsed;
        final at = ticket.scannedAt;
        d = 'Već iskorišćena${at != null ? ' u ${formatTime(at)}' : ''} '
            '(ulazaka: $currentScans).';
      }
      log(result, '[Samo provera] $d', ticket: ticket);
      return outcome(
        result,
        ticket: ticket,
        details: d,
        scanCount: currentScans,
        maxScans: ticket.passType == PassType.limitedMulti ? limit : null,
        originalAt: ticket.scannedAt,
        originalBy: priorBy,
      );
    }

    // 5. Blokirana karta
    if (ticket.isBlocked) {
      final d = ticket.blockedReason.isNotEmpty
          ? ticket.blockedReason
          : 'Karta je blokirana (ukinuta ili prijavljena kao izgubljena).';
      log(ScanResult.blocked, 'PRISTUP ODBIJEN: $d', ticket: ticket);
      return outcome(
        ScanResult.blocked,
        ticket: ticket,
        details: d,
        keepOpen: true,
      );
    }

    // 6. Zaštita od brzog ponovnog skeniranja (anti-passback)
    final cooldownMs = settings.cooldownSeconds * 1000;
    final last = ticket.scannedAt;
    if (cooldownMs > 0 && ticket.isUsed && last != null) {
      final since = now.difference(last).inMilliseconds;
      if (since < cooldownMs) {
        final left = ((cooldownMs - since) / 1000).ceil();
        final ago = (since / 1000).round();
        final d = 'Skenirano pre $ago s${priorBy.isNotEmpty ? ' ($priorBy)' : ''}. '
            'Sačekajte još $left s.';
        log(ScanResult.cooldown, 'Cooldown aktivan (još $left s)',
            ticket: ticket);
        return outcome(
          ScanResult.cooldown,
          ticket: ticket,
          details: d,
          scanCount: currentScans,
          originalAt: last,
          originalBy: priorBy,
          cooldownLeft: left,
        );
      }
    }

    Ticket markUsed(int newCount) => ticket.copyWith(
          status: TicketStatus.used,
          scanCount: newCount,
          scannedAt: now,
          scannedByEmail: user.email,
          scannedByName: userName,
        );

    // 7. Višekratna karta i karta za osoblje (neograničeno)
    if (ticket.passType.unlimited) {
      final newCount = currentScans + 1;
      final updated = markUsed(newCount);
      list[idx] = updated;
      final name = ticket.passType == PassType.staffPass
          ? 'Crew karta'
          : 'Višekratna karta';
      log(
        ScanResult.valid,
        '$name: ulazak #$newCount${ticket.tier.isNotEmpty ? ' (${ticket.tier})' : ''}',
        ticket: updated,
        count: newCount,
      );
      return outcome(
        ScanResult.valid,
        ticket: updated,
        details: '$name • ulazak #$newCount • neograničen broj ulazaka',
        scanCount: newCount,
        reentry: currentScans > 0,
      );
    }

    // 8. Karta sa ograničenim brojem ulazaka
    if (ticket.passType == PassType.limitedMulti) {
      if (currentScans >= limit) {
        final d = 'Iskorišćeni su svi ulasci ($currentScans od $limit).';
        log(ScanResult.alreadyUsed, d, ticket: ticket, count: currentScans);
        return outcome(
          ScanResult.alreadyUsed,
          ticket: ticket,
          details: d,
          scanCount: currentScans,
          maxScans: limit,
          remaining: 0,
          originalAt: ticket.scannedAt,
          originalBy: priorBy,
        );
      }
      final newCount = currentScans + 1;
      final remaining = limit - newCount;
      final updated = markUsed(newCount);
      list[idx] = updated;
      log(
        ScanResult.valid,
        'Ulazak $newCount od $limit (preostalo: $remaining)',
        ticket: updated,
        count: newCount,
      );
      return outcome(
        ScanResult.valid,
        ticket: updated,
        details: 'Ulazak $newCount od $limit • preostalo: $remaining',
        scanCount: newCount,
        maxScans: limit,
        remaining: remaining,
        reentry: currentScans > 0,
      );
    }

    // 9. Jednokratna karta
    if (ticket.isUsed || ticket.scanCount >= 1) {
      if (settings.allowMultipleScans) {
        final newCount = currentScans + 1;
        final updated = markUsed(newCount);
        list[idx] = updated;
        log(ScanResult.valid, 'Ponovni ulaz #$newCount (uključeno u bazi)',
            ticket: updated, count: newCount);
        return outcome(
          ScanResult.valid,
          ticket: updated,
          details: 'Ponovni ulaz dozvoljen (ulazak #$newCount)',
          scanCount: newCount,
          reentry: true,
        );
      }
      final at = ticket.scannedAt;
      final d = 'Već skenirana${at != null ? ' u ${formatTime(at)}' : ''}'
          '${priorBy.isNotEmpty ? ' ($priorBy)' : ''}.';
      log(ScanResult.alreadyUsed, d, ticket: ticket, count: currentScans);
      return outcome(
        ScanResult.alreadyUsed,
        ticket: ticket,
        details: 'Duplo skeniranje je blokirano. $d',
        scanCount: currentScans,
        originalAt: at,
        originalBy: priorBy,
      );
    }

    final updated = markUsed(1);
    list[idx] = updated;
    log(
      ScanResult.valid,
      ticket.tier.isNotEmpty
          ? 'Karta overena (${ticket.tier})'
          : 'Karta overena',
      ticket: updated,
      count: 1,
    );
    return outcome(
      ScanResult.valid,
      ticket: updated,
      details: 'Ulaz je dozvoljen, karta je označena kao iskorišćena.',
      scanCount: 1,
    );
  }

  // ---------------------------------------------------------------- narukvice

  /// Korak 1: proverava kartu pre uparivanja sa narukvicom.
  PairingStart startPairing({
    required String dbId,
    required String barcode,
    required AppUser user,
  }) {
    final event = eventById(dbId);
    if (event == null) return PairingStart(error: _notFound(barcode));
    final settings = event.settings;
    final list = _tickets[dbId] ?? const <Ticket>[];
    final code = barcode.trim();
    final idx = _indexOf(list, code);
    final now = DateTime.now();

    ValidationOutcome fail(ScanResult r, String d, {Ticket? ticket, String? wristband}) {
      return ValidationOutcome(
        result: r,
        barcode: code,
        eventName: event.name,
        timestamp: now,
        ticket: ticket,
        details: d,
        pairedWristband: wristband,
        screenMs: settings.resultScreenMs,
        autoAdvance: settings.autoAdvance,
        scannedBy: user.email,
      );
    }

    if (idx == -1) {
      return PairingStart(
        error: fail(ScanResult.invalid,
            'Karta nije pronađena u bazi. Proverite barkod.'),
      );
    }
    final t = list[idx];
    if (t.isBlocked) {
      return PairingStart(
        error: fail(
          ScanResult.blocked,
          t.blockedReason.isNotEmpty ? t.blockedReason : 'Karta je blokirana.',
          ticket: t,
        ),
      );
    }
    final existing = t.pairedWristband;
    if (existing != null && existing.isNotEmpty) {
      return PairingStart(
        error: fail(
          ScanResult.alreadyUsed,
          'Ova karta već ima povezanu narukvicu: "$existing".',
          ticket: t,
          wristband: existing,
        ),
      );
    }
    if (t.isUsed && !settings.allowMultipleScans) {
      final at = t.scannedAt;
      return PairingStart(
        error: fail(
          ScanResult.alreadyUsed,
          'Karta je već iskorišćena${at != null ? ' (ušao u ${formatTime(at)})' : ''}.',
          ticket: t,
        ),
      );
    }
    return PairingStart(ticket: t);
  }

  /// Korak 2: povezuje narukvicu sa kartom i evidentira ulazak.
  ValidationOutcome completePairing({
    required String dbId,
    required String ticketId,
    required String wristbandCode,
    required AppUser user,
  }) {
    final event = eventById(dbId);
    if (event == null) return _notFound(wristbandCode);
    final settings = event.settings;
    final list = _tickets.putIfAbsent(dbId, () => <Ticket>[]);
    final w = wristbandCode.trim();
    final now = DateTime.now();

    ValidationOutcome result(
      ScanResult r,
      String d, {
      Ticket? ticket,
      String? wristband,
      bool pairing = false,
    }) {
      return ValidationOutcome(
        result: r,
        barcode: pairing && ticket != null ? ticket.barcode : w,
        eventName: event.name,
        timestamp: now,
        ticket: ticket,
        details: d,
        pairedWristband: wristband,
        isWristbandPairing: pairing,
        workflow: ServiceWorkflow.validateAndRecord,
        passType: ticket?.passType,
        scanCount: ticket?.scanCount,
        screenMs: settings.resultScreenMs,
        autoAdvance: settings.autoAdvance,
        scannedBy: user.email,
      );
    }

    final idx = list.indexWhere((t) => t.id == ticketId);
    if (idx == -1) {
      return result(ScanResult.invalid, 'Karta nije pronađena u bazi.');
    }
    final ticket = list[idx];
    final lower = w.toLowerCase();

    if (lower == ticket.barcode.toLowerCase()) {
      return result(
        ScanResult.invalid,
        'Narukvica ne sme imati isti kod kao karta. Skenirajte barkod narukvice.',
        ticket: ticket,
      );
    }
    for (final other in list) {
      if (other.id != ticket.id && other.barcode.toLowerCase() == lower) {
        return result(
          ScanResult.invalid,
          'Ovaj kod je barkod druge karte (${other.barcode}), a ne narukvice.',
          ticket: ticket,
        );
      }
      final paired = other.pairedWristband;
      if (settings.preventDuplicateWristbands &&
          other.id != ticket.id &&
          paired != null &&
          paired.trim().toLowerCase() == lower) {
        return result(
          ScanResult.alreadyUsed,
          'Narukvica "$w" je već dodeljena karti ${other.barcode}'
          '${other.holderName.isNotEmpty ? ' (${other.holderName})' : ''}.',
          ticket: ticket,
          wristband: w,
        );
      }
    }
    final current = ticket.pairedWristband;
    if (current != null && current.toLowerCase() != lower) {
      return result(
        ScanResult.alreadyUsed,
        'Karta već ima povezanu narukvicu: "$current".',
        ticket: ticket,
        wristband: current,
      );
    }

    final updated = ticket.copyWith(
      pairedWristband: w,
      wristbandPairedAt: now,
      wristbandPairedBy: user.email,
      status: TicketStatus.used,
      scanCount: ticket.scanCount + 1,
      scannedAt: now,
      scannedByEmail: user.email,
      scannedByName: user.name.isNotEmpty ? user.name : user.email,
    );
    list[idx] = updated;
    _addLog(
      event: event,
      barcode: ticket.barcode,
      result: ScanResult.valid,
      user: user,
      details: 'Karta povezana sa narukvicom: $w',
      workflow: ServiceWorkflow.validateAndRecord,
      mode: ScanningMode.wristbandPairing,
      ticket: updated,
      wristband: w,
    );
    _commit(ticketsDbId: dbId);
    return result(
      ScanResult.valid,
      'Narukvica "$w" je povezana sa kartom.',
      ticket: updated,
      wristband: w,
      pairing: true,
    );
  }

  // ---------------------------------------------------------------- A/B i batch

  /// Poredi dva skenirana koda (A i B).
  ValidationOutcome compareCodes({
    required String dbId,
    required String a,
    required String b,
    required AppUser user,
    PostScanData? postScan,
  }) {
    final event = eventById(dbId);
    if (event == null) return _notFound(b);
    final codeA = a.trim();
    final codeB = b.trim();
    final isMatch = codeA.toLowerCase() == codeB.toLowerCase();
    final result = isMatch ? ScanResult.match : ScanResult.mismatch;
    final details = isMatch
        ? 'Kodovi se poklapaju: "$codeA" = "$codeB".'
        : 'Kodovi se NE poklapaju: "$codeB" nije isto što i "$codeA".';
    _addLog(
      event: event,
      barcode: codeB,
      result: result,
      user: user,
      details: details,
      mode: ScanningMode.abCompare,
      postScan: postScan,
      compareA: codeA,
      compareB: codeB,
    );
    _commit();
    return ValidationOutcome(
      result: result,
      barcode: codeB,
      eventName: event.name,
      timestamp: DateTime.now(),
      details: details,
      compareA: codeA,
      compareB: codeB,
      postScan: postScan,
      screenMs: event.settings.resultScreenMs,
      autoAdvance: event.settings.autoAdvance,
      scannedBy: user.email,
    );
  }

  /// Proverava ceo spisak skeniranih kodova odjednom.
  ValidationOutcome validateBatch({
    required String dbId,
    required List<String> codes,
    required AppUser user,
    ServiceWorkflow? workflow,
  }) {
    final event = eventById(dbId);
    if (event == null) return _notFound('BATCH');
    var valid = 0;
    var used = 0;
    var invalid = 0;
    var blocked = 0;
    for (final code in codes) {
      final o = _validateCore(
        event,
        code,
        user,
        workflowOverride: workflow,
        mode: ScanningMode.batch,
      );
      switch (o.result) {
        case ScanResult.valid:
        case ScanResult.match:
          valid++;
        case ScanResult.alreadyUsed:
        case ScanResult.cooldown:
          used++;
        case ScanResult.blocked:
          blocked++;
        case ScanResult.invalid:
        case ScanResult.mismatch:
          invalid++;
      }
    }
    _commit(ticketsDbId: dbId);
    final allGood = used + invalid + blocked == 0;
    return ValidationOutcome(
      result: allGood ? ScanResult.valid : ScanResult.invalid,
      barcode: 'BATCH (${codes.length})',
      eventName: event.name,
      timestamp: DateTime.now(),
      details: 'Provereno ${codes.length}: $valid važećih • $used već '
          'iskorišćenih • $invalid nepoznatih • $blocked blokiranih.',
      workflow: workflow ?? event.settings.workflow,
      screenMs: 3000,
      autoAdvance: false,
      scannedBy: user.email,
      batchSummary: BatchSummary(
        total: codes.length,
        valid: valid,
        alreadyUsed: used,
        invalid: invalid,
        blocked: blocked,
      ),
    );
  }

  // ---------------------------------------------------------------- istorija i izvoz

  /// Briše istoriju jedne baze (samo svoje firme).
  void clearLogs(String dbId) {
    if (eventById(dbId) == null) return;
    _logs.removeWhere((l) => l.dbId == dbId && _inOrg(l.orgId));
    _commit();
  }

  static String _csvCell(String v) {
    if (v.contains(',') || v.contains('"') || v.contains('\n') || v.contains(';')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  /// Spisak karata kao CSV (može se uvesti nazad u aplikaciju).
  String exportTicketsCsv(String dbId) {
    final b = StringBuffer(
      'barkod,kategorija,ime,vrsta,broj_ulazaka,status,skenirano,vreme,skenirao,narukvica,napomena\n',
    );
    for (final t in _ticketList(dbId)) {
      b.writeln([
        t.barcode,
        t.tier,
        t.holderName,
        switch (t.passType) {
          PassType.single => 'single',
          PassType.multipass => 'multipass',
          PassType.limitedMulti => 'limited',
          PassType.staffPass => 'staff',
        },
        t.maxScans.toString(),
        t.status.label,
        t.scanCount.toString(),
        t.scannedAt == null ? '' : formatDateTime(t.scannedAt!),
        t.scannedByEmail,
        t.pairedWristband ?? '',
        t.notes,
      ].map(_csvCell).join(','));
    }
    return b.toString();
  }

  /// Istorija skeniranja kao CSV.
  static String logsToCsv(List<ScanLog> logs) {
    final b = StringBuffer('vreme,baza,barkod,ishod,skenirao,ulaz,detalji\n');
    for (final l in logs) {
      b.writeln([
        formatDateTime(l.scannedAt),
        l.eventName,
        l.barcode,
        l.result.label,
        l.userEmail,
        l.gate,
        l.details,
      ].map(_csvCell).join(','));
    }
    return b.toString();
  }

  // ---------------------------------------------------------------- čuvanje

  String _newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  void _commit({bool events = false, String? ticketsDbId}) {
    _saveLogs();
    if (events) _saveEvents();
    if (ticketsDbId != null) _saveTickets(ticketsDbId);
    notifyListeners();
  }

  void _saveEvents() {
    _prefs.setString(_kEvents, jsonEncode(_events.map((e) => e.toJson()).toList()));
  }

  void _saveLogs() {
    _prefs.setString(_kLogs, jsonEncode(_logs.map((e) => e.toJson()).toList()));
  }

  void _saveTickets(String dbId) {
    final list = _tickets[dbId];
    if (list == null) return;
    _prefs.setString(
      '$_kTicketsPrefix$dbId',
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  void _load() {
    final rawEvents = _prefs.getString(_kEvents);
    if (rawEvents == null) {
      _seedDemo();
      return;
    }
    try {
      _events = (jsonDecode(rawEvents) as List)
          .map((e) => EventDb.fromJson(e as Map<String, dynamic>))
          .toList();
      for (final e in _events) {
        final raw = _prefs.getString('$_kTicketsPrefix${e.id}');
        _tickets[e.id] = raw == null
            ? <Ticket>[]
            : (jsonDecode(raw) as List)
                .map((t) => Ticket.fromJson(t as Map<String, dynamic>))
                .toList();
      }
      _logs = (jsonDecode(_prefs.getString(_kLogs) ?? '[]') as List)
          .map((e) => ScanLog.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      _tickets.clear();
      _seedDemo();
    }
  }

  // ---------------------------------------------------------------- demo

  /// Demo podaci pri prvom pokretanju: baze za dve probne firme.
  /// Obriši ovu metodu kada se poveže backend.
  void _seedDemo() {
    _events = [];
    _tickets.clear();
    _logs = [];

    _seedEvent(
      orgId: DemoData.auroraId,
      name: 'Letnji festival',
      venue: 'Ušće, Beograd',
      description: 'Glavna pozornica, dan 1',
      prefix: 'AUR',
      daysAhead: 14,
    );
    _seedEvent(
      orgId: DemoData.auroraId,
      name: 'Koncert sa narukvicama',
      venue: 'Sava Centar',
      description: 'Karta se prvo skenira, pa se uparuje sa narukvicom.',
      prefix: 'AURB',
      daysAhead: 30,
      settings: const EventSettings(
        wristbandPairingEnabled: true,
        defaultMode: ScanningMode.wristbandPairing,
      ),
      small: true,
    );
    _seedEvent(
      orgId: DemoData.novaId,
      name: 'Košarkaška utakmica',
      venue: 'Nova Arena',
      description: 'Redovno prvenstvo',
      prefix: 'NOVA',
      daysAhead: 7,
    );
    _seedEvent(
      orgId: DemoData.novaId,
      name: 'Evidencija prisustva',
      venue: 'Glavni ulaz',
      description: 'Beleži bilo koji kod, bez provere u bazi.',
      prefix: 'NOVAE',
      daysAhead: 0,
      settings: const EventSettings(workflow: ServiceWorkflow.recordOnly),
      small: true,
    );

    _logs.sort((a, b) => b.scannedAt.compareTo(a.scannedAt));
    _saveEvents();
    _saveLogs();
    for (final e in _events) {
      _saveTickets(e.id);
    }
  }

  void _seedEvent({
    required String orgId,
    required String name,
    required String venue,
    required String description,
    required String prefix,
    required int daysAhead,
    EventSettings settings = const EventSettings(),
    bool small = false,
  }) {
    const holders = [
      'Marko Marković',
      'Ana Jovanović',
      'Nikola Petrović',
      'Jelena Đorđević',
      'Stefan Ilić',
      'Milica Nikolić',
      'Petar Stanković',
      'Teodora Lazić',
      'Luka Simić',
      'Sara Pavlović',
    ];
    final now = DateTime.now();
    final date = now.add(Duration(days: daysAhead));
    final dateText =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final event = EventDb(
      id: _newId('ev'),
      orgId: orgId,
      name: name,
      venue: venue,
      description: description,
      eventDate: dateText,
      settings: settings,
      createdAt: now,
      updatedAt: now,
    );

    final tickets = <Ticket>[];
    Ticket make(
      String code, {
      PassType type = PassType.single,
      int max = 1,
      String tier = 'Standard',
      String holder = '',
      TicketStatus status = TicketStatus.unused,
      String blockedReason = '',
    }) {
      return Ticket(
        id: _newId('tkt'),
        orgId: orgId,
        dbId: event.id,
        barcode: code,
        passType: type,
        maxScans: max,
        tier: tier,
        holderName: holder,
        status: status,
        blockedReason: blockedReason,
        scanCount: 0,
        createdAt: now,
      );
    }

    final singles = small ? 8 : 24;
    for (var i = 1; i <= singles; i++) {
      tickets.add(make(
        '$prefix-${i.toString().padLeft(4, '0')}',
        holder: holders[(i - 1) % holders.length],
        tier: i % 5 == 0 ? 'Tribina' : 'Standard',
      ));
    }
    if (!small) {
      for (var i = 1; i <= 3; i++) {
        tickets.add(make(
          '$prefix-VIP-${i.toString().padLeft(3, '0')}',
          type: PassType.multipass,
          max: 999,
          tier: 'VIP',
          holder: holders[(i + 2) % holders.length],
        ));
      }
      for (var i = 1; i <= 3; i++) {
        tickets.add(make(
          '$prefix-2D-${i.toString().padLeft(3, '0')}',
          type: PassType.limitedMulti,
          max: 2,
          tier: '2-dnevna',
          holder: holders[(i + 5) % holders.length],
        ));
      }
      for (var i = 1; i <= 2; i++) {
        tickets.add(make(
          '$prefix-CREW-${i.toString().padLeft(2, '0')}',
          type: PassType.staffPass,
          max: 999,
          tier: 'Organizacija',
        ));
      }
      tickets.add(make(
        '$prefix-BLOCK-001',
        tier: 'Standard',
        holder: 'Izgubljena karta',
        status: TicketStatus.blocked,
        blockedReason: 'Prijavljena kao izgubljena',
      ));
    }

    // Nekoliko već skeniranih karata, da dashboard odmah ima šta da prikaže.
    if (settings.workflow != ServiceWorkflow.recordOnly && tickets.length > 4) {
      final worker = DemoData.logins.firstWhere(
        (d) => d.orgId == orgId && d.role == UserRole.worker,
        orElse: () => DemoData.logins.first,
      );
      for (var i = 0; i < 4; i++) {
        final at = now.subtract(Duration(minutes: 12 + i * 9));
        tickets[i] = tickets[i].copyWith(
          status: TicketStatus.used,
          scanCount: 1,
          scannedAt: at,
          scannedByEmail: worker.email,
          scannedByName: worker.name,
        );
        _logs.add(ScanLog(
          id: _newId('log'),
          orgId: orgId,
          dbId: event.id,
          eventName: event.name,
          barcode: tickets[i].barcode,
          result: ScanResult.valid,
          scannedAt: at,
          userId: 'demo',
          userName: worker.name,
          userEmail: worker.email,
          gate: 'Ulaz 1',
          workflow: ServiceWorkflow.validateAndRecord,
          mode: ScanningMode.framing,
          passType: PassType.single,
          scanCount: 1,
          details: 'Karta overena',
        ));
      }
    }

    _events.add(event);
    _tickets[event.id] = tickets;
  }
}
