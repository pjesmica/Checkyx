import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../consts/app_colors.dart';
import '../../models/event_db.dart';
import '../../models/scan_log.dart';
import '../../providers/events_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/screen_app_bar.dart';
import '../../widgets/section_title.dart';
import '../../widgets/stat_card.dart';

/// Statistika jedne baze: ulazi, odnos rezultata i ulazi po satu.
/// Sa [dbId] prikazuje samo tu bazu (otvara se iz detalja baze),
/// bez njega se baza bira čipovima (kartica Statistika).
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, this.dbId});

  final String? dbId;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  String? _dbId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.watch<EventsProvider>();
    final events = data.events;

    if (events.isEmpty) {
      return Scaffold(
        appBar: screenAppBar(context, title: 'Statistika'),
        body: const EmptyState(
          icon: Icons.bar_chart_rounded,
          title: 'Nema baza',
          subtitle: 'Napravite bazu da biste videli statistiku.',
        ),
      );
    }

    final fixedId = widget.dbId;
    final fixed = fixedId != null && events.any((e) => e.id == fixedId);
    final selected = fixed
        ? fixedId
        : events.any((e) => e.id == _dbId)
            ? _dbId!
            : (data.activeEvent?.id ?? events.first.id);
    final stats = data.statsOf(selected);
    final logs = data.logs(dbId: selected);
    var valid = 0;
    var dup = 0;
    var bad = 0;
    for (final l in logs) {
      switch (l.result) {
        case ScanResult.valid:
        case ScanResult.match:
          valid++;
        case ScanResult.alreadyUsed:
        case ScanResult.cooldown:
          dup++;
        case ScanResult.invalid:
        case ScanResult.blocked:
        case ScanResult.mismatch:
          bad++;
      }
    }
    final totalLogs = valid + dup + bad;
    final hourly = data.hourlyEntries(selected);
    final maxH = hourly.fold<int>(0, (m, v) => v > m ? v : m);

    return Scaffold(
      appBar: fixed
          ? AppBar(title: Text(data.eventById(selected)!.name))
          : screenAppBar(context, title: 'Statistika'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (!fixed) ...[
            _DbSelector(
              event: data.eventById(selected)!,
              count: events.length,
              onTap: () async {
                final id = await _pickDatabase(context, selected);
                if (id != null) setState(() => _dbId = id);
              },
            ),
            const SizedBox(height: 14),
          ],
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.6,
            children: [
              StatCard(
                label: 'Ukupno karata',
                value: '${stats.total}',
                icon: Icons.confirmation_number_outlined,
              ),
              StatCard(
                label: 'Ušlo',
                value: '${stats.used}',
                icon: Icons.login_rounded,
                color: scheme.primary,
                caption: '${stats.percent}%',
              ),
              StatCard(
                label: 'Preostalo',
                value: '${stats.remaining}',
                icon: Icons.hourglass_bottom_rounded,
              ),
              StatCard(
                label: 'Odbijeno',
                value: '${stats.invalidScans}',
                icon: Icons.block_rounded,
                color: scheme.danger,
              ),
            ],
          ),
          const SectionTitle('Protok', icon: Icons.stacked_line_chart_rounded),
          AppCard(child: ThickProgress(value: stats.progress)),
          const SectionTitle('Odnos rezultata',
              icon: Icons.donut_small_rounded),
          AppCard(
            child: totalLogs == 0
                ? Text(
                    'Još nema skeniranja.',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  )
                : Column(
                    children: [
                      _RatioRow(
                        label: 'Uspešno',
                        count: valid,
                        total: totalLogs,
                        color: scheme.primary,
                      ),
                      _RatioRow(
                        label: 'Duplo / prebrzo',
                        count: dup,
                        total: totalLogs,
                        color: scheme.warning,
                      ),
                      _RatioRow(
                        label: 'Nepoznato / blokirano',
                        count: bad,
                        total: totalLogs,
                        color: scheme.danger,
                      ),
                    ],
                  ),
          ),
          const SectionTitle('Ulazi po satu', icon: Icons.schedule_rounded),
          AppCard(
            child: SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var h = 0; h < 24; h++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: maxH == 0
                                      ? 0.02
                                      : (hourly[h] / maxH).clamp(0.02, 1.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: hourly[h] == 0
                                          ? scheme.outlineVariant
                                          : scheme.primary,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              h % 6 == 0 ? '$h' : '',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RatioRow extends StatelessWidget {
  const _RatioRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  final String label;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text('$count (${(pct * 100).round()}%)'),
            ],
          ),
          const SizedBox(height: 6),
          ThickProgress(value: pct, color: color, height: 8),
        ],
      ),
    );
  }
}

String _subtitleOf(EventDb e) =>
    [e.venue, e.eventDate].where((x) => x.trim().isNotEmpty).join(' · ');

/// Kartica sa trenutno izabranom bazom; dodir otvara izbor baze.
class _DbSelector extends StatelessWidget {
  const _DbSelector({
    required this.event,
    required this.count,
    required this.onTap,
  });

  final EventDb event;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sub = _subtitleOf(event);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: [
          Icon(Icons.storage_rounded, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  sub.isEmpty ? 'Ukupno baza: $count' : sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Promeni',
            style: TextStyle(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          Icon(Icons.expand_more_rounded, color: scheme.primary),
        ],
      ),
    );
  }
}

/// Izbor baze sa pretragom, pogodan i kad baza ima mnogo.
Future<String?> _pickDatabase(BuildContext context, String selectedId) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _DbPicker(selectedId: selectedId),
    ),
  );
}

class _DbPicker extends StatefulWidget {
  const _DbPicker({required this.selectedId});

  final String selectedId;

  @override
  State<_DbPicker> createState() => _DbPickerState();
}

class _DbPickerState extends State<_DbPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.watch<EventsProvider>();
    final q = _query.trim().toLowerCase();
    final list = data.events
        .where(
          (e) =>
              q.isEmpty ||
              e.name.toLowerCase().contains(q) ||
              e.venue.toLowerCase().contains(q) ||
              e.eventDate.contains(q),
        )
        .toList();

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Izaberi bazu',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${data.events.length}',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: data.events.length > 8,
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Pretraži po nazivu, mestu ili datumu',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: list.isEmpty
                ? const EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Nema rezultata',
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final e = list[i];
                      final st = data.statsOf(e.id);
                      final sub = _subtitleOf(e);
                      final isSel = e.id == widget.selectedId;
                      return ListTile(
                        selected: isSel,
                        title: Text(
                          e.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (sub.isNotEmpty)
                              Text(
                                sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            const SizedBox(height: 6),
                            ThickProgress(value: st.progress, height: 6),
                          ],
                        ),
                        trailing: isSel
                            ? Icon(Icons.check_rounded, color: scheme.primary)
                            : Text('${st.percent}%'),
                        onTap: () => Navigator.pop(context, e.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
