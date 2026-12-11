import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'consts/theme_data.dart';
import 'providers/auth_provider.dart';
import 'providers/events_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/shell/root_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(CheckyxApp(prefs: prefs));
}

class CheckyxApp extends StatelessWidget {
  const CheckyxApp({super.key, required this.prefs});

  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider(prefs)),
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
            darkTheme: AppTheme.dark(),
            themeMode: settings.themeMode,
            home: auth.isLoggedIn ? const RootScreen() : const LoginScreen(),
          );
        },
      ),
    );
  }
}
