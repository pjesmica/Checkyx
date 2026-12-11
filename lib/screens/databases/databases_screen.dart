import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../consts/app_colors.dart';
import '../../models/event_db.dart';
import '../../models/event_settings.dart';
import '../../providers/auth_provider.dart';
import '../../providers/events_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/info_chip.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/screen_app_bar.dart';
import '../scanner/scanner_screen.dart';
import 'create_database_screen.dart';
import 'database_detail_screen.dart';
import 'database_settings_screen.dart';

/// Spisak baza. Administrator njima upravlja, kontrolor samo bira bazu i skenira.
class DatabasesScreen extends StatelessWidget {
  const DatabasesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().isAdmin;
    final data = context.watch<EventsProvider>();
    final events = data.events;

    return Scaffold(
      appBar: screenAppBar(
        context,
        title: isAdmin ? 'Baze događaja' : 'Izaberite bazu',
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CreateDatabaseScreen(),
                ),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Nova baza'),
            )
          : null,
      body: events.isEmpty
          ? EmptyState(
              icon: Icons.storage_outlined,
              title: isAdmin ? 'Nema baza' : 'Nema dostupnih baza',
              subtitle: isAdmin
                  ? 'Napravite prvu bazu dugmetom "Nova baza".'
                  : 'Administrator još nije napravio nijednu bazu.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: events.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _EventCard(
                event: events[index],
                isAdmin: isAdmin,
              ),
            ),
    );
  }
}

void openScanner(BuildContext context, String dbId) {
  context.read<EventsProvider>().selectEvent(dbId);
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => ScannerScreen(dbId: dbId)),
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.isAdmin});

  final EventDb event;
  final bool isAdmin;

  Future<void> _onAction(BuildContext context, String action) async {
    final data = context.read<EventsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    switch (action) {
      case 'open':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DatabaseDetailScreen(dbId: event.id),
          ),
        );
      case 'settings':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DatabaseSettingsScreen(dbId: event.id),
          ),
        );
      case 'export':
        await Clipboard.setData(
          ClipboardData(text: data.exportTicketsCsv(event.id)),
        );
        messenger.showSnackBar(
          const SnackBar(content: Text('CSV je kopiran. Nalepite ga u fajl.')),
        );
      case 'reset':
        final ok = await confirmDialog(
          context,
          title: 'Resetovanje baze',
          message:
              'Sve karte u bazi "${event.name}" vraćaju se na "neiskorišćena" '
              'i raskidaju se veze sa narukvicama. Istorija ostaje.',
          confirmLabel: 'Resetuj',
        );
        if (ok) data.resetEvent(event.id);
      case 'delete':
        final ok = await confirmDialog(
          context,
          title: 'Brisanje baze',
          message:
              'Baza "${event.name}" i sve njene karte biće trajno obrisane.',
        );
        if (ok) data.deleteEvent(event.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.watch<EventsProvider>();
    final stats = data.statsOf(event.id);
    final s = event.settings;
    final isActive = data.activeEvent?.id == event.id;
    final subtitle = [
      if (event.venue.isNotEmpty) event.venue,
      if (event.eventDate.isNotEmpty) event.eventDate,
    ].join(' · ');

    return AppCard(
      onTap: isAdmin
          ? () => _onAction(context, 'open')
          : () => openScanner(context, event.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(s.workflow.icon, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            event.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (isActive) ...[
                          const SizedBox(width: 8),
                          InfoChip(label: 'Aktivna', color: scheme.primary),
                        ],
                      ],
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                      ),
                  ],
                ),
              ),
              if (isAdmin)
                PopupMenuButton<String>(
                  onSelected: (v) => _onAction(context, v),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'open', child: Text('Otvori / karte')),
                    PopupMenuItem(value: 'settings', child: Text('Podešavanja')),
                    PopupMenuItem(value: 'export', child: Text('Izvezi CSV')),
                    PopupMenuItem(value: 'reset', child: Text('Resetuj karte')),
                    PopupMenuItem(value: 'delete', child: Text('Obriši')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              InfoChip(label: s.workflow.label, icon: s.workflow.icon),
              InfoChip(
                label: s.defaultMode.label,
                icon: s.defaultMode.icon,
                color: scheme.info,
              ),
              if (s.wristbandPairingEnabled)
                InfoChip(
                  label: 'Narukvice',
                  icon: Icons.link_rounded,
                  color: scheme.warning,
                ),
              if (s.allowMultipleScans)
                InfoChip(
                  label: 'Ponovni ulaz',
                  icon: Icons.repeat_rounded,
                  color: scheme.accentPurple,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${stats.used} od ${stats.total} ušlo',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${stats.percent}%',
                style: TextStyle(
                  color: scheme.primary,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ThickProgress(value: stats.progress),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => openScanner(context, event.id),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('OTVORI SKENER'),
            ),
          ),
        ],
      ),
    );
  }
}
