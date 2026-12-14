import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'consts/demo_data.dart';
import 'consts/theme_data.dart';
import 'providers/auth_provider.dart';
import 'providers/events_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/root_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await _resetOutdatedDemo(prefs);
  runApp(CheckyxApp(prefs: prefs, demoLogos: await _loadDemoLogos()));
}

/// Logo i ikonica demo organizacija iz assets/demo/, kao base64.
Future<Map<String, ({String logo, String icon})>> _loadDemoLogos() async {
  Future<String> b64(String path) async =>
      base64Encode((await rootBundle.load(path)).buffer.asUint8List());
  return {
    for (final e in DemoData.logoAssets.entries)
      e.key: (logo: await b64(e.value.logo), icon: await b64(e.value.icon)),
  };
}

/// Kad se promeni [DemoData.version], brišu se stari lokalni podaci
/// (firme, nalozi, baze, karte, istorija), pa se pravi nov demo.
/// Podešavanja uređaja (zvuk/vibracija) ostaju.
Future<void> _resetOutdatedDemo(SharedPreferences prefs) async {
  const key = 'cx_demo_version';
  if (prefs.getInt(key) == DemoData.version) return;
  for (final k in prefs.getKeys().toList()) {
    if (k == 'orgs' ||
        k == 'accounts' ||
        k == 'session_user_id' ||
        k == 'cx_events' ||
        k == 'cx_logs' ||
        k.startsWith('cx_tickets_')) {
      await prefs.remove(k);
    }
  }
  await prefs.setInt(key, DemoData.version);
}

class CheckyxApp extends StatelessWidget {
  const CheckyxApp({
    super.key,
    required this.prefs,
    this.demoLogos = const {},
  });

  final SharedPreferences prefs;
  final Map<String, ({String logo, String icon})> demoLogos;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthProvider(prefs, demoLogos: demoLogos),
        ),
        ChangeNotifierProvider(create: (_) => SettingsProvider(prefs)),
        // Podaci se uvek vezuju za firmu prijavljenog korisnika.
        ChangeNotifierProxyProvider<AuthProvider, EventsProvider>(
          create: (_) => EventsProvider(prefs),
          update: (_, auth, events) {
            events!.setOrg(auth.user?.orgId);
            return events;
          },
        ),
      ],
      child: Consumer2<SettingsProvider, AuthProvider>(
        builder: (context, settings, auth, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Checkyx',
            theme: AppTheme.light(),
            themeMode: ThemeMode.light,
            home: auth.isLoggedIn ? const RootScreen() : const LoginScreen(),
          );
        },
      ),
    );
  }
}
