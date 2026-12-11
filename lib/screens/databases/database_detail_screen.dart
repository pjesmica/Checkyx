import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../consts/app_colors.dart';
import '../../models/ticket.dart';
import '../../providers/events_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/info_chip.dart';
import '../../widgets/progress_bar.dart';
import 'database_settings_screen.dart';
import 'databases_screen.dart' show openScanner;
import 'ticket_sheets.dart';

enum _Filter { all, unused, used, blocked }

/// Detalji baze: statistika i spisak karata (samo za administratora).
class DatabaseDetailScreen extends StatefulWidget {
  const DatabaseDetailScreen({super.key, required this.dbId});

  final String dbId;

  @override
  State<DatabaseDetailScreen> createState() => _DatabaseDetailScreenState();
}

class _DatabaseDetailScreenState extends State<DatabaseDetailScreen> {
  final _searchCtrl = TextEditingController();
  _Filter _filter = _Filter.all;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _filterLabel(_Filter f) => switch (f) {
        _Filter.all => 'Sve',
        _Filter.unused => 'Neiskorišćene',
        _Filter.used => 'Iskorišćene',
        _Filter.blocked => 'Blokirane',
      };

  bool _matches(Ticket t) {
    final okFilter = switch (_filter) {
      _Filter.all => true,
      _Filter.unused => t.status == TicketStatus.unused,
      _Filter.used => t.status == TicketStatus.used,
      _Filter.blocked => t.status == TicketStatus.blocked,
    };
    if (!okFilter) return false;
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return t.barcode.toLowerCase().contains(q) ||
        t.holderName.toLowerCase().contains(q) ||
        t.tier.toLowerCase().contains(q) ||
        (t.pairedWristband ?? '').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = context.watch<EventsProvider>();
    final event = data.eventById(widget.dbId);
    if (event == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.storage_outlined,
          title: 'Baza ne postoji',
        ),
      );
    }

    final stats = data.statsOf(widget.dbId);
    final tickets = data.ticketsOf(widget.dbId).where(_matches).toList();
    final shown = tickets.length > 300 ? tickets.sublist(0, 300) : tickets;

    return Scaffold(
      appBar: AppBar(
        title: Text(event.name),
        actions: [
          IconButton(
            tooltip: 'Podešavanja',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DatabaseSettingsScreen(dbId: widget.dbId),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Izvezi CSV',
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await Clipboard.setData(
                ClipboardData(text: data.exportTicketsCsv(widget.dbId)),
              );
              messenger.showSnackBar(
                const SnackBar(content: Text('CSV je kopiran u clipboard.')),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddTicketSheet(context, dbId: widget.dbId),
        icon: const Icon(Icons.add),
        label: const Text('Karta'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Kpi(label: 'Ukupno', value: stats.total),
                    _Kpi(
                      label: 'Ušlo',
                      value: stats.used,
                      color: scheme.primary,
                    ),
                    _Kpi(label: 'Preostalo', value: stats.remaining),
                    _Kpi(
                      label: 'Blokirano',
                      value: stats.blocked,
                      color: scheme.danger,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ThickProgress(value: stats.progress),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => openScanner(context, widget.dbId),
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: const Text('SKENER'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                      onPressed: () =>
                          showAppendSheet(context, dbId: widget.dbId),
                      icon: const Icon(Icons.playlist_add_rounded),
                      label: const Text('Kodovi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: InputDecoration(
              hintText: 'Pretraga: barkod, ime, kategorija...',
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
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_filterLabel(f)),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: EmptyState(
                icon: Icons.confirmation_number_outlined,
                title: 'Nema karata',
                subtitle: 'Promenite pretragu ili dodajte nove kodove.',
              ),
            )
          else
            for (final t in shown)
              _TicketTile(
                ticket: t,
                onTap: () => showTicketSheet(
                  context,
                  dbId: widget.dbId,
                  ticketId: t.id,
                ),
              ),
          if (tickets.length > shown.length)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: Text(
                  'Prikazano ${shown.length} od ${tickets.length}. Suzite pretragu.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, this.color});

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
              fontWeight: FontWeight.w900,
              color: color ?? scheme.onSurface,
            ),
          ),
          Text(
            label,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _TicketTile extends StatelessWidget {
  const _TicketTile({required this.ticket, required this.onTap});

  final Ticket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (ticket.status) {
      TicketStatus.unused => scheme.primary,
      TicketStatus.used => scheme.info,
      TicketStatus.blocked => scheme.danger,
    };
    final icon = switch (ticket.status) {
      TicketStatus.unused => Icons.radio_button_unchecked_rounded,
      TicketStatus.used => Icons.check_circle_rounded,
      TicketStatus.blocked => Icons.block_rounded,
    };
    final extra = [
      if (ticket.holderName.isNotEmpty) ticket.holderName,
      if (ticket.tier.isNotEmpty) ticket.tier,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ticket.barcode,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (extra.isNotEmpty)
                    Text(
                      extra,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                InfoChip(label: ticket.passType.shortLabel, color: color),
                if (ticket.pairedWristband != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Icon(Icons.link_rounded,
                        size: 16, color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
