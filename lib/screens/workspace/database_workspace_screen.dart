import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../consts/formatters.dart';
import '../../models/scan_log.dart';
import '../../providers/auth_provider.dart';
import '../../providers/events_provider.dart';
import '../../widgets/org_logo.dart';
import '../databases/database_settings_screen.dart';
import '../databases/ticket_sheets.dart';
import '../scanner/scanner_screen.dart';
import '../stats/stats_screen.dart';

/// Otvara bazu: beli početni ekran sa logom firme i donjim menijem.
void openDatabase(BuildContext context, String dbId, {int tab = 0}) {
  context.read<EventsProvider>().selectEvent(dbId);
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => DatabaseWorkspaceScreen(dbId: dbId, initialTab: tab),
    ),
  );
}

/// Jedna baza, tri kartice: Skeniranje, Kodovi, Skenirano.
class DatabaseWorkspaceScreen extends StatefulWidget {
  const DatabaseWorkspaceScreen({
    super.key,
    required this.dbId,
    this.initialTab = 0,
  });

  final String dbId;
  final int initialTab;

  @override
  State<DatabaseWorkspaceScreen> createState() =>
      _DatabaseWorkspaceScreenState();
}

class _DatabaseWorkspaceScreenState extends State<DatabaseWorkspaceScreen> {
  late int _index = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final event = context.watch<EventsProvider>().eventById(widget.dbId);
    if (event == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Baza ne postoji.')),
      );
    }

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          _ScanHome(dbId: widget.dbId),
          _CodesTab(dbId: widget.dbId),
          _ScannedTab(dbId: widget.dbId),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.qr_code_scanner),
              label: 'Skeniranje',
            ),
            NavigationDestination(
              icon: Icon(Icons.list),
              label: 'Kodovi',
            ),
            NavigationDestination(
              icon: Icon(Icons.history),
              label: 'Skenirano',
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Skeniranje

/// Beli ekran sa logom. Dodir bilo gde otvara kameru; posle očitane
/// karte skener se zatvara i vraća ovde.
class _ScanHome extends StatelessWidget {
  const _ScanHome({required this.dbId});

  final String dbId;

  @override
  Widget build(BuildContext context) {
    final event = context.watch<EventsProvider>().eventById(dbId);
    final isAdmin = context.watch<AuthProvider>().isAdmin;
    if (event == null) return const SizedBox.shrink();

    // Uvek beo, i u tamnoj temi, da logo firme izgleda kako treba.
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        surfaceTintColor: Colors.transparent,
        title: Text(event.name),
        actions: [
          if (isAdmin) ...[
            IconButton(
              tooltip: 'Statistika',
              icon: const Icon(Icons.bar_chart),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => StatsScreen(dbId: dbId)),
              ),
            ),
            IconButton(
              tooltip: 'Podešavanja',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DatabaseSettingsScreen(dbId: dbId),
                ),
              ),
            ),
          ],
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ScannerScreen(dbId: dbId, returnAfterScan: true),
          ),
        ),
        child: const SizedBox.expand(
          child: Column(
            children: [
              Spacer(flex: 2),
              OrgLogo(maxWidth: 260, maxHeight: 180),
              Spacer(flex: 2),
              Text(
                'Dodirnite ekran za skeniranje',
                style: TextStyle(color: Colors.black45, fontSize: 15),
              ),
              SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Kodovi

/// Spisak svih kodova ubačenih u bazu.
class _CodesTab extends StatefulWidget {
  const _CodesTab({required this.dbId});

  final String dbId;

  @override
  State<_CodesTab> createState() => _CodesTabState();
}

class _CodesTabState extends State<_CodesTab> {
  String _query = '';

  Future<void> _onMenu(String action, EventsProvider data) async {
    switch (action) {
      case 'append':
        await showAppendSheet(context, dbId: widget.dbId);
      case 'csv':
        await showAppendSheet(context, dbId: widget.dbId, pickCsv: true);
      case 'add':
        await showAddTicketSheet(context, dbId: widget.dbId);
      case 'export':
        final messenger = ScaffoldMessenger.of(context);
        await Clipboard.setData(
          ClipboardData(text: data.exportTicketsCsv(widget.dbId)),
        );
        messenger.showSnackBar(
          const SnackBar(content: Text('CSV je kopiran.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<EventsProvider>();
    final isAdmin = context.watch<AuthProvider>().isAdmin;
    final all = data.ticketsOf(widget.dbId);
    final q = _query.toLowerCase();
    final codes = q.isEmpty
        ? all
        : all.where((t) => t.barcode.toLowerCase().contains(q)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Kodovi (${all.length})'),
        actions: [
          if (isAdmin)
            PopupMenuButton<String>(
              onSelected: (v) => _onMenu(v, data),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'append', child: Text('Dodaj kodove')),
                PopupMenuItem(value: 'csv', child: Text('Uvezi CSV fajl')),
                PopupMenuItem(value: 'add', child: Text('Dodaj jednu kartu')),
                PopupMenuItem(value: 'export', child: Text('Izvezi CSV')),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: const InputDecoration(
                hintText: 'Pretraga',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: codes.isEmpty
                ? Center(
                    child:
                        Text(all.isEmpty ? 'Nema kodova.' : 'Nema rezultata.'),
                  )
                : ListView.separated(
                    itemCount: codes.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final t = codes[i];
                      return ListTile(
                        dense: true,
                        title: Text(
                          t.barcode,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 15,
                          ),
                        ),
                        onTap: isAdmin
                            ? () => showTicketSheet(
                                  context,
                                  dbId: widget.dbId,
                                  ticketId: t.id,
                                )
                            : null,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Skenirano

/// Istorija skeniranja ove baze, uspešna i neuspešna, sa porukom.
class _ScannedTab extends StatelessWidget {
  const _ScannedTab({required this.dbId});

  final String dbId;

  @override
  Widget build(BuildContext context) {
    final logs = context.watch<EventsProvider>().logs(dbId: dbId);
    final ok = logs.where((l) => l.result.isSuccess).length;

    return Scaffold(
      appBar: AppBar(title: Text('Skenirano (${logs.length})')),
      body: logs.isEmpty
          ? const Center(child: Text('Još nema skeniranja.'))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Uspešno: $ok   Neuspešno: ${logs.length - ok}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    itemCount: logs.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (_, i) => _LogRow(log: logs[i]),
                  ),
                ),
              ],
            ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.log});

  final ScanLog log;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final who = log.userName.isNotEmpty ? log.userName : log.userEmail;
    final message = log.details.isNotEmpty ? log.details : log.result.label;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  log.barcode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 15),
                ),
              ),
              Text(
                formatShort(log.scannedAt),
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            log.result.label,
            style: TextStyle(
              color: log.result.color,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (message != log.result.label) Text(message),
          Text(who, style: TextStyle(color: muted, fontSize: 12)),
        ],
      ),
    );
  }
}
