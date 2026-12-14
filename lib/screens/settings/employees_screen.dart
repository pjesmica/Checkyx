import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../consts/validators.dart';
import '../../models/account.dart';
import '../../models/app_user.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/info_chip.dart';

/// Administrator firme upravlja nalozima zaposlenih (samo svoje firme).
class EmployeesScreen extends StatelessWidget {
  const EmployeesScreen({super.key});

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final me = auth.user;
    final employees = auth.employees;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Zaposleni')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => const _AddEmployeeDialog(),
        ),
        icon: const Icon(Icons.person_add_alt_1_outlined),
        label: const Text('Novi nalog'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: employees.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final a = employees[index];
          final isMe = a.id == me?.id;
          return AppCard(
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    a.role == UserRole.admin
                        ? Icons.admin_panel_settings_outlined
                        : Icons.badge_outlined,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMe ? '${a.name} (vi)' : a.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        a.email,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 6),
                      InfoChip(label: a.role.label),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'password') {
                      showDialog<void>(
                        context: context,
                        builder: (_) => _ResetPasswordDialog(account: a),
                      );
                    } else if (value == 'delete') {
                      final ok = await confirmDialog(
                        context,
                        title: 'Brisanje naloga',
                        message: 'Nalog "${a.email}" biće trajno obrisan.',
                      );
                      if (ok && context.mounted) {
                        final error =
                            context.read<AuthProvider>().removeEmployee(a.id);
                        if (error != null) _snack(context, error);
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'password',
                      child: Text('Nova lozinka'),
                    ),
                    if (!isMe)
                      const PopupMenuItem(
                          value: 'delete', child: Text('Obriši')),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AddEmployeeDialog extends StatefulWidget {
  const _AddEmployeeDialog();

  @override
  State<_AddEmployeeDialog> createState() => _AddEmployeeDialogState();
}

class _AddEmployeeDialogState extends State<_AddEmployeeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _gateCtrl = TextEditingController();
  UserRole _role = UserRole.worker;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _gateCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final error = context.read<AuthProvider>().addEmployee(
          name: _nameCtrl.text,
          email: _emailCtrl.text,
          password: _passCtrl.text,
          role: _role,
          gate: _gateCtrl.text.trim(),
        );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Novi nalog'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                validator: (v) => Validators.notEmpty(v, 'Unesite ime'),
                decoration: const InputDecoration(hintText: 'Ime i prezime'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
                decoration: const InputDecoration(hintText: 'Email adresa'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passCtrl,
                validator: Validators.strongPassword,
                decoration: const InputDecoration(
                  hintText: 'Početna lozinka',
                  helperText: 'Min. 8 znakova, slova, cifra, specijalni znak',
                  helperMaxLines: 2,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _gateCtrl,
                decoration: const InputDecoration(
                  hintText: 'Ulaz / kapija (opciono)',
                ),
              ),
              const SizedBox(height: 16),
              SegmentedButton<UserRole>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                      value: UserRole.worker, label: Text('Kontrolor')),
                  ButtonSegment(
                      value: UserRole.admin, label: Text('Administrator')),
                ],
                selected: {_role},
                onSelectionChanged: (v) => setState(() => _role = v.first),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Otkaži'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Dodaj')),
      ],
    );
  }
}

class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog({required this.account});

  final Account account;

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final error = context
        .read<AuthProvider>()
        .resetPassword(widget.account.id, _passCtrl.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nova lozinka'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.account.email),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passCtrl,
              validator: Validators.strongPassword,
              decoration: const InputDecoration(hintText: 'Nova lozinka'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Otkaži'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Sačuvaj')),
      ],
    );
  }
}
