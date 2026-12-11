import 'event_settings.dart';
import 'scan_log.dart';
import 'ticket.dart';

/// Šta se prikazuje kontroloru posle jednog skeniranja.
class ValidationOutcome {
  const ValidationOutcome({
    required this.result,
    required this.barcode,
    required this.eventName,
    required this.timestamp,
    this.ticket,
    this.details = '',
    this.workflow,
    this.passType,
    this.scanCount,
    this.maxScans,
    this.remainingScans,
    this.isReentry = false,
    this.originalScannedAt,
    this.originalScannedBy = '',
    this.cooldownSecondsLeft,
    this.pairedWristband,
    this.isWristbandPairing = false,
    this.compareA = '',
    this.compareB = '',
    this.postScan,
    this.screenMs = 2000,
    this.autoAdvance = true,
    this.scannedBy = '',
    this.batchSummary,
  });

  final ScanResult result;
  final String barcode;
  final String eventName;
  final DateTime timestamp;
  final Ticket? ticket;
  final String details;
  final ServiceWorkflow? workflow;
  final PassType? passType;
  final int? scanCount;
  final int? maxScans;
  final int? remainingScans;

  /// Ponovni ulaz sa višekratnom kartom.
  final bool isReentry;
  final DateTime? originalScannedAt;
  final String originalScannedBy;
  final int? cooldownSecondsLeft;
  final String? pairedWristband;
  final bool isWristbandPairing;
  final String compareA;
  final String compareB;
  final PostScanData? postScan;

  /// Koliko dugo se prikazuje rezultat (0 = dok se ne dodirne).
  final int screenMs;
  final bool autoAdvance;

  /// Ko je skenirao (email).
  final String scannedBy;

  /// Popunjeno samo za batch rezultat.
  final BatchSummary? batchSummary;
}

/// Zbir batch provere.
class BatchSummary {
  const BatchSummary({
    required this.total,
    required this.valid,
    required this.alreadyUsed,
    required this.invalid,
    required this.blocked,
  });

  final int total;
  final int valid;
  final int alreadyUsed;
  final int invalid;
  final int blocked;
}
