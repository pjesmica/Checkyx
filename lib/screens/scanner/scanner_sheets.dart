import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/event_settings.dart';
import '../../models/ticket.dart';
import '../../providers/events_provider.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: child,
    ),
  );
}

/// Ručni unos koda sa pretragom karata u bazi. Vraća uneti kod.
Future<String?> showManualEntrySheet(
  BuildContext context, {
  required EventsProvider data,
  required String dbId,
  String title = 'Ručni unos koda',
}) {
  return _sheet<String>(
    context,
    _ManualEntry(data: data, dbId: dbId, title: title),
  );
}

class _ManualEntry extends StatefulWidget {
  const _ManualEntry({
    required this.data,
    required this.dbId,
    required this.title,
  });

  final EventsProvider data;
  final String dbId;
  final String title;

  @override
  State<_ManualEntry> createState() => _ManualEntryState();
}

class _ManualEntryState extends State<_ManualEntry> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _ctrl.text.trim();
    final List<Ticket> found =
        q.isEmpty ? const [] : widget.data.searchTickets(widget.dbId, q);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            onSubmitted: (v) {
              if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
            },
            textInputAction: TextInputAction.done,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 18),
            decoration: const InputDecoration(
              labelText: 'Barkod ili ime',
              prefixIcon: Icon(Icons.keyboard_rounded),
            ),
          ),
          if (found.isNotEmpty) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final t in found)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        t.isUsed
                            ? Icons.check_circle_rounded
                            : Icons.confirmation_number_outlined,
                        color: t.isUsed ? scheme.primary : null,
                      ),
                      title: Text(
                        t.barcode,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle:
                          t.holderName.isEmpty ? null : Text(t.holderName),
                      onTap: () => Navigator.pop(context, t.barcode),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: q.isEmpty ? null : () => Navigator.pop(context, q),
            child: const Text('Proveri kod'),
          ),
        ],
      ),
    );
  }
}

/// Forma posle skeniranja (beleška, količina, kvačica, izbor).
Future<PostScanData?> showPostScanSheet(
  BuildContext context, {
  required PostScanPromptSettings prompts,
  required String barcode,
}) {
  return showModalBottomSheet<PostScanData>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _PostScan(prompts: prompts, barcode: barcode),
    ),
  );
}

class _PostScan extends StatefulWidget {
  const _PostScan({required this.prompts, required this.barcode});

  final PostScanPromptSettings prompts;
  final String barcode;

  @override
  State<_PostScan> createState() => _PostScanState();
}

class _PostScanState extends State<_PostScan> {
  final _noteCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  bool _checked = false;
  String _option = '';

  @override
  void initState() {
    super.initState();
    final opts = widget.prompts.selectOptions;
    if (opts.isNotEmpty) _option = opts.first;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prompts;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Dodatni podaci',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          Text(
            widget.barcode,
            style: const TextStyle(fontFamily: 'monospace'),
          ),
          const SizedBox(height: 14),
          if (p.requireNote) ...[
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(labelText: p.noteLabel),
            ),
            const SizedBox(height: 12),
          ],
          if (p.requireQuantity) ...[
            TextField(
              controller: _qtyCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: p.quantityLabel),
            ),
            const SizedBox(height: 12),
          ],
          if (p.requireCheck)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _checked,
              title: Text(p.checkLabel),
              onChanged: (v) => setState(() => _checked = v ?? false),
            ),
          if (p.requireSelect) ...[
            Text(
              p.selectLabel,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in p.selectOptions)
                  ChoiceChip(
                    label: Text(o),
                    selected: _option == o,
                    onSelected: (_) => setState(() => _option = o),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.pop(
              context,
              PostScanData(
                note: _noteCtrl.text.trim(),
                quantity: int.tryParse(_qtyCtrl.text.trim()),
                checked: _checked,
                selectedOption: p.requireSelect ? _option : '',
              ),
            ),
            child: const Text('Potvrdi'),
          ),
        ],
      ),
    );
  }
}

/// Pregled batch liste pre provere. Vraća true ako treba proveriti sve.
Future<bool?> showBatchSheet(
  BuildContext context, {
  required List<String> codes,
}) {
  return _sheet<bool>(context, _BatchReview(codes: codes));
}

class _BatchReview extends StatefulWidget {
  const _BatchReview({required this.codes});

  /// Ista lista koju koristi skener (uklanjanje je odmah vidljivo tamo).
  final List<String> codes;

  @override
  State<_BatchReview> createState() => _BatchReviewState();
}

class _BatchReviewState extends State<_BatchReview> {
  @override
  Widget build(BuildContext context) {
    final codes = widget.codes;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Batch lista (${codes.length})',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (codes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('Lista je prazna. Skenirajte kodove.'),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: codes.length,
                itemBuilder: (context, i) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    codes[i],
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => codes.removeAt(i)),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (codes.isNotEmpty)
                TextButton(
                  onPressed: () => setState(codes.clear),
                  child: const Text('Isprazni'),
                ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                ),
                onPressed:
                    codes.isEmpty ? null : () => Navigator.pop(context, true),
                child: Text('Proveri sve (${codes.length})'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
