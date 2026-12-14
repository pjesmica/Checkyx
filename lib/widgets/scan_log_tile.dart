import 'package:flutter/material.dart';

import '../consts/formatters.dart';
import '../models/scan_log.dart';

/// Jedan red u istoriji skeniranja.
class ScanLogTile extends StatelessWidget {
  const ScanLogTile({super.key, required this.log, this.compact = false});

  final ScanLog log;

  /// Kompaktan prikaz: bez opisa.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = log.result;
    final who = log.userName.isNotEmpty ? log.userName : log.userEmail;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Uska obojena crta umesto ikonice u obojenom kvadratu.
          Container(
            width: 3,
            height: compact ? 34 : 50,
            decoration: BoxDecoration(
              color: r.color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        log.barcode,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFamily: 'monospace',
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Text(
                      compact
                          ? formatTime(log.scannedAt)
                          : formatShort(log.scannedAt),
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${r.label} · $who${log.gate.isNotEmpty ? ' · ${log.gate}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: r.color,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (!compact) ...[
                  Text(
                    log.eventName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  if (log.details.isNotEmpty)
                    Text(
                      log.details,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
