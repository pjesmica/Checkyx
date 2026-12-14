import 'package:flutter/material.dart';

import '../services/csv_file_reader.dart';
import 'app_card.dart';

/// Učitan .csv fajl: naziv, broj kodova i dugme za uklanjanje.
class CsvFileCard extends StatelessWidget {
  const CsvFileCard({
    super.key,
    required this.name,
    required this.codes,
    required this.onRemove,
  });

  final String name;
  final int codes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Row(
        children: [
          Icon(Icons.description_outlined, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  'Kodova u fajlu: $codes',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Ukloni fajl',
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

/// Bira .csv fajl; grešku prikazuje kao poruku. Vraća null ako nema fajla.
Future<PickedCsv?> pickCsvWithFeedback(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final picked = await pickCsvFile();
  if (picked == null) return null;
  if (picked.error != null) {
    messenger.showSnackBar(SnackBar(content: Text(picked.error!)));
    return null;
  }
  if ((picked.text ?? '').trim().isEmpty) {
    messenger.showSnackBar(
      SnackBar(content: Text('Fajl "${picked.name}" je prazan.')),
    );
    return null;
  }
  return picked;
}
