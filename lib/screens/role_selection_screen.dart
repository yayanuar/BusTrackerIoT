import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/settings/settings_controller.dart';
import '../data/upm_schedule.dart';
import '../services/auth_service.dart';
import 'admin/admin_login_screen.dart';
import 'driver/driver_screen.dart';
import 'student/student_home_screen.dart';

/// Landing page: choose Student, Driver or Administrator.
class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen>
    with TickerProviderStateMixin {
  static const Color primaryColor = Color(0xFFCA0026);
  static const Color inkColor = Color(0xFF292323);
  static const Color mutedColor = Color(0xFF827779);
  static const Color creamColor = Color(0xFFFAF6F2);
  static const Color blushColor = Color(0xFFF5E6E6);
  static const Color liveGreen = Color(0xFF5BE585);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final Animation<double> _fade =
      CurvedAnimation(parent: _controller, curve: Curves.easeOut);
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.07),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  bool _busesRunning = UpmSchedule.isServiceRunning();
  Timer? _serviceTimer;

  @override
  void initState() {
    super.initState();
    _serviceTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final running = UpmSchedule.isServiceRunning();
      if (running != _busesRunning && mounted) {
        setState(() => _busesRunning = running);
      }
      _syncPulse();
    });
    _syncPulse();
    _controller.forward();
  }

  /// Only animate the pulse while buses are running (saves battery).
  void _syncPulse() {
    if (_busesRunning && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!_busesRunning) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _serviceTimer?.cancel();
    _controller.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _openStudent() async {
    await AuthService.instance.ensureStudentSession();
    if (!mounted) return;
    _open(const StudentHomeScreen());
  }

  void _open(Widget screen) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settingsController,
      builder: (context, _) => Scaffold(
        backgroundColor: creamColor,
        body: Stack(children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/background2.png',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const ColoredBox(color: Color(0xFF5A1420)),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF2B0A10).withValues(alpha: 0.78),
                    const Color(0xFF2B0A10).withValues(alpha: 0.38),
                    const Color(0xFF2B0A10).withValues(alpha: 0.05),
                    const Color(0xFF2B0A10).withValues(alpha: 0.45),
                  ],
                  stops: const [0.0, 0.20, 0.45, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(children: [
              _buildHeader(),
              const Spacer(),
              SlideTransition(
                position: _slide,
                child: FadeTransition(
                  opacity: _fade,
                  child: _buildBottomPanel(context),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 0),
      child: FadeTransition(
        opacity: _fade,
        child: Row(children: [
          Container(
            height: 80,
            width: 130,
            padding: const EdgeInsets.all(1),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Image.asset(
              'assets/images/upm_logo.png',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Icon(Icons.school_outlined,
                  color: primaryColor, size: 36),
            ),
          ),
          const Spacer(),
          _buildLiveChip(),
        ]),
      ),
    );
  }

  Widget _buildLiveChip() {
    final statusColor = _busesRunning ? liveGreen : const Color(0xFFFF8A80);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: _pulse,
          builder: (context, _) {
            final v = _busesRunning ? _pulse.value : 0.0;
            return Container(
              height: 8,
              width: 8,
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
                boxShadow: _busesRunning
                    ? [
                        BoxShadow(
                          color: statusColor.withValues(alpha: 0.55 * v),
                          blurRadius: 3 + 6 * v,
                          spreadRadius: 1 + 2 * v,
                        ),
                      ]
                    : const [],
              ),
            );
          },
        ),
        const SizedBox(width: 7),
        Text(
          _busesRunning
              ? settingsController.tr('role_buses_running')
              : settingsController.tr('role_service_ended'),
          style: GoogleFonts.dmSans(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ]),
    );
  }

  Widget _buildBottomPanel(BuildContext context) {
    final c = settingsController;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: creamColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
      ),
      padding: EdgeInsets.fromLTRB(
          25, 28, 25, 20 + MediaQuery.of(context).padding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 22,
              height: 2.5,
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'UNIVERSITI PUTRA MALAYSIA',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSans(
                  color: primaryColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
            c.tr('role_title'),
            style: GoogleFonts.playfairDisplay(
              color: inkColor,
              fontSize: 31,
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            c.tr('role_tagline'),
            style: GoogleFonts.dmSans(color: mutedColor, fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 18),
          Material(
            color: primaryColor,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _openStudent,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          c.tr('role_student'),
                          style: GoogleFonts.dmSans(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.tr('role_student_sub'),
                          style: GoogleFonts.dmSans(
                            color: const Color(0xFFFFDDE2),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 44,
                    width: 44,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.arrow_outward_rounded,
                        color: primaryColor, size: 22),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(children: [
            const Expanded(child: Divider(color: Color(0xFFE8DDDA))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                c.tr('role_not_student'),
                style: GoogleFonts.dmSans(
                  color: mutedColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.8,
                ),
              ),
            ),
            const Expanded(child: Divider(color: Color(0xFFE8DDDA))),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: _RoleTile(
                icon: Icons.directions_bus_filled_rounded,
                title: c.tr('role_driver'),
                subtitle: c.tr('role_driver_sub'),
                onTap: () => _open(const DriverScreen()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _RoleTile(
                icon: Icons.admin_panel_settings_outlined,
                title: c.tr('role_admin'),
                subtitle: c.tr('role_admin_sub'),
                onTap: () => _open(const AdminLoginScreen()),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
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
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFEBDFDC)),
          ),
          child: Row(children: [
            Container(
              height: 38,
              width: 38,
              decoration: BoxDecoration(
                color: _RoleSelectionScreenState.blushColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon,
                  size: 20, color: _RoleSelectionScreenState.primaryColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.dmSans(
                      color: _RoleSelectionScreenState.inkColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.dmSans(
                      color: _RoleSelectionScreenState.mutedColor,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
