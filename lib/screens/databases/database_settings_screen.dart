import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../consts/validators.dart';
import '../../models/event_settings.dart';
import '../../providers/events_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_title.dart';

/// Podešavanja jedne baze: način rada, ponašanje skenera, pitanja posle skena.
class DatabaseSettingsScreen extends StatefulWidget {
  const DatabaseSettingsScreen({super.key, required this.dbId});

  final String dbId;

  @override
  State<DatabaseSettingsScreen> createState() => _DatabaseSettingsScreenState();
}

class _DatabaseSettingsScreenState extends State<DatabaseSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _venueCtrl;
  late final TextEditingController _dateCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _prefixCtrl;
  late final TextEditingController _regexCtrl;
  late final TextEditingController _noteLabelCtrl;
  late final TextEditingController _qtyLabelCtrl;
  late final TextEditingController _checkLabelCtrl;
  late final TextEditingController _selectLabelCtrl;
  late final TextEditingController _optionsCtrl;

  late EventSettings _s;
  bool _found = false;

  @override
  void initState() {
    super.initState();
    final e = context.read<EventsProvider>().eventById(widget.dbId);
    _found = e != null;
    _s = e?.settings ?? const EventSettings();
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _venueCtrl = TextEditingController(text: e?.venue ?? '');
    _dateCtrl = TextEditingController(text: e?.eventDate ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _prefixCtrl = TextEditingController(text: _s.smartPrefix);
    _regexCtrl = TextEditingController(text: _s.smartRegex);
    _noteLabelCtrl = TextEditingController(text: _s.prompts.noteLabel);
    _qtyLabelCtrl = TextEditingController(text: _s.prompts.quantityLabel);
    _checkLabelCtrl = TextEditingController(text: _s.prompts.checkLabel);
    _selectLabelCtrl = TextEditingController(text: _s.prompts.selectLabel);
    _optionsCtrl =
        TextEditingController(text: _s.prompts.selectOptions.join(', '));
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _venueCtrl,
      _dateCtrl,
      _descCtrl,
      _prefixCtrl,
      _regexCtrl,
      _noteLabelCtrl,
      _qtyLabelCtrl,
      _checkLabelCtrl,
      _selectLabelCtrl,
      _optionsCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final options = _optionsCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final prompts = _s.prompts.copyWith(
      noteLabel: _noteLabelCtrl.text.trim().isEmpty
          ? 'Beleška'
          : _noteLabelCtrl.text.trim(),
      quantityLabel: _qtyLabelCtrl.text.trim().isEmpty
          ? 'Količina'
          : _qtyLabelCtrl.text.trim(),
      checkLabel: _checkLabelCtrl.text.trim().isEmpty
          ? 'Potvrda'
          : _checkLabelCtrl.text.trim(),
      selectLabel: _selectLabelCtrl.text.trim().isEmpty
          ? 'Izbor'
          : _selectLabelCtrl.text.trim(),
      selectOptions: options.isEmpty ? const ['Da', 'Ne'] : options,
    );
    final data = context.read<EventsProvider>();
    data.updateEventInfo(
      widget.dbId,
      name: _nameCtrl.text,
      venue: _venueCtrl.text,
      description: _descCtrl.text,
      eventDate: _dateCtrl.text,
    );
    data.updateSettings(
      widget.dbId,
      _s.copyWith(
        smartPrefix: _prefixCtrl.text.trim(),
        smartRegex: _regexCtrl.text.trim(),
        prompts: prompts,
      ),
    );
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Podešavanja su sačuvana.')),
    );
  }

  Widget _switch(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12.5)),
      value: value,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (!_found) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.storage_outlined,
          title: 'Baza ne postoji',
        ),
      );
    }
    final p = _s.prompts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Podešavanja baze'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Sačuvaj')),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            const SectionTitle('Osnovno', icon: Icons.event_outlined),
            TextFormField(
              controller: _nameCtrl,
              validator: (v) => Validators.notEmpty(v, 'Unesite naziv baze'),
              decoration: const InputDecoration(labelText: 'Naziv'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _venueCtrl,
              decoration: const InputDecoration(labelText: 'Lokacija'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dateCtrl,
              decoration: const InputDecoration(
                labelText: 'Datum',
                hintText: 'GGGG-MM-DD',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Opis'),
            ),
            const SectionTitle('Šta skeniranje radi', icon: Icons.rule_rounded),
            for (final w in ServiceWorkflow.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  onTap: () => setState(() => _s = _s.copyWith(workflow: w)),
                  child: Row(
                    children: [
                      Icon(
                        w.icon,
                        color: _s.workflow == w
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              w.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              w.description,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_s.workflow == w)
                        Icon(Icons.check_circle_rounded, color: scheme.primary),
                    ],
                  ),
                ),
              ),
            const SectionTitle('Način skeniranja', icon: Icons.tune_rounded),
            Text(
              'Važi za sve skenere ove baze. Kontrolori ga ne mogu menjati na kameri.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in ScanningMode.values)
                  if (m != ScanningMode.wristbandPairing ||
                      _s.wristbandPairingEnabled)
                    ChoiceChip(
                      avatar: Icon(m.icon, size: 18),
                      label: Text(m.label),
                      selected: _s.defaultMode == m,
                      onSelected: (_) =>
                          setState(() => _s = _s.copyWith(defaultMode: m)),
                    ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _s.defaultMode.description,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
            const SectionTitle('Karte i narukvice', icon: Icons.link_rounded),
            _switch(
              'Uparivanje narukvica',
              'Dvokoračno: karta pa narukvica. Karta se tada označava kao iskorišćena.',
              _s.wristbandPairingEnabled,
              (v) => setState(
                () => _s = _s.copyWith(
                  wristbandPairingEnabled: v,
                  defaultMode:
                      !v && _s.defaultMode == ScanningMode.wristbandPairing
                          ? ScanningMode.framing
                          : null,
                ),
              ),
            ),
            _switch(
              'Jedna narukvica = jedna karta',
              'Odbija narukvicu koja je već povezana sa drugom kartom.',
              _s.preventDuplicateWristbands,
              (v) => setState(
                () => _s = _s.copyWith(preventDuplicateWristbands: v),
              ),
            ),
            _switch(
              'Dozvoli ponovni ulaz',
              'Jednokratne karte mogu da uđu više puta (izlazak i povratak).',
              _s.allowMultipleScans,
              (v) => setState(() => _s = _s.copyWith(allowMultipleScans: v)),
            ),
            _switch(
              'Ručni unos koda',
              'Kontrolor može da ukuca ili potraži kod kada skener ne čita.',
              _s.allowManualEntry,
              (v) => setState(() => _s = _s.copyWith(allowManualEntry: v)),
            ),
            const SectionTitle('Rezultat i povratna info',
                icon: Icons.bolt_rounded),
            _switch(
              'Automatski nastavi',
              'Rezultat se sam zatvara i skener nastavlja.',
              _s.autoAdvance,
              (v) => setState(() => _s = _s.copyWith(autoAdvance: v)),
            ),
            Text(
              'Trajanje rezultata: ${(_s.resultScreenMs / 1000).toStringAsFixed(1)} s',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Slider(
              value: _s.resultScreenMs.clamp(500, 6000).toDouble(),
              min: 500,
              max: 6000,
              divisions: 11,
              onChanged: (v) => setState(
                () => _s = _s.copyWith(resultScreenMs: v.round()),
              ),
            ),
            Text(
              'Zaštita od duplog skeniranja: ${_s.cooldownSeconds} s',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Slider(
              value: _s.cooldownSeconds.clamp(0, 30).toDouble(),
              min: 0,
              max: 30,
              divisions: 30,
              onChanged: (v) => setState(
                () => _s = _s.copyWith(cooldownSeconds: v.round()),
              ),
            ),
            _switch(
              'Zvuk',
              'Zvučni signal po rezultatu (uz uključen zvuk na skeneru).',
              _s.soundFeedback,
              (v) => setState(() => _s = _s.copyWith(soundFeedback: v)),
            ),
            _switch(
              'Vibracija',
              'Vibracija po rezultatu.',
              _s.vibrationFeedback,
              (v) => setState(() => _s = _s.copyWith(vibrationFeedback: v)),
            ),
            const SectionTitle('Pametni filteri',
                icon: Icons.filter_alt_outlined),
            TextFormField(
              controller: _prefixCtrl,
              decoration: const InputDecoration(
                labelText: 'Prefiks (opciono)',
                hintText: 'npr. TICKET-',
                helperText: 'Kodovi koji ne počinju ovim se ignorišu.',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _regexCtrl,
              decoration: const InputDecoration(
                labelText: 'Regex (opciono)',
                hintText: r'npr. ^[A-Z]{3}-\d{4}$',
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null;
                try {
                  RegExp(t);
                  return null;
                } catch (_) {
                  return 'Neispravan regex izraz';
                }
              },
            ),
            const SectionTitle('Pitanja posle skena',
                icon: Icons.edit_note_rounded),
            _switch(
              'Uključi pitanja',
              'Posle uspešnog skena kontrolor popunjava kratku formu.',
              p.enabled,
              (v) => setState(
                () => _s = _s.copyWith(prompts: p.copyWith(enabled: v)),
              ),
            ),
            if (p.enabled) ...[
              _switch(
                'Beleška',
                'Slobodan tekst.',
                p.requireNote,
                (v) => setState(
                  () => _s = _s.copyWith(prompts: p.copyWith(requireNote: v)),
                ),
              ),
              if (p.requireNote)
                TextFormField(
                  controller: _noteLabelCtrl,
                  decoration: const InputDecoration(labelText: 'Naziv polja'),
                ),
              _switch(
                'Količina',
                'Broj (npr. koliko osoba ulazi).',
                p.requireQuantity,
                (v) => setState(
                  () =>
                      _s = _s.copyWith(prompts: p.copyWith(requireQuantity: v)),
                ),
              ),
              if (p.requireQuantity)
                TextFormField(
                  controller: _qtyLabelCtrl,
                  decoration: const InputDecoration(labelText: 'Naziv polja'),
                ),
              _switch(
                'Kvačica',
                'Da / ne potvrda.',
                p.requireCheck,
                (v) => setState(
                  () => _s = _s.copyWith(prompts: p.copyWith(requireCheck: v)),
                ),
              ),
              if (p.requireCheck)
                TextFormField(
                  controller: _checkLabelCtrl,
                  decoration: const InputDecoration(labelText: 'Naziv polja'),
                ),
              _switch(
                'Izbor sa liste',
                'Jedna od ponuđenih opcija.',
                p.requireSelect,
                (v) => setState(
                  () => _s = _s.copyWith(prompts: p.copyWith(requireSelect: v)),
                ),
              ),
              if (p.requireSelect) ...[
                TextFormField(
                  controller: _selectLabelCtrl,
                  decoration: const InputDecoration(labelText: 'Naziv polja'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _optionsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Opcije (odvojene zarezom)',
                  ),
                ),
              ],
            ],
            const SizedBox(height: 24),
            FilledButton(onPressed: _save, child: const Text('Sačuvaj')),
          ],
        ),
      ),
    );
  }
}
