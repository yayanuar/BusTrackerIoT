import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../services/announcement_repository.dart';
import 'announcements_tab.dart';
import 'home_tab.dart';
import 'routes_tab.dart';
import 'settings_tab.dart';

/// Student shell: Home / Routes / Announcements / Settings.
class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  static const int _announcementsIndex = 2;

  int _selectedIndex = 0;
  final GlobalKey<RoutesTabState> _routesKey = GlobalKey<RoutesTabState>();
  StreamSubscription<List<Announcement>>? _annSub;
  List<Announcement> _announcements = const [];
  int? _newestAlertedMs;

  @override
  void initState() {
    super.initState();
    _annSub = AnnouncementRepository.instance
        .watch()
        .listen(_onAnnouncements, onError: (_) {});
  }

  @override
  void dispose() {
    _annSub?.cancel();
    super.dispose();
  }

  int get _unread {
    final seen = settingsController.lastSeenAnnouncementMs;
    return _announcements.where((a) => a.createdAtMs > seen).length;
  }

  void _onAnnouncements(List<Announcement> list) {
    if (!mounted) return;
    final firstLoad = _newestAlertedMs == null;
    setState(() => _announcements = list);
    final newest = list.isEmpty ? 0 : list.first.createdAtMs;
    if (firstLoad) {
      _newestAlertedMs = newest;
      return;
    }
    // A new announcement arrived while the app is open.
    if (newest > (_newestAlertedMs ?? 0)) {
      _newestAlertedMs = newest;
      if (_selectedIndex == _announcementsIndex) {
        settingsController.markAnnouncementsSeen(newest);
      } else if (settingsController.announcementAlerts) {
        final a = list.first;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${a.isImportant ? '⚠ ' : ''}${a.title}'),
          action: SnackBarAction(
            label: settingsController.tr('view'),
            onPressed: () => _onNavigationTap(_announcementsIndex),
          ),
        ));
      }
    }
  }

  void _onNavigationTap(int index) {
    setState(() => _selectedIndex = index);
    if (index == _announcementsIndex && _announcements.isNotEmpty) {
      settingsController.markAnnouncementsSeen(_announcements.first.createdAtMs);
    }
  }

  /// Called from Home quick actions.
  void _openRoutes({int view = 0, String? routeId}) {
    setState(() => _selectedIndex = 1);
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => _routesKey.currentState?.show(view: view, routeId: routeId));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settingsController,
      builder: (context, _) {
        final c = settingsController;
        final unread = _unread;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: Colors.white,
            toolbarHeight: 76,
            automaticallyImplyLeading: false,
            titleSpacing: 16,
            title: Row(children: [
              Image.asset(
                'assets/images/upm_logo.png',
                height: 42,
                width: 42,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(Icons.school_outlined,
                    color: AppColors.brand, size: 30),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.tr('app_title'),
                        style: const TextStyle(
                            color: AppColors.darkText,
                            fontSize: 15,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 3),
                    Text(c.tr('app_subtitle'),
                        style: const TextStyle(
                            color: AppColors.greyText, fontSize: 10)),
                  ],
                ),
              ),
            ]),
            actions: [
              IconButton(
                tooltip: c.tr('back_to_start'),
                icon: const Icon(Icons.logout_rounded, color: AppColors.darkText),
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: 5),
            ],
          ),
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              HomeTab(
                onRoutesRequested: () => _openRoutes(),
                onRouteMapRequested: (id) => _openRoutes(view: 2, routeId: id),
              ),
              RoutesTab(key: _routesKey),
              const AnnouncementsTab(),
              const SettingsTab(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onNavigationTap,
            backgroundColor: Colors.white,
            elevation: 8,
            indicatorColor: AppColors.lightRed,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home, color: AppColors.brand),
                label: c.tr('nav_home'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.alt_route_outlined),
                selectedIcon: const Icon(Icons.alt_route, color: AppColors.brand),
                label: c.tr('nav_routes'),
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(Icons.campaign_outlined),
                ),
                selectedIcon:
                    const Icon(Icons.campaign_rounded, color: AppColors.brand),
                label: c.tr('nav_announcements'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.settings_outlined),
                selectedIcon: const Icon(Icons.settings, color: AppColors.brand),
                label: c.tr('nav_settings'),
              ),
            ],
          ),
        );
      },
    );
  }
}
