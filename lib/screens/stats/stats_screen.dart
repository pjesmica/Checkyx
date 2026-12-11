import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../consts/app_colors.dart';
import '../../models/scan_log.dart';
import '../../providers/events_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/screen_app_bar.dart';
import '../../widgets/section_title.dart';
import '../../widgets/stat_card.dart';

/// Statistika jedne baze: ulazi, odnos rezultata i ulazi po satu.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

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

    final selected = events.any((e) => e.id == _dbId)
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
      appBar: screenAppBar(context, title: 'Statistika'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final e in events)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(e.name),
                      selected: e.id == selected,
                      onSelected: (_) => setState(() => _dbId = e.id),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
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
          const SectionTitle('Odnos rezultata', icon: Icons.donut_small_rounded),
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
