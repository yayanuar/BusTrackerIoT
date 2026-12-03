import 'dart:async';

import 'package:flutter/material.dart';

import '../core/settings/settings_controller.dart';
import '../core/theme/app_theme.dart';
import '../data/upm_routes.dart';
import '../models/bus.dart';
import '../services/eta_service.dart';
import '../services/live_bus_repository.dart';
import '../services/occupancy_service.dart';

/// Bottom sheet with live details of one bus. Updates in real time.
class BusDetailsSheet extends StatefulWidget {
  const BusDetailsSheet({super.key, required this.initial, this.onFollow});

  final Bus initial;
  final VoidCallback? onFollow;

  static Future<void> show(BuildContext context, Bus bus,
      {VoidCallback? onFollow}) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => BusDetailsSheet(initial: bus, onFollow: onFollow),
    );
  }

  @override
  State<BusDetailsSheet> createState() => _BusDetailsSheetState();
}

class _BusDetailsSheetState extends State<BusDetailsSheet> {
  late Bus _bus = widget.initial;
  StreamSubscription<List<Bus>>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = LiveBusRepository.instance.watch().listen((list) {
      for (final b in list) {
        if (b.id == _bus.id) {
          if (mounted) setState(() => _bus = b);
          return;
        }
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  String _crowdLabel(CrowdLevel l) => switch (l) {
        CrowdLevel.low => settingsController.tr('bus_crowd_low'),
        CrowdLevel.moderate => settingsController.tr('bus_crowd_moderate'),
        CrowdLevel.full => settingsController.tr('bus_crowd_full'),
      };

  @override
  Widget build(BuildContext context) {
    final c = settingsController;
    final route = UpmRoutes.byId(_bus.routeId);
    final freshness = _bus.freshness();
    final live = freshness == BusFreshness.live;
    final occ = OccupancyService.estimate(_bus);
    final upcoming =
        route == null ? const <StopEta>[] : EtaService.upcomingStops(_bus, route);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: (route?.color ?? AppColors.brand)
                    .withValues(alpha: live ? 1 : 0.35),
                child: const Icon(Icons.directions_bus_rounded,
                    color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_bus.id,
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.bold)),
                    Text(route?.title ?? c.tr('bus_route_unassigned'),
                        style: const TextStyle(color: AppColors.greyText)),
                  ],
                ),
              ),
              _StatusChip(
                live: live,
                label: live
                    ? c.tr('bus_live')
                    : '${c.tr('bus_last_seen')} ${c.timeAgo(_bus.lastUpdated)}',
              ),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              _Stat(
                  icon: Icons.speed,
                  label: c.tr('bus_speed'),
                  value: '${_bus.speedKmh.toStringAsFixed(0)} km/h'),
              _Stat(
                  icon: Icons.groups_outlined,
                  label: occ.isDemo
                      ? '${c.tr('bus_crowd')} (${c.tr('bus_demo')})'
                      : c.tr('bus_crowd'),
                  value: _crowdLabel(occ.level)),
              _Stat(
                  icon: Icons.update,
                  label: c.tr('bus_updated'),
                  value: c.timeAgo(_bus.lastUpdated)),
            ]),
            const Divider(height: 28),
            Text(c.tr('bus_upcoming_stops'),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (route == null)
              Text(c.tr('bus_route_unassigned'),
                  style: const TextStyle(color: AppColors.greyText))
            else if (upcoming.isEmpty)
              Text(c.tr('bus_off_route'),
                  style: const TextStyle(color: AppColors.greyText))
            else
              for (final e in upcoming)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    Icon(Icons.radio_button_checked,
                        size: 14, color: route.color),
                    const SizedBox(width: 10),
                    Expanded(child: Text(e.stop.name)),
                    Text(
                      '${c.trf('eta_min', {'n': e.minutes})} · '
                      '${EtaService.formatDistance(e.distanceM)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ]),
                ),
            const SizedBox(height: 6),
            Text(c.tr('eta_disclaimer'),
                style: const TextStyle(fontSize: 11, color: AppColors.greyText)),
            if (widget.onFollow != null) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onFollow!();
                  },
                  icon: const Icon(Icons.my_location),
                  label: Text(c.tr('bus_follow')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.live, required this.label});
  final bool live;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: live ? AppColors.greenSurface : const Color(0xFFF0F0F0),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle,
              size: 8, color: live ? AppColors.green : AppColors.stale),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: live ? AppColors.green : AppColors.greyText)),
        ]),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Icon(icon, color: AppColors.brand, size: 20),
          const SizedBox(height: 4),
          Text(value,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppColors.greyText)),
        ]),
      );
}
