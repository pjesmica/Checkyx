import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../consts/app_colors.dart';
import '../../consts/validators.dart';
import '../../models/ticket.dart';
import '../../providers/events_provider.dart';
import '../../services/import_parser.dart';
import '../../widgets/app_card.dart';
import '../../widgets/csv_file_card.dart';
import '../../widgets/pass_type_picker.dart';
import '../../widgets/section_title.dart';

/// Pravljenje nove baze: podaci o događaju + spisak barkodova.
class CreateDatabaseScreen extends StatefulWidget {
  const CreateDatabaseScreen({super.key});

  @override
  State<CreateDatabaseScreen> createState() => _CreateDatabaseScreenState();
}

class _CreateDatabaseScreenState extends State<CreateDatabaseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  final _dateCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _tierCtrl = TextEditingController();
  final _maxCtrl = TextEditingController(text: '2');
  final _codesCtrl = TextEditingController();

  PassType _passType = PassType.single;
  String? _fileName;
  String _fileText = '';
  int _fileCodes = 0;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _venueCtrl.dispose();
    _dateCtrl.dispose();
    _descCtrl.dispose();
    _tierCtrl.dispose();
    _maxCtrl.dispose();
    _codesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    final mm = picked.month.toString().padLeft(2, '0');
    final dd = picked.day.toString().padLeft(2, '0');
    setState(() => _dateCtrl.text = '${picked.year}-$mm-$dd');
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

  Future<void> _generate() async {
    final countCtrl = TextEditingController(text: '50');
    final prefixCtrl = TextEditingController(text: 'EV1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Probni barkodovi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: countCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Koliko kodova'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: prefixCtrl,
              decoration: const InputDecoration(labelText: 'Prefiks'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Otkaži'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Generiši'),
          ),
        ],
      ),
    );
    final count = int.tryParse(countCtrl.text.trim()) ?? 0;
    final prefix = prefixCtrl.text;
    if (ok != true || count < 1) return;
    final codes = generateTestCodes(count.clamp(1, 2000).toInt(), prefix);
    setState(() {
      final current = _codesCtrl.text;
      _codesCtrl.text =
          current.isEmpty ? codes.join('\n') : '$current\n${codes.join('\n')}';
    });
  }

  void _submit(ImportPreview preview) {
    if (!_formKey.currentState!.validate()) return;
    final max = int.tryParse(_maxCtrl.text.trim()) ?? 2;
    final data = context.read<EventsProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final event = data.createEvent(
      name: _nameCtrl.text,
      venue: _venueCtrl.text,
      description: _descCtrl.text,
      eventDate: _dateCtrl.text,
      rows: preview.rows,
      defaultPassType: _passType,
      defaultMaxScans: max,
      defaultTier: _tierCtrl.text.trim(),
    );
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Baza "${event.name}" je napravljena (${preview.valid} karata).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preview = parseImportSources([_fileText, _codesCtrl.text]);

    return Scaffold(
      appBar: AppBar(title: const Text('Nova baza')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const SectionTitle('Događaj', icon: Icons.event_outlined),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.sentences,
              validator: (v) => Validators.notEmpty(v, 'Unesite naziv baze'),
              decoration: const InputDecoration(
                labelText: 'Naziv baze',
                hintText: 'npr. Letnji festival',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _venueCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Lokacija (opciono)',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dateCtrl,
              readOnly: true,
              onTap: _pickDate,
              decoration: const InputDecoration(
                labelText: 'Datum (opciono)',
                suffixIcon: Icon(Icons.calendar_today_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descCtrl,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Opis (opciono)',
              ),
            ),
            const SectionTitle(
              'Vrsta karata (podrazumevano)',
              icon: Icons.confirmation_number_outlined,
            ),
            PassTypePicker(
              type: _passType,
              onChanged: (t) => setState(() => _passType = t),
              maxController: _maxCtrl,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tierCtrl,
              decoration: const InputDecoration(
                labelText: 'Kategorija (opciono)',
                hintText: 'npr. Standard, VIP',
              ),
            ),
            const SectionTitle('Barkodovi', icon: Icons.qr_code_2_rounded),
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
                  label: const Text('Nalepi'),
                ),
                OutlinedButton.icon(
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _generate,
                  icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: const Text('Probni kodovi'),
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
              maxLines: 8,
              minLines: 5,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: const InputDecoration(
                hintText:
                    '1 barkod po redu, npr.\nTICKET-001001\nTICKET-001002\n\n'
                    'Opciono: kod;kategorija;ime;vrsta;broj ulazaka',
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Row(
                children: [
                  _Count(label: 'Redova', value: preview.totalLines),
                  _Count(
                    label: 'Važećih',
                    value: preview.valid,
                    color: scheme.primary,
                  ),
                  _Count(
                    label: 'Duplikati',
                    value: preview.duplicates,
                    color: scheme.warning,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _submit(preview),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Napravi bazu'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, this.color});

  final String label;
  final int value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: color ?? scheme.onSurface,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
