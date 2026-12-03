import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tracking/geo_utils.dart';
import '../../data/upm_routes.dart';
import '../../data/upm_schedule.dart';
import '../../models/bus.dart';
import '../../models/bus_route.dart';
import '../../services/eta_service.dart';
import '../../services/journey_planner.dart';
import '../../services/live_bus_repository.dart';
import '../../services/location_service.dart';
import '../../services/occupancy_service.dart';
import '../../widgets/bus_details_sheet.dart';
import '../../widgets/live_bus_map.dart';
import 'live_map_screen.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.onRoutesRequested,
    required this.onRouteMapRequested,
  });

  final VoidCallback onRoutesRequested;
  final void Function(String routeId) onRouteMapRequested;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  StreamSubscription<List<Bus>>? _busSub;
  List<Bus> _buses = const [];
  bool _busesLoaded = false;

  LatLng? _user;
  bool _locating = false;
  LocationAccess? _access;

  BusStop? _destination;

  @override
  void initState() {
    super.initState();
    _busSub = LiveBusRepository.instance.watch().listen((list) {
      if (mounted) {
        setState(() {
          _buses = list;
          _busesLoaded = true;
        });
      }
    }, onError: (_) {
      if (mounted) setState(() => _busesLoaded = true);
    });
    _loadLocationIfAllowed();
  }

  @override
  void dispose() {
    _busSub?.cancel();
    super.dispose();
  }

  /// Uses location silently only if the user already granted it.
  Future<void> _loadLocationIfAllowed() async {
    if (await LocationService.instance.hasPermission()) {
      await _locate(prompt: false);
    }
  }

  Future<void> _locate({bool prompt = true}) async {
    setState(() => _locating = true);
    final access = prompt
        ? await LocationService.instance.ensurePermission()
        : LocationAccess.granted;
    LatLng? loc;
    if (access == LocationAccess.granted) {
      loc = await LocationService.instance.currentLocation(forceRefresh: prompt);
    }
    if (!mounted) return;
    setState(() {
      _access = access;
      _user = loc ?? _user;
      _locating = false;
    });
  }

  List<Bus> get _liveBuses =>
      [for (final b in _buses) if (b.freshness() == BusFreshness.live) b];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settingsController,
      builder: (context, _) => RefreshIndicator(
        color: AppColors.brand,
        onRefresh: () => _locate(prompt: false),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            _sectionTitle(settingsController.tr('home_destination_prompt')),
            const SizedBox(height: 9),
            _buildSearch(),
            if (_destination != null) ...[
              const SizedBox(height: 12),
              _buildJourney(_destination!),
            ],
            const SizedBox(height: 20),
            _sectionTitle(settingsController.tr('home_nearest_bus')),
            const SizedBox(height: 10),
            _buildNearestBusCard(),
            const SizedBox(height: 20),
            _sectionTitle(settingsController.tr('home_live_bus_location')),
            const SizedBox(height: 10),
            _buildMapPreview(),
            const SizedBox(height: 20),
            _sectionTitle(settingsController.tr('home_quick_access')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: _quickAction(
                  icon: Icons.alt_route_rounded,
                  title: settingsController.tr('home_all_routes'),
                  onTap: widget.onRoutesRequested,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _quickAction(
                  icon: Icons.location_on_outlined,
                  title: settingsController.tr('home_nearby_stops'),
                  onTap: _showNearbyStops,
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Text(text,
      style: const TextStyle(
          fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.darkText));

  Widget _card({required Widget child, Color? border}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: border == null ? null : Border.all(color: border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: child,
      );

  // ---------------------------------------------------------------- search

  Widget _buildSearch() {
    final c = settingsController;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE2E2E2)),
      ),
      child: Autocomplete<BusStop>(
        displayStringForOption: (s) => s.name,
        optionsBuilder: (value) {
          final q = value.text.trim().toLowerCase();
          if (q.isEmpty) return UpmRoutes.allStops;
          return UpmRoutes.allStops.where((s) =>
              s.name.toLowerCase().contains(q) ||
              s.name.toLowerCase().replaceAll('hentian ', '').startsWith(q));
        },
        onSelected: (stop) {
          FocusScope.of(context).unfocus();
          setState(() => _destination = stop);
        },
        fieldViewBuilder: (context, controller, focusNode, onSubmit) {
          return TextField(
            controller: controller,
            focusNode: focusNode,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => onSubmit(),
            decoration: InputDecoration(
              hintText: c.tr('home_search_destination'),
              hintStyle: const TextStyle(color: Color(0xFF999999), fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded,
                  color: AppColors.brand, size: 23),
              suffixIcon: _destination == null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, color: AppColors.greyText),
                      onPressed: () {
                        controller.clear();
                        setState(() => _destination = null);
                      },
                    ),
              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
          );
        },
      ),
    );
  }

  Widget _buildJourney(BusStop destination) {
    final c = settingsController;
    final options = JourneyPlanner.plan(
        destination: destination, user: _user, buses: _buses);

    return _card(
      border: const Color(0xFFFFD9DE),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.route_rounded, color: AppColors.brand, size: 21),
            const SizedBox(width: 8),
            Expanded(
              child: Text(c.tr('home_suggested_journey'),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold)),
            ),
          ]),
          const SizedBox(height: 12),
          if (options.isEmpty)
            Text(c.tr('home_no_route_for_stop'))
          else if (_user == null) ...[
            Text(c.trf('home_routes_serving', {'stop': destination.name}),
                style: const TextStyle(color: AppColors.greyText, fontSize: 12)),
            const SizedBox(height: 8),
            for (final o in options)
              _suggestionRow(Icons.directions_bus_outlined, o.route.shortName,
                  o.route.title,
                  onTap: () => widget.onRouteMapRequested(o.route.id)),
            const SizedBox(height: 8),
            _locationPrompt(),
          ] else
            ..._journeyDetails(options.first, options.skip(1).toList()),
        ],
      ),
    );
  }

  List<Widget> _journeyDetails(JourneyOption o, List<JourneyOption> others) {
    final c = settingsController;
    if (o.alreadyThere) {
      return [
        _suggestionRow(Icons.check_circle_outline, c.tr('home_already_there'),
            c.trf('home_walk_min', {'n': o.walkMinutes ?? 1})),
      ];
    }
    final ride = o.ride;
    return [
      _suggestionRow(Icons.directions_walk, c.tr('home_board_at'),
          '${o.boardStop!.name} · ${c.trf('home_walk_min', {'n': o.walkMinutes!})}'),
      const SizedBox(height: 10),
      _suggestionRow(
        Icons.directions_bus_outlined,
        c.tr('home_recommended_bus'),
        o.nextBusId == null
            ? '${o.route.shortName} · ${c.tr('home_no_live_bus')}'
            : '${o.route.shortName} · ${o.nextBusId} · '
                '${c.trf('eta_min', {'n': o.nextBusMinutes!})}',
        onTap: () => widget.onRouteMapRequested(o.route.id),
      ),
      if (ride != null) ...[
        const SizedBox(height: 10),
        _suggestionRow(
          Icons.alt_route_rounded,
          c.trf('home_ride', {'n': ride.stopCount, 'm': ride.minutes}),
          ride.path.map((s) => s.name.replaceFirst('Hentian ', '')).join(' → '),
        ),
      ],
      const SizedBox(height: 10),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '${c.trf('home_total_time', {'n': o.totalMinutes})}'
          '${others.isEmpty ? '' : '\n${c.tr('home_alternative')}: ${others.map((e) => '${e.route.shortName} (~${e.totalMinutes} min)').join(', ')}'}'
          '\n${c.tr('eta_disclaimer')}',
          style: const TextStyle(fontSize: 11, color: AppColors.greyText, height: 1.4),
        ),
      ),
    ];
  }

  Widget _suggestionRow(IconData icon, String title, String value,
      {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppColors.brand, size: 20),
        const SizedBox(width: 9),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(fontSize: 11, color: AppColors.greyText)),
            const SizedBox(height: 2),
            Text(value,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkText)),
          ]),
        ),
        if (onTap != null)
          const Icon(Icons.chevron_right, color: AppColors.greyText, size: 18),
      ]),
    );
  }

  Widget _locationPrompt() {
    final c = settingsController;
    final blocked = _access == LocationAccess.deniedForever ||
        _access == LocationAccess.serviceDisabled;
    return Row(children: [
      const Icon(Icons.my_location, size: 18, color: AppColors.greyText),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          blocked ? c.tr('home_location_denied') : c.tr('home_location_needed'),
          style: const TextStyle(fontSize: 12, color: AppColors.greyText),
        ),
      ),
      TextButton(
        onPressed: _locating
            ? null
            : blocked
                ? () => LocationService.instance.openSettings(_access!)
                : () => _locate(),
        child: _locating
            ? const SizedBox(
                width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(blocked ? c.tr('open_settings') : c.tr('home_enable_location')),
      ),
    ]);
  }

  // ----------------------------------------------------------- nearest bus

  Widget _buildNearestBusCard() {
    final c = settingsController;
    final live = _liveBuses;

    if (!_busesLoaded) {
      return _card(
        child: const SizedBox(
            height: 60,
            child: Center(
                child: CircularProgressIndicator(color: AppColors.brand))),
      );
    }

    if (live.isEmpty) {
      return _card(
        child: Row(children: [
          _busIcon(),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              UpmSchedule.isServiceRunning()
                  ? c.tr('map_no_buses')
                  : c.tr('map_service_ended'),
              style: const TextStyle(color: AppColors.greyText),
            ),
          ),
        ]),
      );
    }

    if (_user == null) {
      return _card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _busIcon(),
            const SizedBox(width: 12),
            Expanded(
              child: Text(c.trf('home_buses_running', {'n': live.length}),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ]),
          const SizedBox(height: 10),
          _locationPrompt(),
        ]),
      );
    }

    // Soonest live bus to the student's nearest stop; fallback: closest bus.
    final user = _user!;
    final nearby = JourneyPlanner.nearbyStops(user, limit: 1).first;
    Bus? bestBus;
    StopEta? bestEta;
    for (final b in live) {
      final r = UpmRoutes.byId(b.routeId);
      if (r == null || !r.servesStop(nearby.stop.id)) continue;
      final eta = EtaService.etaToStop(b, r, nearby.stop.id);
      if (eta != null && (bestEta == null || eta.minutes < bestEta.minutes)) {
        bestBus = b;
        bestEta = eta;
      }
    }
    final Bus bus = bestBus ??
        (live.toList()
              ..sort((a, b) => GeoUtils.distanceM(user, a.position)
                  .compareTo(GeoUtils.distanceM(user, b.position))))
            .first;
    final route = UpmRoutes.byId(bus.routeId);
    final occ = OccupancyService.estimate(bus);
    final moving = bus.speedKmh > 3;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => BusDetailsSheet.show(context, bus,
          onFollow: () => _openFullMap(followBusId: bus.id)),
      child: _card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _busIcon(color: route?.color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(bus.id,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 3),
                Text(route?.title ?? c.tr('bus_route_unassigned'),
                    style:
                        const TextStyle(fontSize: 13, color: AppColors.greyText)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: moving ? AppColors.greenSurface : const Color(0xFFF2F2F2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(children: [
                Icon(Icons.circle,
                    color: moving ? AppColors.green : AppColors.stale, size: 8),
                const SizedBox(width: 5),
                Text(moving ? c.tr('home_moving') : c.tr('home_stopped'),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: moving ? AppColors.green : AppColors.greyText)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lightRed,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              const Icon(Icons.access_time_rounded,
                  color: AppColors.brand, size: 23),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    c.trf('home_arrives_at',
                        {'stop': nearby.stop.name, 'n': nearby.walkMinutes}),
                    style:
                        const TextStyle(fontSize: 11, color: AppColors.greyText),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bestEta == null
                        ? c.trf('home_bus_distance', {
                            'd': EtaService.formatDistance(
                                GeoUtils.distanceM(user, bus.position))
                          })
                        : c.trf('eta_min_long', {'n': bestEta.minutes}),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ]),
              ),
              if (bestEta != null)
                Text(c.trf('eta_min', {'n': bestEta.minutes}),
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.brand)),
            ]),
          ),
          const SizedBox(height: 14),
          Row(children: [
            const Icon(Icons.people_outline_rounded,
                color: AppColors.greyText, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                occ.isDemo
                    ? '${c.tr('home_passenger_occupancy')} (${c.tr('bus_demo')})'
                    : c.tr('home_passenger_occupancy'),
                style: const TextStyle(fontSize: 13, color: AppColors.greyText),
              ),
            ),
            Text('${occ.passengers}/${occ.capacity}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: occ.ratio,
              minHeight: 6,
              backgroundColor: const Color(0xFFF0F0F0),
              color: occ.level == CrowdLevel.full
                  ? AppColors.brand
                  : occ.level == CrowdLevel.moderate
                      ? const Color(0xFFF2A007)
                      : AppColors.green,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _busIcon({Color? color}) => Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.lightRed,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(Icons.directions_bus_rounded,
            color: color ?? AppColors.brand, size: 27),
      );

  // ------------------------------------------------------------------- map

  Widget _buildMapPreview() {
    return Container(
      width: double.infinity,
      height: 200,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Stack(children: [
        Positioned.fill(
          child: LiveBusMap(
            interactive: false,
            showControls: false,
            userLocation: _user,
            onOpenFullScreen: (busId) => _openFullMap(followBusId: busId),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 12,
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            elevation: 2,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openFullMap(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(settingsController.tr('home_view_map'),
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.brand)),
                  const SizedBox(width: 5),
                  const Icon(Icons.arrow_forward_rounded,
                      color: AppColors.brand, size: 17),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  void _openFullMap({String? followBusId, LatLng? focus}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => LiveMapScreen(
        followBusId: followBusId,
        focusPoint: focus,
        userLocation: _user,
      ),
    ));
  }

  // ------------------------------------------------------------ nearby stops

  Future<void> _showNearbyStops() async {
    if (_user == null) await _locate();
    if (!mounted) return;
    final c = settingsController;
    final user = _user;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        if (user == null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: _locationPrompt(),
          );
        }
        final stops = JourneyPlanner.nearbyStops(user);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Text(c.tr('home_nearby_title'),
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold)),
              ),
              for (final s in stops)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.lightRed,
                    child: Icon(Icons.location_on_outlined, color: AppColors.brand),
                  ),
                  title: Text(s.stop.name),
                  subtitle: Text(
                    '${EtaService.formatDistance(s.distanceM)} · '
                    '${c.trf('home_walk_min', {'n': s.walkMinutes})} · '
                    '${UpmRoutes.routesServing(s.stop.id).map((r) => r.shortName).join(', ')}',
                  ),
                  trailing: const Icon(Icons.map_outlined),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openFullMap(focus: s.stop.point);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _quickAction({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.lightRed,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.brand, size: 21),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkText)),
            ),
          ]),
        ),
      ),
    );
  }
}
