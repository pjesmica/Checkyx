import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../consts/app_colors.dart';
import '../../models/event_db.dart';
import '../../models/event_settings.dart';
import '../../providers/auth_provider.dart';
import '../../providers/events_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/screen_app_bar.dart';
import '../../widgets/scan_log_tile.dart';
import '../../widgets/section_title.dart';
import '../../widgets/stat_card.dart';
import '../databases/create_database_screen.dart';
import '../databases/database_detail_screen.dart';
import '../scanner/scanner_screen.dart';
import '../settings/employees_screen.dart';

/// Pregled za administratora: brojke cele firme, aktivna baza i poslednja skeniranja.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onOpenDatabases,
    required this.onOpenHistory,
    required this.onOpenStats,
  });

  final VoidCallback onOpenDatabases;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenStats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final user = context.watch<AuthProvider>().user;
    final data = context.watch<EventsProvider>();
    final events = data.events;
    final totals = data.totals;
    final active = data.activeEvent;
    final recent = data.logs().take(6).toList();
    final percent = totals.percent;

    return Scaffold(
      appBar: screenAppBar(context, title: 'Kontrolni centar'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dobrodošli, ${user?.name ?? ''}',
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  '${events.length} ${events.length == 1 ? 'baza' : 'baza'} · '
                  'podaci su odvojeni za ${user?.orgName ?? 'vašu firmu'}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onOpenDatabases,
                        icon: const Icon(Icons.storage_outlined, size: 18),
                        label: const Text('Baze'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CreateDatabaseScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.add_circle_outline, size: 18),
                        label: const Text('Nova baza'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              StatCard(
                label: 'Ukupno barkodova',
                value: '${totals.total}',
                icon: Icons.storage_outlined,
                caption: 'u ${events.length} baza',
              ),
              StatCard(
                label: 'Ušlo',
                value: '${totals.used}',
                icon: Icons.check_circle_outline,
                color: scheme.primary,
                caption: '$percent% prisutno',
              ),
              StatCard(
                label: 'Preostalo',
                value: '${totals.remaining}',
                icon: Icons.shield_outlined,
                color: scheme.info,
                caption: 'neiskorišćenih karata',
              ),
              StatCard(
                label: 'Skeniranja',
                value: '${totals.totalScans}',
                icon: Icons.history_rounded,
                color: scheme.warning,
                caption: 'zabeleženih događaja',
              ),
            ],
          ),
          const SectionTitle('Aktivna baza', icon: Icons.layers_outlined),
          if (active == null)
            const AppCard(
              child: Text('Još nema baza. Napravite prvu dugmetom "Nova baza".'),
            )
          else
            _ActiveSpotlight(
              event: active,
              stats: data.statsOf(active.id),
              multiple: events.length > 1,
              onOpenHistory: onOpenHistory,
            ),
          SectionTitle(
            'Uživo',
            icon: Icons.bolt_rounded,
            trailing: TextButton(
              onPressed: onOpenHistory,
              child: const Text('Ceo log'),
            ),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: recent.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Još nema skeniranja.',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < recent.length; i++) ...[
                        if (i > 0) const Divider(),
                        ScanLogTile(log: recent[i], compact: true),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _QuickTile(
                  icon: Icons.bar_chart_rounded,
                  title: 'Statistika',
                  subtitle: 'Ulazak po satima',
                  onTap: onOpenStats,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickTile(
                  icon: Icons.groups_outlined,
                  title: 'Zaposleni',
                  subtitle: 'Nalozi i uloge',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const EmployeesScreen()),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActiveSpotlight extends StatelessWidget {
  const _ActiveSpotlight({
    required this.event,
    required this.stats,
    required this.multiple,
    required this.onOpenHistory,
  });

  final EventDb event;
  final EventStats stats;
  final bool multiple;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.read<EventsProvider>();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  event.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (multiple)
                PopupMenuButton<String>(
                  tooltip: 'Promeni bazu',
                  icon: const Icon(Icons.swap_horiz_rounded),
                  onSelected: data.selectEvent,
                  itemBuilder: (_) => [
                    for (final e in data.events)
                      PopupMenuItem(value: e.id, child: Text(e.name)),
                  ],
                ),
            ],
          ),
          if (event.description.isNotEmpty || event.venue.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                [event.venue, event.description]
                    .where((s) => s.isNotEmpty)
                    .join(' · '),
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            '${event.settings.workflow.label} · ${event.settings.defaultMode.label}',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'NAPREDAK ULAZA',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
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
          const SizedBox(height: 8),
          ThickProgress(value: stats.progress),
          const SizedBox(height: 12),
          Row(
            children: [
              _Mini(label: 'Ukupno', value: stats.total),
              _Mini(label: 'Ušlo', value: stats.used, color: scheme.primary),
              _Mini(
                label: 'Preostalo',
                value: stats.remaining,
                color: scheme.info,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ScannerScreen(dbId: event.id),
                    ),
                  ),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('Skeniraj'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DatabaseDetailScreen(dbId: event.id),
                    ),
                  ),
                  icon: const Icon(Icons.folder_open_outlined, size: 18),
                  label: const Text('Otvori bazu'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value, this.color});

  final String label;
  final int value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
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

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text(
            subtitle,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
