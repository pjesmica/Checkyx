import 'package:flutter/material.dart';

import '../consts/app_colors.dart';
import 'enum_utils.dart';
import 'event_settings.dart';
import 'ticket.dart';

/// Ishod jednog skeniranja.
enum ScanResult {
  valid,
  alreadyUsed,
  invalid,
  blocked,
  cooldown,
  match,
  mismatch,
}

extension ScanResultX on ScanResult {
  bool get isSuccess => this == ScanResult.valid || this == ScanResult.match;

  /// Upozorenje (žuto): nije prava greška, ali karta nije prošla.
  bool get isWarning => this == ScanResult.cooldown;

  String get label => switch (this) {
        ScanResult.valid => 'Važeća',
        ScanResult.alreadyUsed => 'Već iskorišćena',
        ScanResult.invalid => 'Nepoznat kod',
        ScanResult.blocked => 'Blokirana',
        ScanResult.cooldown => 'Previše brzo',
        ScanResult.match => 'Poklapa se',
        ScanResult.mismatch => 'Ne poklapa se',
      };

  Color get color => switch (this) {
        ScanResult.valid => AppColors.success,
        ScanResult.match => AppColors.success,
        ScanResult.cooldown => AppColors.warning,
        _ => AppColors.danger,
      };

  IconData get icon => switch (this) {
        ScanResult.valid => Icons.check_circle_rounded,
        ScanResult.match => Icons.check_circle_rounded,
        ScanResult.alreadyUsed => Icons.warning_amber_rounded,
        ScanResult.invalid => Icons.cancel_rounded,
        ScanResult.blocked => Icons.block_rounded,
        ScanResult.cooldown => Icons.timer_outlined,
        ScanResult.mismatch => Icons.compare_arrows_rounded,
      };
}

/// Zapis u istoriji skeniranja.
class ScanLog {
  const ScanLog({
    required this.id,
    required this.orgId,
    required this.dbId,
    required this.eventName,
    required this.barcode,
    required this.result,
    required this.scannedAt,
    required this.userId,
    required this.userName,
    required this.userEmail,
    this.gate = '',
    this.workflow,
    this.mode,
    this.passType,
    this.scanCount,
    this.details = '',
    this.postScan,
    this.compareA = '',
    this.compareB = '',
    this.wristbandCode = '',
  });

  final String id;
  final String orgId;
  final String dbId;

  /// Naziv se čuva u zapisu da istorija ostane čitljiva i posle brisanja baze.
  final String eventName;
  final String barcode;
  final ScanResult result;
  final DateTime scannedAt;
  final String userId;
  final String userName;

  /// Email korisnika koji je skenirao (koristi se za filtriranje).
  final String userEmail;
  final String gate;
  final ServiceWorkflow? workflow;
  final ScanningMode? mode;
  final PassType? passType;
  final int? scanCount;
  final String details;
  final PostScanData? postScan;
  final String compareA;
  final String compareB;
  final String wristbandCode;

  Map<String, dynamic> toJson() => {
        'id': id,
        'orgId': orgId,
        'dbId': dbId,
        'eventName': eventName,
        'barcode': barcode,
        'result': result.name,
        'scannedAt': scannedAt.toIso8601String(),
        'userId': userId,
        'userName': userName,
        'userEmail': userEmail,
        'gate': gate,
        'workflow': workflow?.name,
        'mode': mode?.name,
        'passType': passType?.name,
        'scanCount': scanCount,
        'details': details,
        'postScan': postScan?.toJson(),
        'compareA': compareA,
        'compareB': compareB,
        'wristbandCode': wristbandCode,
      };

  factory ScanLog.fromJson(Map<String, dynamic> json) {
    final wf = json['workflow'] as String?;
    final mode = json['mode'] as String?;
    final pt = json['passType'] as String?;
    final post = json['postScan'];
    return ScanLog(
      id: json['id'] as String,
      orgId: json['orgId'] as String,
      dbId: json['dbId'] as String,
      eventName: (json['eventName'] as String?) ?? '',
      barcode: json['barcode'] as String,
      result: enumFromName(
          ScanResult.values, json['result'] as String?, ScanResult.invalid),
      scannedAt: DateTime.parse(json['scannedAt'] as String),
      userId: (json['userId'] as String?) ?? '',
      userName: (json['userName'] as String?) ?? '',
      userEmail: (json['userEmail'] as String?) ?? '',
      gate: (json['gate'] as String?) ?? '',
      workflow: wf == null
          ? null
          : enumFromName(
              ServiceWorkflow.values, wf, ServiceWorkflow.validateAndRecord),
      mode: mode == null
          ? null
          : enumFromName(ScanningMode.values, mode, ScanningMode.framing),
      passType: pt == null
          ? null
          : enumFromName(PassType.values, pt, PassType.single),
      scanCount: json['scanCount'] as int?,
      details: (json['details'] as String?) ?? '',
      postScan:
          post is Map<String, dynamic> ? PostScanData.fromJson(post) : null,
      compareA: (json['compareA'] as String?) ?? '',
      compareB: (json['compareB'] as String?) ?? '',
      wristbandCode: (json['wristbandCode'] as String?) ?? '',
    );
  }
}
