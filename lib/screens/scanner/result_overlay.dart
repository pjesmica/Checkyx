import 'package:flutter/material.dart';

import '../../consts/app_colors.dart';
import '../../consts/formatters.dart';
import '../../models/scan_log.dart';
import '../../models/ticket.dart';
import '../../models/validation_outcome.dart';

/// Boja pozadine rezultata preko celog ekrana.
Color resultBackground(ScanResult r) => switch (r) {
      ScanResult.valid => AppColors.resultValid,
      ScanResult.match => AppColors.resultMatch,
      ScanResult.cooldown || ScanResult.alreadyUsed => AppColors.resultWarning,
      ScanResult.blocked => AppColors.resultBlocked,
      ScanResult.invalid || ScanResult.mismatch => AppColors.resultInvalid,
    };

String _title(ValidationOutcome o) {
  final b = o.batchSummary;
  if (b != null) return 'BATCH GOTOV';
  if (o.isWristbandPairing && o.result == ScanResult.valid) return 'POVEZANO';
  if (o.isReentry && o.result == ScanResult.valid) return 'PONOVNI ULAZ';
  return switch (o.result) {
    ScanResult.valid => 'VAŽEĆA',
    ScanResult.alreadyUsed => 'VEĆ ISKORIŠĆENA',
    ScanResult.invalid => 'NEPOZNAT KOD',
    ScanResult.blocked => 'BLOKIRANA',
    ScanResult.cooldown => 'SAČEKAJTE',
    ScanResult.match => 'POKLAPA SE',
    ScanResult.mismatch => 'NE POKLAPA SE',
  };
}

/// Rezultat skeniranja preko celog ekrana. Dodir bilo gde ili dugme zatvara.
class ResultOverlay extends StatelessWidget {
  const ResultOverlay({
    super.key,
    required this.outcome,
    required this.onNext,
    this.autoMs = 0,
  });

  final ValidationOutcome outcome;
  final VoidCallback onNext;

  /// Trajanje automatskog zatvaranja (0 = nema).
  final int autoMs;

  @override
  Widget build(BuildContext context) {
    final o = outcome;
    final bg = resultBackground(o.result);
    const fg = Colors.white;
    final t = o.ticket;
    final b = o.batchSummary;

    final lines = <String>[
      if (o.details.isNotEmpty) o.details,
      if (t != null && t.holderName.isNotEmpty) t.holderName,
      if (t != null && t.tier.isNotEmpty) 'Kategorija: ${t.tier}',
      if (o.passType != null && o.scanCount != null)
        o.passType == PassType.limitedMulti && o.maxScans != null
            ? 'Skeniranja: ${o.scanCount} / ${o.maxScans}'
            : 'Skeniranja: ${o.scanCount}',
      if (o.pairedWristband != null && o.pairedWristband!.isNotEmpty)
        'Narukvica: ${o.pairedWristband}',
      if (o.originalScannedAt != null)
        'Prvi ulazak: ${formatTime(o.originalScannedAt!)}'
            '${o.originalScannedBy.isNotEmpty ? ' · ${o.originalScannedBy}' : ''}',
    ];

    return Material(
      color: bg,
      child: InkWell(
        onTap: onNext,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            child: Column(
              children: [
                if (autoMs > 0)
                  TweenAnimationBuilder<double>(
                    key: ValueKey(o.timestamp),
                    tween: Tween(begin: 1, end: 0),
                    duration: Duration(milliseconds: autoMs),
                    builder: (context, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: v,
                        minHeight: 6,
                        color: fg,
                        backgroundColor: Colors.white24,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 6),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(o.result.icon, size: 120, color: fg),
                          const SizedBox(height: 12),
                          Text(
                            _title(o),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: fg,
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (b == null && o.compareA.isEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black26,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                o.barcode,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: fg,
                                  fontFamily: 'monospace',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (o.compareA.isNotEmpty) ...[
                            _CompareLine(label: 'A', value: o.compareA),
                            const SizedBox(height: 8),
                            _CompareLine(label: 'B', value: o.compareB),
                          ],
                          if (b != null) ...[
                            _BatchLine('Ukupno', b.total),
                            _BatchLine('Važeće', b.valid),
                            _BatchLine('Već iskorišćene', b.alreadyUsed),
                            _BatchLine('Nepoznate', b.invalid),
                            _BatchLine('Blokirane', b.blocked),
                          ],
                          const SizedBox(height: 16),
                          for (final l in lines)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                l,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: fg,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: bg,
                      minimumSize: const Size.fromHeight(60),
                    ),
                    onPressed: onNext,
                    child: const Text(
                      'SLEDEĆI',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompareLine extends StatelessWidget {
  const _CompareLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label:  $value',
      textAlign: TextAlign.center,
      style: const TextStyle(
        color: Colors.white,
        fontFamily: 'monospace',
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _BatchLine extends StatelessWidget {
  const _BatchLine(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
