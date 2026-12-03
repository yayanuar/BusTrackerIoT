import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../data/upm_routes.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../services/driver_tracking_service.dart';
import '../../widgets/staff_login_form.dart';

/// Driver area. Only signed-in accounts with role `driver` can broadcast, and
/// only for the bus assigned to them by an administrator (enforced by
/// Firestore rules, not just this UI).
class DriverScreen extends StatefulWidget {
  const DriverScreen({super.key});

  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen> {
  AppUser? _driver;
  bool _checking = true;
  StreamSubscription<AppUser?>? _profileSub;

  String _routeId = UpmRoutes.all.first.id;
  DriverTrackingService? _tracking;
  bool _ending = false;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final driver =
        await AuthService.instance.currentStaff({UserRole.driver});
    if (!mounted) return;
    setState(() => _checking = false);
    if (driver != null) _onSignedIn(driver);
  }

  void _onSignedIn(AppUser driver) {
    setState(() => _driver = driver);
    _profileSub?.cancel();
    // React immediately if an admin deactivates or reassigns this driver.
    _profileSub =
        AuthService.instance.watchProfile(driver.uid).listen((profile) async {
      if (!mounted) return;
      if (profile == null || !profile.isDriver) {
        await _endTrip(silent: true);
        await AuthService.instance.signOutStaff();
        if (!mounted) return;
        setState(() => _driver = null);
        _snack('Your driver access was removed by an administrator.');
        return;
      }
      if (_tracking != null && profile.busId != _driver?.busId) {
        await _endTrip(silent: true);
        _snack('Your assigned bus changed. Start the trip again.');
      }
      setState(() => _driver = profile);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    final t = _tracking;
    if (t != null) {
      // Leaving the screen ends the trip (also guarded by PopScope).
      t.stop().whenComplete(t.dispose);
    }
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _startTrip() async {
    final d = _driver;
    if (d == null || d.busId.isEmpty) return;
    final service = DriverTrackingService(
      busId: d.busId,
      routeId: _routeId,
      driverName: d.displayName,
      driverUid: d.uid,
    );
    setState(() => _tracking = service);
    await service.start();
    if (service.status.value.state == TrackingState.error) {
      final msg = service.status.value.message;
      service.dispose();
      if (mounted) setState(() => _tracking = null);
      if (msg != null) _snack(msg);
    }
  }

  Future<void> _endTrip({bool silent = false}) async {
    final t = _tracking;
    if (t == null || _ending) return;
    setState(() => _ending = true);
    await t.stop();
    final msg = t.status.value.message;
    t.dispose();
    if (!mounted) return;
    setState(() {
      _tracking = null;
      _ending = false;
    });
    if (!silent) _snack(msg ?? 'Trip ended.');
  }

  Future<bool> _confirmEnd() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End current trip?'),
        content: const Text(
            'Students will stop seeing this bus on the live map.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('End trip')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _leave() async {
    if (_tracking != null) {
      if (!await _confirmEnd()) return;
      await _endTrip();
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _signOut() async {
    await AuthService.instance.signOutStaff();
    _profileSub?.cancel();
    if (mounted) setState(() => _driver = null);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _tracking == null && !_ending,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: AppColors.brand),
            tooltip: settingsController.tr('back_to_start'),
            onPressed: _ending ? null : _leave,
          ),
          title: const Text('Driver',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          actions: [
            if (_driver != null)
              IconButton(
                tooltip: 'Sign out',
                onPressed: _tracking == null ? _signOut : null,
                icon: const Icon(Icons.logout),
              ),
          ],
        ),
        body: _checking
            ? const Center(child: CircularProgressIndicator())
            : _driver == null
                ? StaffLoginForm(
                    title: 'Driver sign in',
                    subtitle:
                        'Use the driver account created for you by the UPM bus administrator.',
                    icon: Icons.directions_bus_filled_rounded,
                    allowedRoles: const {UserRole.driver},
                    onSignedIn: _onSignedIn,
                  )
                : _buildTrip(_driver!),
      ),
    );
  }

  Widget _buildTrip(AppUser d) {
    final tracking = _tracking;
    final hasBus = d.busId.isNotEmpty;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        color: Colors.white,
        elevation: 0,
        child: ListTile(
          leading: const CircleAvatar(
            backgroundColor: AppColors.lightRed,
            child: Icon(Icons.badge_outlined, color: AppColors.brand),
          ),
          title: Text(d.displayName,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(hasBus
              ? 'Assigned bus: ${d.busId}'
              : 'No bus assigned. Ask an administrator to assign one.'),
        ),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _routeId,
        decoration: const InputDecoration(
          labelText: 'Route',
          prefixIcon: Icon(Icons.alt_route),
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
        items: [
          for (final r in UpmRoutes.all)
            DropdownMenuItem(value: r.id, child: Text(r.title)),
        ],
        onChanged: tracking != null
            ? null
            : (v) => setState(() => _routeId = v ?? _routeId),
      ),
      const SizedBox(height: 20),
      SizedBox(
        height: 56,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: tracking != null ? AppColors.darkText : AppColors.brand,
          ),
          icon: Icon(tracking != null ? Icons.stop_circle : Icons.play_circle),
          label: Text(
            _ending
                ? 'Ending trip…'
                : tracking != null
                    ? 'End trip'
                    : 'Start trip',
            style: const TextStyle(fontSize: 16),
          ),
          onPressed: _ending || !hasBus
              ? null
              : tracking != null
                  ? () async {
                      if (await _confirmEnd()) await _endTrip();
                    }
                  : _startTrip,
        ),
      ),
      const SizedBox(height: 20),
      if (tracking != null)
        ValueListenableBuilder<DriverTrackingStatus>(
          valueListenable: tracking.status,
          builder: (context, s, _) => _statusCard(s),
        )
      else
        const _Tips(),
    ]);
  }

  Widget _statusCard(DriverTrackingStatus s) {
    final fix = s.fix;
    final acc = s.rawAccuracyM;
    final quality = acc == null
        ? ('Waiting for GPS…', Colors.grey)
        : acc <= 10
            ? ('Good', AppColors.green)
            : acc <= 25
                ? ('Fair', const Color(0xFFF2A007))
                : ('Poor', AppColors.brand);
    String ago(DateTime? t) => t == null
        ? '—'
        : '${DateTime.now().difference(t).inSeconds}s ago';

    return Card(
      color: Colors.white,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.sensors,
                color: s.state == TrackingState.tracking
                    ? AppColors.green
                    : Colors.grey),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                s.state == TrackingState.starting
                    ? 'Starting GPS…'
                    : 'Broadcasting live location',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: quality.$2.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('GPS: ${quality.$1}',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: quality.$2)),
            ),
          ]),
          const Divider(height: 24),
          if (fix == null)
            const Text('Waiting for first GPS fix…')
          else ...[
            _row('Speed (filtered)', '${fix.speedKmh.toStringAsFixed(1)} km/h'),
            _row('Heading', '${fix.headingDeg.toStringAsFixed(0)}°'),
            _row('Raw GPS accuracy',
                acc == null ? '—' : '±${acc.toStringAsFixed(0)} m'),
            _row('Filtered accuracy',
                '±${fix.positionStdDevM.toStringAsFixed(1)} m'),
            _row('Position',
                '${fix.position.latitude.toStringAsFixed(5)}, ${fix.position.longitude.toStringAsFixed(5)}'),
          ],
          _row('Last upload', ago(s.lastUpload)),
          _row('Uploads / rejected jumps', '${s.uploadsOk} / ${s.rejectedFixes}'),
          if (s.message != null) ...[
            const SizedBox(height: 10),
            Text(s.message!, style: const TextStyle(color: AppColors.brand)),
          ],
          const SizedBox(height: 10),
          const Text(
            'Keep the app open or in the background. A notification shows while the trip is active.',
            style: TextStyle(fontSize: 11, color: AppColors.greyText),
          ),
        ]),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: AppColors.greyText))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}

class _Tips extends StatelessWidget {
  const _Tips();

  @override
  Widget build(BuildContext context) => const Card(
        color: Colors.white,
        elevation: 0,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Before starting:\n'
            '• Turn on Location (GPS) and allow precise location.\n'
            '• Mount the phone with a clear view of the sky.\n'
            '• Keep the phone charging during the trip.\n'
            '• Fake-GPS / mock location apps are blocked.',
            style: TextStyle(height: 1.6),
          ),
        ),
      );
}
