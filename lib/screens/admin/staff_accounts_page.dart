import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../services/staff_account_service.dart';

/// Manage driver accounts (admins + super admins) or administrator accounts
/// (super admins only). Permissions are enforced by Firestore rules.
class StaffAccountsPage extends StatefulWidget {
  const StaffAccountsPage({super.key, required this.role});

  /// [UserRole.driver] or [UserRole.admin].
  final UserRole role;

  @override
  State<StaffAccountsPage> createState() => _StaffAccountsPageState();
}

class _StaffAccountsPageState extends State<StaffAccountsPage> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: roleToString(widget.role))
          .snapshots();

  bool get _isDriver => widget.role == UserRole.driver;
  String get _noun => _isDriver ? 'driver' : 'administrator';

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      _toast(success);
    } on AuthFailure catch (e) {
      _toast(e.message);
    } on FirebaseException catch (e) {
      _toast(e.code == 'permission-denied'
          ? 'You do not have permission to do this.'
          : 'Failed: ${e.message ?? e.code}');
    } catch (e) {
      _toast('Failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
              child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Could not load accounts. Check your permissions.',
                textAlign: TextAlign.center),
          ));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final users = [
          for (final d in snapshot.data!.docs) AppUser.fromMap(d.id, d.data())
        ]..sort((a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));

        return ListView(padding: const EdgeInsets.all(16), children: [
          Text(_isDriver ? 'Driver accounts' : 'Administrator accounts',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text(
            _isDriver
                ? 'Create driver logins and assign each driver to a bus. A driver can only broadcast for their assigned bus.'
                : 'Create and manage administrator logins. Admins can manage drivers, buses and announcements.',
            style: const TextStyle(color: Colors.black54, height: 1.4),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _editDialog(),
            icon: const Icon(Icons.person_add_alt_1),
            label: Text('Add $_noun'),
          ),
          const SizedBox(height: 10),
          if (users.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text('No $_noun accounts yet.')),
            ),
          for (final u in users) _tile(u),
        ]);
      },
    );
  }

  Widget _tile(AppUser u) {
    final details = <String>[
      u.email,
      if (_isDriver) 'Bus: ${u.busId.isEmpty ? 'Not assigned' : u.busId}',
      if (_isDriver && u.driverId.isNotEmpty) 'ID: ${u.driverId}',
      if (u.phone.isNotEmpty) u.phone,
    ];
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: u.active ? AppColors.lightRed : const Color(0xFFF0F0F0),
          child: Icon(
            _isDriver ? Icons.person_outline : Icons.admin_panel_settings_outlined,
            color: u.active ? AppColors.brand : Colors.grey,
          ),
        ),
        title: Row(children: [
          Expanded(
              child: Text(u.displayName,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          if (!u.active)
            const Text('INACTIVE',
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.black45)),
        ]),
        subtitle: Text(details.join('\n')),
        isThreeLine: details.length > 1,
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            switch (v) {
              case 'edit':
                await _editDialog(existing: u);
              case 'reset':
                await _run(() => AuthService.instance.sendPasswordReset(u.email),
                    'Password reset email sent to ${u.email}.');
              case 'toggle':
                await _run(
                    () => StaffAccountService.instance
                        .updateStaff(u.uid, active: !u.active),
                    u.active ? 'Account deactivated.' : 'Account activated.');
              case 'delete':
                if (await _confirm('Remove ${u.displayName}?',
                    'This removes all app access for this account. You can delete the login itself in Firebase console > Authentication.')) {
                  await _run(
                      () => StaffAccountService.instance.deleteProfile(u.uid),
                      'Access removed.');
                }
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit')),
            const PopupMenuItem(
                value: 'reset', child: Text('Send password reset')),
            PopupMenuItem(
                value: 'toggle',
                child: Text(u.active ? 'Deactivate' : 'Activate')),
            const PopupMenuItem(value: 'delete', child: Text('Remove access')),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirm(String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _editDialog({AppUser? existing}) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final email = TextEditingController(text: existing?.email ?? '');
    final phone = TextEditingController(text: existing?.phone ?? '');
    final driverId = TextEditingController(text: existing?.driverId ?? '');
    final busId = TextEditingController(text: existing?.busId ?? '');
    final formKey = GlobalKey<FormState>();
    final emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

    Widget field(TextEditingController c, String label,
            {String? Function(String?)? validator,
            bool enabled = true,
            TextInputType? keyboard,
            int maxLength = 80}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
            controller: c,
            enabled: enabled,
            keyboardType: keyboard,
            maxLength: maxLength,
            decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                counterText: ''),
            validator: validator,
          ),
        );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add $_noun' : 'Edit $_noun'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              field(name, 'Full name',
                  validator: (v) =>
                      (v ?? '').trim().length < 2 ? 'Enter a name.' : null),
              field(email, 'Email (login)',
                  enabled: existing == null,
                  keyboard: TextInputType.emailAddress,
                  maxLength: 120,
                  validator: (v) => emailRe.hasMatch((v ?? '').trim())
                      ? null
                      : 'Enter a valid email.'),
              field(phone, 'Phone (optional)',
                  keyboard: TextInputType.phone, maxLength: 20),
              if (_isDriver) ...[
                field(driverId, 'Staff / driver ID (optional)', maxLength: 30),
                field(busId, 'Assigned bus ID (e.g. BUS-101)',
                    maxLength: 24, validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return StaffAccountService.busIdPattern.hasMatch(
                          StaffAccountService.normaliseBusId(t))
                      ? null
                      : 'Use letters, numbers, - or _ (2–24 chars).';
                }),
              ],
              if (existing == null)
                const Text(
                  'A password-reset email is sent so the user sets their own password. Nobody else ever knows it.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok == true) {
      if (existing == null) {
        await _run(
          () => StaffAccountService.instance.createStaff(
            role: widget.role,
            email: email.text,
            name: name.text,
            phone: phone.text,
            driverId: driverId.text,
            busId: busId.text,
          ),
          'Account created. A set-password email was sent to ${email.text.trim()}.',
        );
      } else {
        await _run(
          () => StaffAccountService.instance.updateStaff(
            existing.uid,
            name: name.text,
            phone: phone.text,
            driverId: _isDriver ? driverId.text : null,
            busId: _isDriver ? busId.text : null,
          ),
          'Saved.',
        );
      }
    }
    name.dispose();
    email.dispose();
    phone.dispose();
    driverId.dispose();
    busId.dispose();
  }
}
