import 'package:flutter/material.dart';

import 'enum_utils.dart';

enum TicketStatus { unused, used, blocked }

extension TicketStatusX on TicketStatus {
  String get label => switch (this) {
        TicketStatus.unused => 'Neiskorišćena',
        TicketStatus.used => 'Iskorišćena',
        TicketStatus.blocked => 'Blokirana',
      };
}

/// Vrsta karte: koliko puta sme da uđe.
enum PassType { single, multipass, limitedMulti, staffPass }

extension PassTypeX on PassType {
  String get label => switch (this) {
        PassType.single => 'Jednokratna',
        PassType.multipass => 'Višekratna (∞)',
        PassType.limitedMulti => 'Ograničen broj',
        PassType.staffPass => 'Osoblje / crew',
      };

  String get shortLabel => switch (this) {
        PassType.single => '1x',
        PassType.multipass => '∞',
        PassType.limitedMulti => 'Limit',
        PassType.staffPass => 'Crew',
      };

  String get description => switch (this) {
        PassType.single => 'Jedan ulazak',
        PassType.multipass => 'Neograničen broj ulazaka',
        PassType.limitedMulti => 'Zadati broj ulazaka',
        PassType.staffPass => 'Neograničen pristup za organizatore',
      };

  IconData get icon => switch (this) {
        PassType.single => Icons.looks_one_outlined,
        PassType.multipass => Icons.all_inclusive_rounded,
        PassType.limitedMulti => Icons.pin_outlined,
        PassType.staffPass => Icons.badge_outlined,
      };

  /// Karta bez ograničenja broja ulazaka.
  bool get unlimited =>
      this == PassType.multipass || this == PassType.staffPass;
}

/// Jedna karta (barkod) u bazi događaja.
class Ticket {
  const Ticket({
    required this.id,
    required this.orgId,
    required this.dbId,
    required this.barcode,
    this.status = TicketStatus.unused,
    this.passType = PassType.single,
    this.maxScans = 1,
    this.scanCount = 0,
    this.scannedAt,
    this.scannedByEmail = '',
    this.scannedByName = '',
    this.tier = '',
    this.holderName = '',
    this.notes = '',
    this.blockedReason = '',
    this.pairedWristband,
    this.wristbandPairedAt,
    this.wristbandPairedBy = '',
    required this.createdAt,
  });

  final String id;

  /// Firma kojoj karta pripada. Podaci jedne firme nikad ne ulaze u drugu.
  final String orgId;
  final String dbId;
  final String barcode;
  final TicketStatus status;
  final PassType passType;

  /// Dozvoljen broj ulazaka (važi za "Ograničen broj"; za jednokratnu je 1).
  final int maxScans;
  final int scanCount;
  final DateTime? scannedAt;
  final String scannedByEmail;
  final String scannedByName;
  final String tier;
  final String holderName;
  final String notes;
  final String blockedReason;

  /// Barkod narukvice uparene sa kartom.
  final String? pairedWristband;
  final DateTime? wristbandPairedAt;
  final String wristbandPairedBy;
  final DateTime createdAt;

  bool get isUsed => status == TicketStatus.used;
  bool get isBlocked => status == TicketStatus.blocked;

  /// Ime za prikaz: vlasnik ako postoji, inače barkod.
  String get displayName => holderName.isNotEmpty ? holderName : barcode;

  Ticket copyWith({
    String? barcode,
    TicketStatus? status,
    PassType? passType,
    int? maxScans,
    int? scanCount,
    DateTime? scannedAt,
    String? scannedByEmail,
    String? scannedByName,
    String? tier,
    String? holderName,
    String? notes,
    String? blockedReason,
    String? pairedWristband,
    DateTime? wristbandPairedAt,
    String? wristbandPairedBy,
    bool clearWristband = false,
  }) {
    return Ticket(
      id: id,
      orgId: orgId,
      dbId: dbId,
      barcode: barcode ?? this.barcode,
      status: status ?? this.status,
      passType: passType ?? this.passType,
      maxScans: maxScans ?? this.maxScans,
      scanCount: scanCount ?? this.scanCount,
      scannedAt: scannedAt ?? this.scannedAt,
      scannedByEmail: scannedByEmail ?? this.scannedByEmail,
      scannedByName: scannedByName ?? this.scannedByName,
      tier: tier ?? this.tier,
      holderName: holderName ?? this.holderName,
      notes: notes ?? this.notes,
      blockedReason: blockedReason ?? this.blockedReason,
      pairedWristband:
          clearWristband ? null : (pairedWristband ?? this.pairedWristband),
      wristbandPairedAt:
          clearWristband ? null : (wristbandPairedAt ?? this.wristbandPairedAt),
      wristbandPairedBy:
          clearWristband ? '' : (wristbandPairedBy ?? this.wristbandPairedBy),
      createdAt: createdAt,
    );
  }

  /// Vraća kartu u početno stanje (nije skenirana, bez narukvice).
  Ticket reset() {
    return Ticket(
      id: id,
      orgId: orgId,
      dbId: dbId,
      barcode: barcode,
      status: TicketStatus.unused,
      passType: passType,
      maxScans: maxScans,
      tier: tier,
      holderName: holderName,
      notes: notes,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'orgId': orgId,
        'dbId': dbId,
        'barcode': barcode,
        'status': status.name,
        'passType': passType.name,
        'maxScans': maxScans,
        'scanCount': scanCount,
        'scannedAt': scannedAt?.toIso8601String(),
        'scannedByEmail': scannedByEmail,
        'scannedByName': scannedByName,
        'tier': tier,
        'holderName': holderName,
        'notes': notes,
        'blockedReason': blockedReason,
        'pairedWristband': pairedWristband,
        'wristbandPairedAt': wristbandPairedAt?.toIso8601String(),
        'wristbandPairedBy': wristbandPairedBy,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Ticket.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) {
      final v = json[key] as String?;
      return v == null ? null : DateTime.parse(v);
    }

    return Ticket(
      id: json['id'] as String,
      orgId: json['orgId'] as String,
      dbId: json['dbId'] as String,
      barcode: json['barcode'] as String,
      status: enumFromName(
          TicketStatus.values, json['status'] as String?, TicketStatus.unused),
      passType: enumFromName(
          PassType.values, json['passType'] as String?, PassType.single),
      maxScans: (json['maxScans'] as int?) ?? 1,
      scanCount: (json['scanCount'] as int?) ?? 0,
      scannedAt: date('scannedAt'),
      scannedByEmail: (json['scannedByEmail'] as String?) ?? '',
      scannedByName: (json['scannedByName'] as String?) ?? '',
      tier: (json['tier'] as String?) ?? '',
      holderName: (json['holderName'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      blockedReason: (json['blockedReason'] as String?) ?? '',
      pairedWristband: json['pairedWristband'] as String?,
      wristbandPairedAt: date('wristbandPairedAt'),
      wristbandPairedBy: (json['wristbandPairedBy'] as String?) ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
