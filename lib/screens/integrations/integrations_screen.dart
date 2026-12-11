import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/events_provider.dart';
import '../../services/webhook_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_title.dart';

/// Integracije: webhook po bazi i pregled planiranog REST API-ja.
class IntegrationsScreen extends StatefulWidget {
  const IntegrationsScreen({super.key});

  @override
  State<IntegrationsScreen> createState() => _IntegrationsScreenState();
}

class _IntegrationsScreenState extends State<IntegrationsScreen> {
  final _urlCtrl = TextEditingController();
  final _secretCtrl = TextEditingController();
  String? _loadedFor;
  bool _enabled = false;
  bool _testing = false;
  String? _testResult;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _secretCtrl.dispose();
    super.dispose();
  }

  void _load(String id, String url, String secret, bool enabled) {
    _loadedFor = id;
    _urlCtrl.text = url;
    _secretCtrl.text = secret;
    _enabled = enabled;
    _testResult = null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.watch<EventsProvider>();
    final event = data.activeEvent;

    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Integracije')),
        body: const EmptyState(
          icon: Icons.hub_outlined,
          title: 'Nema baza',
          subtitle: 'Napravite bazu pa podesite integracije.',
        ),
      );
    }
    if (_loadedFor != event.id) {
      _load(
        event.id,
        event.settings.webhookUrl,
        event.settings.webhookSecret,
        event.settings.webhookEnabled,
      );
    }

    void save() {
      data.updateSettings(
        event.id,
        event.settings.copyWith(
          webhookUrl: _urlCtrl.text.trim(),
          webhookSecret: _secretCtrl.text.trim(),
          webhookEnabled: _enabled,
        ),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Integracija je sačuvana.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Integracije')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionTitle('Webhook · ${event.name}', icon: Icons.webhook_outlined),
          Text(
            'Na svako skeniranje aplikacija šalje POST zahtev sa JSON podacima '
            'na vašu adresu. Tajni ključ ide u zaglavlje X-Checkyx-Secret. '
            'Baza se bira kao aktivna na početnom ekranu.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Webhook uključen',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
          ),
          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'Adresa (URL)',
              hintText: 'https://vas-server.rs/checkyx/webhook',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _secretCtrl,
            decoration: const InputDecoration(labelText: 'Tajni ključ'),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _testing
                      ? null
                      : () async {
                          setState(() {
                            _testing = true;
                            _testResult = null;
                          });
                          final r = await WebhookService.test(
                            _urlCtrl.text.trim(),
                            _secretCtrl.text.trim(),
                          );
                          if (!mounted) return;
                          setState(() {
                            _testing = false;
                            _testResult = r;
                          });
                        },
                  icon: const Icon(Icons.send_rounded),
                  label: Text(_testing ? 'Šaljem...' : 'Test'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: save,
                  child: const Text('Sačuvaj'),
                ),
              ),
            ],
          ),
          if (_testResult != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_testResult!),
            ),
          const SectionTitle('REST API (planirano)', icon: Icons.api_rounded),
          const _ApiCard(
            method: 'POST',
            path: '/api/v1/scan',
            text: 'Validacija koda: { dbId, barcode } → rezultat.',
          ),
          const SizedBox(height: 8),
          const _ApiCard(
            method: 'GET',
            path: '/api/v1/databases/:id/tickets',
            text: 'Spisak karata baze.',
          ),
          const SizedBox(height: 8),
          const _ApiCard(
            method: 'POST',
            path: '/api/v1/databases/:id/tickets/import',
            text: 'Uvoz karata iz Ticketyx sajta ili drugog sistema.',
          ),
          const SizedBox(height: 8),
          Text(
            'Aplikacija za sada radi lokalno. Kada se doda server, orgId se '
            'čita iz tokena prijavljenog korisnika, nikada iz zahteva.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _ApiCard extends StatelessWidget {
  const _ApiCard({
    required this.method,
    required this.path,
    required this.text,
  });

  final String method;
  final String path;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$method  $path',
            style: TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w800,
              color: scheme.primary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          Text(text, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
