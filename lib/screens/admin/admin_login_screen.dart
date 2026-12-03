import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../widgets/staff_login_form.dart';
import 'admin_dashboard_screen.dart';

/// Entry point for Admin and Super Admin.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  static const _roles = {UserRole.admin, UserRole.superAdmin};
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final admin = await AuthService.instance.currentStaff(_roles);
    if (!mounted) return;
    if (admin != null) {
      _open(admin);
    } else {
      setState(() => _checking = false);
    }
  }

  void _open(AppUser admin) {
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => AdminDashboardScreen(initialProfile: admin),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.brand),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Administrator',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      ),
      body: _checking
          ? const Center(child: CircularProgressIndicator())
          : StaffLoginForm(
              title: 'UPM Bus Management',
              subtitle: 'Sign in using an authorised administrator account.',
              icon: Icons.admin_panel_settings_outlined,
              allowedRoles: _roles,
              onSignedIn: _open,
            ),
    );
  }
}
