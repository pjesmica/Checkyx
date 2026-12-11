import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/scan_log.dart';
import '../../providers/auth_provider.dart';
import '../../providers/events_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/scan_log_tile.dart';
import '../../widgets/screen_app_bar.dart';

enum _ResultFilter { all, valid, problems }

/// Istorija skeniranja. Kontrolor vidi samo svoja skeniranja.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _ResultFilter _filter = _ResultFilter.all;
  String? _dbId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(ScanLog l) {
    final okResult = switch (_filter) {
      _ResultFilter.all => true,
      _ResultFilter.valid => l.result.isSuccess,
      _ResultFilter.problems => !l.result.isSuccess,
    };
    if (!okResult) return false;
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return l.barcode.toLowerCase().contains(q) ||
        l.userEmail.toLowerCase().contains(q) ||
        l.userName.toLowerCase().contains(q) ||
        l.eventName.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final auth = context.watch<AuthProvider>();
    final data = context.watch<EventsProvider>();
    final me = auth.user;
    final isAdmin = auth.isAdmin;

    var logs = data.logs(dbId: _dbId);
    if (!isAdmin && me != null) {
      logs = logs.where((l) => l.userEmail == me.email).toList();
    }
    final filtered = logs.where(_matches).toList();
    final shown = filtered.length > 300 ? filtered.sublist(0, 300) : filtered;

    return Scaffold(
      appBar: screenAppBar(
        context,
        title: 'Istorija',
        actions: [
          IconButton(
            tooltip: 'Kopiraj CSV',
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: filtered.isEmpty
                ? null
                : () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await Clipboard.setData(
                      ClipboardData(text: EventsProvider.logsToCsv(filtered)),
                    );
                    messenger.showSnackBar(
                      const SnackBar(content: Text('CSV je kopiran.')),
                    );
                  },
          ),
          if (isAdmin && _dbId != null)
            IconButton(
              tooltip: 'Obriši istoriju baze',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                final id = _dbId!;
                final ok = await confirmDialog(
                  context,
                  title: 'Brisanje istorije',
                  message: 'Istorija skeniranja izabrane baze biće obrisana.',
                );
                if (ok) data.clearLogs(id);
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: 'Pretraga: kod, kontrolor, baza...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                for (final f in _ResultFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(switch (f) {
                        _ResultFilter.all => 'Sve',
                        _ResultFilter.valid => 'Uspešno',
                        _ResultFilter.problems => 'Problemi',
                      }),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
                Container(
                  width: 1,
                  height: 24,
                  color: scheme.outlineVariant,
                  margin: const EdgeInsets.only(right: 8),
                ),
                ChoiceChip(
                  label: const Text('Sve baze'),
                  selected: _dbId == null,
                  onSelected: (_) => setState(() => _dbId = null),
                ),
                for (final e in data.events)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(e.name),
                      selected: _dbId == e.id,
                      onSelected: (_) => setState(() => _dbId = e.id),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? const EmptyState(
                    icon: Icons.history_rounded,
                    title: 'Nema zapisa',
                    subtitle: 'Skeniranja će se pojaviti ovde.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: shown.length,
                    separatorBuilder: (context, index) =>
                        Divider(height: 1, color: scheme.outlineVariant),
                    itemBuilder: (context, i) => ScanLogTile(log: shown[i]),
                  ),
          ),
        ],
      ),
    );
  }
}
