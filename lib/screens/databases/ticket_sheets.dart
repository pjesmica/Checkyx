import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../consts/app_colors.dart';
import '../../consts/formatters.dart';
import '../../consts/validators.dart';
import '../../models/ticket.dart';
import '../../providers/events_provider.dart';
import '../../services/import_parser.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/csv_file_card.dart';
import '../../widgets/info_chip.dart';
import '../../widgets/pass_type_picker.dart';

Future<void> _showSheet(BuildContext context, Widget child) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: child,
    ),
  );
}

/// Izmena jedne karte (podaci, resetovanje, blokiranje, brisanje).
Future<void> showTicketSheet(
  BuildContext context, {
  required String dbId,
  required String ticketId,
}) {
  return _showSheet(context, _TicketSheet(dbId: dbId, ticketId: ticketId));
}

/// Dodavanje jedne karte.
Future<void> showAddTicketSheet(BuildContext context, {required String dbId}) {
  return _showSheet(context, _AddTicketSheet(dbId: dbId));
}

/// Dodavanje više kodova odjednom (nalepljen spisak ili .csv fajl).
/// Sa [pickCsv] se odmah otvara izbor .csv fajla.
Future<void> showAppendSheet(
  BuildContext context, {
  required String dbId,
  bool pickCsv = false,
}) {
  return _showSheet(context, _AppendSheet(dbId: dbId, pickCsv: pickCsv));
}

// ============================================================ izmena karte

class _TicketSheet extends StatefulWidget {
  const _TicketSheet({required this.dbId, required this.ticketId});

  final String dbId;
  final String ticketId;

  @override
  State<_TicketSheet> createState() => _TicketSheetState();
}

class _TicketSheetState extends State<_TicketSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeCtrl;
  late final TextEditingController _holderCtrl;
  late final TextEditingController _tierCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _maxCtrl;
  late PassType _passType;
  String? _error;

  @override
  void initState() {
    super.initState();
    final t =
        context.read<EventsProvider>().ticketById(widget.dbId, widget.ticketId);
    _codeCtrl = TextEditingController(text: t?.barcode ?? '');
    _holderCtrl = TextEditingController(text: t?.holderName ?? '');
    _tierCtrl = TextEditingController(text: t?.tier ?? '');
    _notesCtrl = TextEditingController(text: t?.notes ?? '');
    _maxCtrl = TextEditingController(
      text:
          '${(t != null && t.maxScans >= 2 && t.maxScans < 999) ? t.maxScans : 2}',
    );
    _passType = t?.passType ?? PassType.single;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _holderCtrl.dispose();
    _tierCtrl.dispose();
    _notesCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final error = context.read<EventsProvider>().updateTicket(
          widget.dbId,
          widget.ticketId,
          barcode: _codeCtrl.text,
          holderName: _holderCtrl.text,
          tier: _tierCtrl.text,
          notes: _notesCtrl.text,
          passType: _passType,
          maxScans: int.tryParse(_maxCtrl.text.trim()) ?? 2,
        );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context);
  }

  Future<void> _toggleBlock(Ticket t) async {
    final data = context.read<EventsProvider>();
    if (t.isBlocked) {
      data.toggleBlock(widget.dbId, widget.ticketId);
      Navigator.pop(context);
      return;
    }
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Blokiranje karte'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Razlog (opciono)',
            hintText: 'npr. izgubljena karta',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Otkaži'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Blokiraj'),
          ),
        ],
      ),
    );
    final reason = ctrl.text;
    if (ok != true || !mounted) return;
    data.toggleBlock(widget.dbId, widget.ticketId, reason: reason);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final data = context.read<EventsProvider>();
    final ok = await confirmDialog(
      context,
      title: 'Brisanje karte',
      message: 'Ova karta više neće moći da se skenira na ulazu.',
    );
    if (!ok || !mounted) return;
    data.deleteTicket(widget.dbId, widget.ticketId);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.watch<EventsProvider>();
    final t = data.ticketById(widget.dbId, widget.ticketId);
    if (t == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Text('Karta više ne postoji.'),
      );
    }

    final statusColor = switch (t.status) {
      TicketStatus.unused => scheme.primary,
      TicketStatus.used => scheme.info,
      TicketStatus.blocked => scheme.danger,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Karta',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
                InfoChip(label: t.status.label, color: statusColor),
              ],
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Skeniranja: ${t.scanCount}'
                    '${t.passType == PassType.limitedMulti ? ' od ${t.maxScans}' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (t.scannedAt != null)
                    Text(
                      'Poslednji ulazak: ${formatDateTime(t.scannedAt!)}'
                      '${t.scannedByEmail.isNotEmpty ? ' · ${t.scannedByEmail}' : ''}',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                  if (t.isBlocked && t.blockedReason.isNotEmpty)
                    Text(
                      'Razlog blokade: ${t.blockedReason}',
                      style: TextStyle(
                        color: scheme.danger,
                        fontSize: 12.5,
                      ),
                    ),
                  if (t.pairedWristband != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded,
                              size: 18, color: scheme.primary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Narukvica: ${t.pairedWristband}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => data.removeWristband(
                              widget.dbId,
                              widget.ticketId,
                            ),
                            child: const Text('Ukloni'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _codeCtrl,
              validator: (v) => Validators.notEmpty(v, 'Unesite barkod'),
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: const InputDecoration(labelText: 'Barkod'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _holderCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Ime vlasnika'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tierCtrl,
              decoration: const InputDecoration(labelText: 'Kategorija'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Napomena'),
            ),
            const SizedBox(height: 16),
            PassTypePicker(
              type: _passType,
              onChanged: (v) => setState(() => _passType = v),
              maxController: _maxCtrl,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
            const SizedBox(height: 18),
            FilledButton(onPressed: _save, child: const Text('Sačuvaj izmene')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      data.resetTicket(widget.dbId, widget.ticketId);
                      Navigator.pop(context);
                    },
                    child: const Text('Resetuj'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _toggleBlock(t),
                    child: Text(t.isBlocked ? 'Odblokiraj' : 'Blokiraj'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: _delete,
                style: TextButton.styleFrom(foregroundColor: scheme.error),
                child: const Text('Obriši kartu'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================ nova karta

class _AddTicketSheet extends StatefulWidget {
  const _AddTicketSheet({required this.dbId});

  final String dbId;

  @override
  State<_AddTicketSheet> createState() => _AddTicketSheetState();
}

class _AddTicketSheetState extends State<_AddTicketSheet> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _holderCtrl = TextEditingController();
  final _tierCtrl = TextEditingController();
  final _maxCtrl = TextEditingController(text: '2');
  PassType _passType = PassType.single;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _holderCtrl.dispose();
    _tierCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  void _add() {
    if (!_formKey.currentState!.validate()) return;
    final error = context.read<EventsProvider>().addTicket(
          widget.dbId,
          barcode: _codeCtrl.text,
          holderName: _holderCtrl.text,
          tier: _tierCtrl.text,
          passType: _passType,
          maxScans: int.tryParse(_maxCtrl.text.trim()) ?? 2,
        );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nova karta',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _codeCtrl,
              autofocus: true,
              validator: (v) => Validators.notEmpty(v, 'Unesite barkod'),
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: const InputDecoration(labelText: 'Barkod'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _holderCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Ime vlasnika'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tierCtrl,
              decoration: const InputDecoration(labelText: 'Kategorija'),
            ),
            const SizedBox(height: 16),
            PassTypePicker(
              type: _passType,
              onChanged: (v) => setState(() => _passType = v),
              maxController: _maxCtrl,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
            const SizedBox(height: 18),
            FilledButton(onPressed: _add, child: const Text('Dodaj kartu')),
          ],
        ),
      ),
    );
  }
}

// ============================================================ više kodova

class _AppendSheet extends StatefulWidget {
  const _AppendSheet({required this.dbId, this.pickCsv = false});

  final String dbId;
  final bool pickCsv;

  @override
  State<_AppendSheet> createState() => _AppendSheetState();
}

class _AppendSheetState extends State<_AppendSheet> {
  final _formKey = GlobalKey<FormState>();
  final _codesCtrl = TextEditingController();
  final _tierCtrl = TextEditingController();
  final _maxCtrl = TextEditingController(text: '2');
  PassType _passType = PassType.single;
  String? _fileName;
  String _fileText = '';
  int _fileCodes = 0;

  @override
  void initState() {
    super.initState();
    if (widget.pickCsv) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadCsv());
    }
  }

  @override
  void dispose() {
    _codesCtrl.dispose();
    _tierCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCsv() async {
    final picked = await pickCsvWithFeedback(context);
    if (picked == null || !mounted) return;
    setState(() {
      _fileName = picked.name;
      _fileText = picked.text!;
      _fileCodes = parseImport(_fileText).valid;
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) return;
    setState(() {
      final current = _codesCtrl.text;
      _codesCtrl.text = current.isEmpty ? text : '$current\n$text';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.read<EventsProvider>();
    final existing = {
      for (final t in data.ticketsOf(widget.dbId)) t.barcode,
    };
    final preview = parseImportSources(
      [_fileText, _codesCtrl.text],
      existing: existing,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dodaj više kodova',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Jedan kod po redu ili .csv fajl. '
              'Opciono: kod;kategorija;ime;vrsta;broj ulazaka',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _loadCsv,
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('Učitaj .csv'),
                ),
                OutlinedButton.icon(
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text('Nalepi iz clipboard-a'),
                ),
              ],
            ),
            if (_fileName != null) ...[
              const SizedBox(height: 12),
              CsvFileCard(
                name: _fileName!,
                codes: _fileCodes,
                onRemove: () => setState(() {
                  _fileName = null;
                  _fileText = '';
                  _fileCodes = 0;
                }),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _codesCtrl,
              minLines: 5,
              maxLines: 8,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: const InputDecoration(hintText: 'TICKET-001001'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Novih: ${preview.valid}',
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  'Već postoje / duplikati: ${preview.duplicates}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            PassTypePicker(
              type: _passType,
              onChanged: (v) => setState(() => _passType = v),
              maxController: _maxCtrl,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tierCtrl,
              decoration: const InputDecoration(
                labelText: 'Kategorija (opciono)',
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: preview.valid == 0
                  ? null
                  : () {
                      if (!_formKey.currentState!.validate()) return;
                      final added = data.appendTickets(
                        widget.dbId,
                        preview.rows,
                        defaultPassType: _passType,
                        defaultMaxScans:
                            int.tryParse(_maxCtrl.text.trim()) ?? 2,
                        defaultTier: _tierCtrl.text.trim(),
                      );
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Dodato karata: $added')),
                      );
                    },
              child: Text('Dodaj ${preview.valid} karata'),
            ),
          ],
        ),
      ),
    );
  }
}
