import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/app_user.dart';
import '../../models/event_settings.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/org_logo.dart';
import '../../widgets/screen_app_bar.dart';
import '../../widgets/section_title.dart';
import '../integrations/integrations_screen.dart';
import '../settings/employees_screen.dart';

/// "Još" (administrator) / "Profil" (kontrolor).
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<void> _rename(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final ctrl = TextEditingController(text: auth.organization?.name ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Naziv firme'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Naziv'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Otkaži'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sačuvaj'),
          ),
        ],
      ),
    );
    final name = ctrl.text;
    if (ok != true || !context.mounted) return;
    final err = auth.renameOrganization(name);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _editLogo(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final hasLogo = auth.organization?.logoBase64 != null;
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.all(24),
            alignment: Alignment.center,
            child: const OrgLogo(maxHeight: 120),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(hasLogo ? 'Zameni logo' : 'Izaberi logo iz galerije'),
            subtitle: const Text('Prikazuje se na belom ekranu za skeniranje'),
            onTap: () => Navigator.pop(ctx, 'pick'),
          ),
          if (hasLogo)
            ListTile(
              leading: Icon(Icons.delete_outline,
                  color: Theme.of(ctx).colorScheme.error),
              title: const Text('Ukloni logo'),
              onTap: () => Navigator.pop(ctx, 'remove'),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
    if (action == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    String? err;
    if (action == 'remove') {
      err = auth.setOrganizationLogo(null);
    } else {
      try {
        final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: 800,
          maxHeight: 800,
          imageQuality: 85,
        );
        if (file == null) return;
        err = auth.setOrganizationLogo(await file.readAsBytes());
      } catch (_) {
        err = 'Slika nije mogla da se učita.';
      }
    }
    if (err != null) messenger.showSnackBar(SnackBar(content: Text(err)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final auth = context.watch<AuthProvider>();
    final settings = context.watch<SettingsProvider>();
    final user = auth.user;
    final isAdmin = auth.isAdmin;

    return Scaffold(
      appBar: screenAppBar(context, title: isAdmin ? 'Još' : 'Profil'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          AppCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    isAdmin
                        ? Icons.admin_panel_settings_outlined
                        : Icons.qr_code_scanner_rounded,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (user?.name.isNotEmpty ?? false)
                            ? user!.name
                            : (user?.email ?? ''),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        user?.email ?? '',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        '${user?.role.label ?? ''} · ${user?.orgName ?? ''}'
                        '${(user?.gate.isNotEmpty ?? false) ? ' · ${user!.gate}' : ''}',
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (isAdmin) ...[
            const SectionTitle('Firma', icon: Icons.business_outlined),
            _NavTile(
              icon: Icons.edit_outlined,
              title: 'Naziv firme',
              subtitle: auth.organization?.name ?? '',
              onTap: () => _rename(context),
            ),
            _NavTile(
              icon: Icons.image_outlined,
              title: 'Logo firme',
              subtitle: auth.organization?.logoBase64 == null
                  ? 'Nije postavljen'
                  : 'Postavljen',
              onTap: () => _editLogo(context),
            ),
            _NavTile(
              icon: Icons.groups_outlined,
              title: 'Zaposleni',
              subtitle: 'Nalozi kontrolora i administratora',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EmployeesScreen()),
              ),
            ),
            _NavTile(
              icon: Icons.hub_outlined,
              title: 'Integracije',
              subtitle: 'Webhook, API, pametni filteri',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const IntegrationsScreen()),
              ),
            ),
          ],
          const SectionTitle('Izgled', icon: Icons.palette_outlined),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_outlined),
                label: Text('Svetla'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_outlined),
                label: Text('Tamna'),
              ),
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_outlined),
                label: Text('Sistem'),
              ),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (v) => settings.setThemeMode(v.first),
          ),
          const SectionTitle('Skener', icon: Icons.volume_up_outlined),
          SegmentedButton<FeedbackMode>(
            segments: [
              for (final f in FeedbackMode.values)
                ButtonSegment(
                  value: f,
                  icon: Icon(f.icon),
                  label: Text(switch (f) {
                    FeedbackMode.soundAndVibrate => 'Zvuk',
                    FeedbackMode.vibrateOnly => 'Vibr.',
                    FeedbackMode.muted => 'Nečujno',
                  }),
                ),
            ],
            selected: {settings.feedbackMode},
            onSelectionChanged: (v) => settings.setFeedbackMode(v.first),
          ),
          const SizedBox(height: 28),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: scheme.error,
              side: BorderSide(color: scheme.error),
            ),
            onPressed: () async {
              final ok = await confirmDialog(
                context,
                title: 'Odjava',
                message: 'Da li želite da se odjavite?',
                confirmLabel: 'Odjavi me',
              );
              if (ok) auth.logout();
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Odjava'),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'Checkyx · verzija 1.0.0',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
