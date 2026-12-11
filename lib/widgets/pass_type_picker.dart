import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/ticket.dart';

/// Izbor vrste karte (jednokratna, višekratna, ograničen broj, osoblje).
/// Za "Ograničen broj" prikazuje i polje za broj ulazaka.
class PassTypePicker extends StatelessWidget {
  const PassTypePicker({
    super.key,
    required this.type,
    required this.onChanged,
    required this.maxController,
  });

  final PassType type;
  final ValueChanged<PassType> onChanged;

  /// Broj ulazaka (koristi se samo za "Ograničen broj").
  final TextEditingController maxController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in PassType.values)
              ChoiceChip(
                avatar: Icon(t.icon, size: 18),
                label: Text(t.label),
                selected: type == t,
                onSelected: (_) => onChanged(t),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          type.description,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12.5,
          ),
        ),
        if (type == PassType.limitedMulti) ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: maxController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Najviše ulazaka po karti',
              hintText: 'npr. 2',
            ),
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              if (n == null || n < 2) return 'Unesite broj veći od 1';
              if (n > 999) return 'Najviše 999';
              return null;
            },
          ),
        ],
      ],
    );
  }
}
