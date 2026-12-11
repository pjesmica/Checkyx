import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../dashboard/dashboard_screen.dart';
import '../databases/databases_screen.dart';
import '../history/history_screen.dart';
import '../more/more_screen.dart';
import '../stats/stats_screen.dart';

/// Glavni ekran sa donjom navigacijom. Kartice zavise od uloge:
/// administrator: Pregled, Baze, Istorija, Statistika, Još
/// kontrolor:     Baze, Istorija, Profil
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().isAdmin;

    final List<Widget> pages;
    final List<NavigationDestination> destinations;

    if (isAdmin) {
      pages = [
        DashboardScreen(
          onOpenDatabases: () => _go(1),
          onOpenHistory: () => _go(2),
          onOpenStats: () => _go(3),
        ),
        const DatabasesScreen(),
        const HistoryScreen(),
        const StatsScreen(),
        const MoreScreen(),
      ];
      destinations = const [
        NavigationDestination(
          icon: Icon(Icons.space_dashboard_outlined),
          selectedIcon: Icon(Icons.space_dashboard_rounded),
          label: 'Pregled',
        ),
        NavigationDestination(
          icon: Icon(Icons.storage_outlined),
          selectedIcon: Icon(Icons.storage_rounded),
          label: 'Baze',
        ),
        NavigationDestination(
          icon: Icon(Icons.history),
          selectedIcon: Icon(Icons.history_rounded),
          label: 'Istorija',
        ),
        NavigationDestination(
          icon: Icon(Icons.bar_chart_outlined),
          selectedIcon: Icon(Icons.bar_chart_rounded),
          label: 'Statistika',
        ),
        NavigationDestination(
          icon: Icon(Icons.menu_rounded),
          selectedIcon: Icon(Icons.menu_open_rounded),
          label: 'Još',
        ),
      ];
    } else {
      pages = const [
        DatabasesScreen(),
        HistoryScreen(),
        MoreScreen(),
      ];
      destinations = const [
        NavigationDestination(
          icon: Icon(Icons.qr_code_scanner),
          selectedIcon: Icon(Icons.qr_code_scanner),
          label: 'Skeniraj',
        ),
        NavigationDestination(
          icon: Icon(Icons.history),
          selectedIcon: Icon(Icons.history_rounded),
          label: 'Istorija',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profil',
        ),
      ];
    }

    final index = _index >= pages.length ? 0 : _index;

    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: _go,
        destinations: destinations,
      ),
    );
  }
}
