import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../data/upm_routes.dart';
import '../../models/app_user.dart';
import '../../models/bus.dart';
import '../../services/auth_service.dart';
import '../../services/live_bus_repository.dart';
import '../student/live_map_screen.dart';
import 'staff_accounts_page.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.initialProfile});

  final AppUser initialProfile;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _db = FirebaseFirestore.instance;
  int _index = 0;
  late AppUser _me = widget.initialProfile;
  StreamSubscription<AppUser?>? _profileSub;

  // Streams are created ONCE so switching tabs never re-subscribes.
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _busesStream =
      _db.collection('buses').snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _driversStream =
      _db.collection('users').where('role', isEqualTo: 'driver').snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _adminsStream =
      _db.collection('users').where('role', isEqualTo: 'admin').snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _announcementsStream =
      _db
          .collection('announcements')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots();
  late final Stream<List<Bus>> _liveStream = LiveBusRepository.instance.watch();

  bool get _isSuper => _me.isSuperAdmin;

  @override
  void initState() {
    super.initState();
    // If the role is revoked or the account deactivated, kick out immediately.
    _profileSub = AuthService.instance.watchProfile(_me.uid).listen((p) {
      if (!mounted) return;
      if (p == null || !p.isStaffAdmin) {
        _logout(message: 'Your administrator access was removed.');
      } else {
        setState(() => _me = p);
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    super.dispose();
  }

  Future<void> _logout({String? message}) async {
    _profileSub?.cancel();
    await AuthService.instance.signOutStaff();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _overview(),
      const StaffAccountsPage(role: UserRole.driver),
      _announcementsPage(),
      _busesPage(),
      if (_isSuper) const StaffAccountsPage(role: UserRole.admin),
    ];
    final destinations = <NavigationDestination>[
      const NavigationDestination(
          icon: Icon(Icons.dashboard_outlined), label: 'Overview'),
      const NavigationDestination(
          icon: Icon(Icons.badge_outlined), label: 'Drivers'),
      const NavigationDestination(
          icon: Icon(Icons.campaign_outlined), label: 'News'),
      const NavigationDestination(
          icon: Icon(Icons.location_on_outlined), label: 'Buses'),
      if (_isSuper)
        const NavigationDestination(
            icon: Icon(Icons.manage_accounts_outlined), label: 'Admins'),
    ];
    if (_index >= pages.length) _index = 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).popUntil((r) => r.isFirst);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          automaticallyImplyLeading: false,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_isSuper ? 'Super Admin' : 'Admin',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(_me.displayName,
                style: const TextStyle(fontSize: 11, color: Colors.black54)),
          ]),
          actions: [
            IconButton(
              tooltip: 'Back to start (stay signed in)',
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              icon: const Icon(Icons.home_outlined),
            ),
            IconButton(
                onPressed: _logout,
                tooltip: 'Sign out',
                icon: const Icon(Icons.logout)),
          ],
        ),
        body: IndexedStack(index: _index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (v) => setState(() => _index = v),
          destinations: destinations,
          indicatorColor: AppColors.softRed,
        ),
      ),
    );
  }

  // --------------------------------------------------------------- overview

  Widget _overview() {
    return ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Operations overview',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
      const SizedBox(height: 5),
      const Text('Live information from Firebase.',
          style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 18),
      StreamBuilder<List<Bus>>(
        stream: _liveStream,
        initialData: LiveBusRepository.instance.latest,
        builder: (_, snap) => _statCard(
          'Buses live now',
          snap.data
                  ?.where((b) => b.freshness() == BusFreshness.live)
                  .length ??
              0,
          Icons.directions_bus_outlined,
          'Broadcasting in the last 90 seconds',
        ),
      ),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _driversStream,
        builder: (_, snap) => _statCard(
          'Drivers',
          snap.data?.docs.length ?? 0,
          Icons.badge_outlined,
          '${snap.data?.docs.where((d) => d.data()['active'] == true).length ?? 0} active accounts',
        ),
      ),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _announcementsStream,
        builder: (_, snap) => _statCard(
          'Published announcements',
          snap.data?.docs
                  .where((d) => d.data()['status'] == 'published')
                  .length ??
              0,
          Icons.campaign_outlined,
          'Visible to students',
        ),
      ),
      if (_isSuper)
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _adminsStream,
          builder: (_, snap) => _statCard('Administrators',
              snap.data?.docs.length ?? 0, Icons.manage_accounts_outlined,
              'Admin role accounts'),
        ),
      const SizedBox(height: 8),
      Card(
        color: Colors.white,
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Your permissions',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            Text(_isSuper
                ? 'You can manage drivers, administrators, announcements and live buses.'
                : 'You can manage drivers, announcements and live buses. Administrator accounts are managed by the Super Admin.'),
          ]),
        ),
      ),
    ]);
  }

  Widget _statCard(String title, int count, IconData icon, String subtitle) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border)),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
              color: AppColors.lightRed, borderRadius: BorderRadius.circular(13)),
          child: Icon(icon, color: AppColors.brand),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle),
        trailing: Text('$count',
            style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: AppColors.brand)),
      ),
    );
  }

  // ---------------------------------------------------------- announcements

  Widget _announcementsPage() {
    final ref = _db.collection('announcements');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _announcementsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
              child: Text('Could not load announcements. Check permissions.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs;
        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Announcements',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          const Text('Publish updates that appear in the student app.',
              style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _editAnnouncement(),
            icon: const Icon(Icons.add),
            label: const Text('Create announcement'),
          ),
          const SizedBox(height: 10),
          if (docs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: Text('No announcements yet.')),
            ),
          for (final doc in docs) _announcementCard(ref, doc),
        ]);
      },
    );
  }

  Widget _announcementCard(CollectionReference<Map<String, dynamic>> ref,
      QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final a = doc.data();
    final published = a['status'] == 'published';
    final important = a['isImportant'] == true;
    return Card(
      color: Colors.white,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (important)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Icon(Icons.warning_amber_rounded,
                    color: AppColors.brand, size: 18),
              ),
            Expanded(
              child: Text((a['title'] ?? 'Untitled').toString(),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            Text(published ? 'PUBLISHED' : 'DRAFT',
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: published ? Colors.green.shade700 : Colors.black54)),
            PopupMenuButton<String>(
              onSelected: (v) async {
                try {
                  if (v == 'edit') await _editAnnouncement(doc: doc);
                  if (v == 'toggle') {
                    await ref.doc(doc.id).update({
                      'status': published ? 'draft' : 'published',
                      'updatedAt': FieldValue.serverTimestamp(),
                    });
                  }
                  if (v == 'delete' &&
                      await _confirm('Delete announcement?',
                          'It will be removed from the student app.')) {
                    await ref.doc(doc.id).delete();
                  }
                } on FirebaseException catch (e) {
                  _toast('Failed: ${e.code}');
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(
                    value: 'toggle',
                    child: Text(published ? 'Unpublish' : 'Publish')),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ]),
          const SizedBox(height: 6),
          Text((a['message'] ?? '').toString(),
              style: const TextStyle(color: Colors.black54, height: 1.4)),
        ]),
      ),
    );
  }

  Future<bool> _confirm(String title, String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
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

  Future<void> _editAnnouncement(
      {QueryDocumentSnapshot<Map<String, dynamic>>? doc}) async {
    final data = doc?.data() ?? <String, dynamic>{};
    final title = TextEditingController(text: (data['title'] ?? '').toString());
    final message =
        TextEditingController(text: (data['message'] ?? '').toString());
    var status = (data['status'] ?? 'published').toString();
    var important = data['isImportant'] == true;
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text(doc == null ? 'New announcement' : 'Edit announcement'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: title,
                  maxLength: 120,
                  decoration: const InputDecoration(
                      labelText: 'Title', border: OutlineInputBorder()),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Enter a title' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: message,
                  minLines: 3,
                  maxLines: 8,
                  maxLength: 2000,
                  decoration: const InputDecoration(
                      labelText: 'Message',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Enter a message' : null,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mark as important'),
                  value: important,
                  onChanged: (v) => setDialog(() => important = v),
                ),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(
                      labelText: 'Publication status',
                      border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'published', child: Text('Publish now')),
                    DropdownMenuItem(value: 'draft', child: Text('Save as draft')),
                  ],
                  onChanged: (v) => setDialog(() => status = v ?? 'published'),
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
      ),
    );

    if (ok == true) {
      final user = FirebaseAuth.instance.currentUser;
      final payload = <String, dynamic>{
        'title': title.text.trim(),
        'message': message.text.trim(),
        'status': status,
        'isImportant': important,
        'authorUid': user?.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      try {
        if (doc == null) {
          payload['createdAt'] = FieldValue.serverTimestamp();
          await _db.collection('announcements').add(payload);
        } else {
          await _db.collection('announcements').doc(doc.id).update(payload);
        }
        _toast(status == 'published' ? 'Announcement published.' : 'Draft saved.');
      } on FirebaseException catch (e) {
        _toast(e.code == 'permission-denied'
            ? 'You do not have permission to publish.'
            : 'Failed: ${e.code}');
      }
    }
    title.dispose();
    message.dispose();
  }

  // ------------------------------------------------------------------ buses

  Widget _busesPage() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _busesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
              child: Text('Could not load bus data. Check permissions.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final buses = [
          for (final d in snapshot.data!.docs) Bus.fromFirestore(d.id, d.data())
        ]..sort((a, b) => a.id.compareTo(b.id));
        final iot = (LiveBusRepository.instance.latest ?? const <Bus>[])
            .where((b) => b.source == BusSource.iotTracker)
            .toList();

        return ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            const Expanded(
              child: Text('Live bus monitoring',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            ),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const LiveMapScreen())),
              icon: const Icon(Icons.map_outlined),
              label: const Text('Map'),
            ),
          ]),
          const SizedBox(height: 5),
          const Text(
              'Driver-app buses (Firestore). Buses silent for more than 90 s are marked stale; use "Force end trip" for stuck buses.',
              style: TextStyle(color: Colors.black54, height: 1.4)),
          const SizedBox(height: 8),
          if (buses.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                  child: Text('Buses appear here when a driver starts a trip.')),
            ),
          for (final b in buses) _busTile(b),
          if (iot.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('IoT trackers (Realtime Database)',
                style: TextStyle(fontWeight: FontWeight.bold)),
            for (final b in iot) _busTile(b, canForceEnd: false),
          ],
        ]);
      },
    );
  }

  Widget _busTile(Bus b, {bool canForceEnd = true}) {
    final f = b.freshness();
    final color = switch (f) {
      BusFreshness.live => AppColors.green,
      BusFreshness.stale => const Color(0xFFF2A007),
      BusFreshness.offline => Colors.grey,
    };
    final label = switch (f) {
      BusFreshness.live => 'LIVE',
      BusFreshness.stale => 'STALE',
      BusFreshness.offline => b.isActive ? 'NO SIGNAL' : 'OFF DUTY',
    };
    final route = UpmRoutes.byId(b.routeId)?.shortName ?? 'Not assigned';
    return Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(Icons.directions_bus, color: color),
        ),
        title: Row(children: [
          Expanded(
              child: Text(b.id,
                  style: const TextStyle(fontWeight: FontWeight.bold))),
          Text(label,
              style: TextStyle(
                  fontSize: 10, fontWeight: FontWeight.bold, color: color)),
        ]),
        subtitle: Text(
          '${b.driverName.isEmpty ? 'No driver' : b.driverName} · $route\n'
          '${b.lat.toStringAsFixed(5)}, ${b.lng.toStringAsFixed(5)} · '
          '${b.speedKmh.toStringAsFixed(0)} km/h · '
          'updated ${settingsController.timeAgo(b.lastUpdated)}',
        ),
        isThreeLine: true,
        trailing: canForceEnd && b.isActive
            ? IconButton(
                tooltip: 'Force end trip',
                icon: const Icon(Icons.power_settings_new),
                onPressed: () async {
                  if (!await _confirm('Force end trip for ${b.id}?',
                      'The bus will disappear from the student map until the driver starts a new trip.')) {
                    return;
                  }
                  try {
                    await _db.collection('buses').doc(b.id).update({
                      'isActive': false,
                      'lastUpdated': FieldValue.serverTimestamp(),
                    });
                  } on FirebaseException catch (e) {
                    _toast('Failed: ${e.code}');
                  }
                },
              )
            : null,
      ),
    );
  }
}
