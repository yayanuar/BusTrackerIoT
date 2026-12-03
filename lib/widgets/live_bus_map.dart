import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_env.dart';
import '../core/settings/settings_controller.dart';
import '../core/theme/app_theme.dart';
import '../core/tracking/bus_motion_controller.dart';
import '../core/tracking/geo_utils.dart';
import '../data/upm_routes.dart';
import '../data/upm_schedule.dart';
import '../models/bus.dart';
import '../models/bus_route.dart';
import '../services/eta_service.dart';
import '../services/live_bus_repository.dart';
import 'bus_details_sheet.dart';

/// OpenStreetMap with live, smoothly animated buses.
///
/// * [route] null -> all routes + all buses; otherwise only that route.
/// * [interactive] false -> static preview (taps call [onOpenFullScreen]).
/// * Tap a bus -> details sheet -> "Follow this bus" keeps the camera locked
///   on it until the user drags the map.
class LiveBusMap extends StatefulWidget {
  const LiveBusMap({
    super.key,
    this.route,
    this.interactive = true,
    this.showControls = true,
    this.initialFollowBusId,
    this.focusPoint,
    this.userLocation,
    this.onOpenFullScreen,
  });

  final BusRoute? route;
  final bool interactive;
  final bool showControls;
  final String? initialFollowBusId;
  final LatLng? focusPoint;
  final LatLng? userLocation;
  final void Function(String? busId)? onOpenFullScreen;

  @override
  State<LiveBusMap> createState() => _LiveBusMapState();
}

class _LiveBusMapState extends State<LiveBusMap> with TickerProviderStateMixin {
  final MapController _map = MapController();
  late final BusMotionController _motion = BusMotionController(this);
  StreamSubscription<List<Bus>>? _sub;

  List<Bus> _all = const [];
  bool _loading = true;
  Object? _error;
  bool _mapReady = false;

  String? _followId;
  BusStop? _selectedStop;
  AnimationController? _camAnim;

  @override
  void initState() {
    super.initState();
    _followId = widget.initialFollowBusId;
    _motion.addListener(_onMotionFrame);
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    final cached = LiveBusRepository.instance.latest;
    if (cached != null) _apply(cached, notify: false);
    _sub = LiveBusRepository.instance.watch().listen(
      (list) => _apply(list),
      onError: (Object e) {
        if (mounted) setState(() => _error = e);
      },
    );
  }

  void _apply(List<Bus> list, {bool notify = true}) {
    _all = list;
    _loading = false;
    _error = null;
    _motion.update(_visible(list));
    if (notify && mounted) setState(() {});
  }

  List<Bus> _visible(List<Bus> list) {
    final r = widget.route;
    if (r == null) return list;
    // Buses without a routeId (e.g. unassigned IoT trackers) are shown on
    // every route so they are never hidden from students.
    return [for (final b in list) if (b.routeId == r.id || b.routeId.isEmpty) b];
  }

  @override
  void didUpdateWidget(covariant LiveBusMap old) {
    super.didUpdateWidget(old);
    if (old.route?.id != widget.route?.id) {
      _followId = null;
      _selectedStop = null;
      _motion.update(_visible(_all));
      _fitAll();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _camAnim?.dispose();
    _motion.removeListener(_onMotionFrame);
    _motion.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- camera

  bool get _cameraAnimating => _camAnim?.isAnimating ?? false;

  void _onMotionFrame() {
    final id = _followId;
    if (id == null || !_mapReady || _cameraAnimating) return;
    final b = _motion.byId(id);
    if (b == null) {
      // Bus went offline (or is not in the first data batch).
      if (!_loading) setState(() => _followId = null);
      return;
    }
    _map.move(b.position, _map.camera.zoom);
  }

  void _animateTo(LatLng dest, double zoom) {
    if (!_mapReady) return;
    _camAnim?.dispose();
    final start = _map.camera.center;
    final z0 = _map.camera.zoom;
    final controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 650));
    final curve =
        CurvedAnimation(parent: controller, curve: Curves.easeInOutCubic);
    controller.addListener(() {
      final follow = _followId == null ? null : _motion.byId(_followId!);
      final target = follow?.position ?? dest;
      _map.move(GeoUtils.lerp(start, target, curve.value),
          z0 + (zoom - z0) * curve.value);
    });
    _camAnim = controller..forward();
  }

  CameraFit _fitFor(List<LatLng> pts) => CameraFit.coordinates(
        coordinates: pts,
        padding: const EdgeInsets.fromLTRB(40, 80, 40, 40),
        maxZoom: 17,
      );

  List<LatLng> get _fitPoints {
    final r = widget.route;
    if (r != null) return r.points;
    return [for (final route in UpmRoutes.all) ...route.points];
  }

  void _fitAll() {
    if (!_mapReady) return;
    final cam = _fitFor(_fitPoints).fit(_map.camera);
    _animateTo(cam.center, cam.zoom);
  }

  void _zoom(double delta) {
    if (!_mapReady) return;
    final z = (_map.camera.zoom + delta).clamp(10.0, 19.0);
    _animateTo(_map.camera.center, z);
  }

  void _follow(String busId) {
    final b = _motion.byId(busId);
    if (b == null) return;
    setState(() {
      _followId = busId;
      _selectedStop = null;
    });
    _animateTo(b.position, math.max(_map.camera.zoom, 16.5));
  }

  void _stopFollow() => setState(() => _followId = null);

  // ----------------------------------------------------------------- taps

  void _onBusTap(Bus bus) {
    if (!widget.interactive) {
      widget.onOpenFullScreen?.call(bus.id);
      return;
    }
    BusDetailsSheet.show(context, bus, onFollow: () => _follow(bus.id));
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final routes = route == null ? UpmRoutes.all : [route];
    final stops = route == null ? UpmRoutes.allStops : route.uniqueStops;

    return Stack(children: [
      FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCenter: widget.focusPoint ?? UpmRoutes.campusCenter,
          initialZoom: widget.focusPoint != null ? 17 : 15,
          initialCameraFit:
              widget.focusPoint == null ? _fitFor(_fitPoints) : null,
          minZoom: 10,
          maxZoom: 19,
          interactionOptions: InteractionOptions(
            flags: widget.interactive
                ? InteractiveFlag.all & ~InteractiveFlag.rotate
                : InteractiveFlag.none,
          ),
          onMapReady: () {
            _mapReady = true;
            final b = _followId == null ? null : _motion.byId(_followId!);
            if (b != null) _animateTo(b.position, 16.5);
          },
          onPositionChanged: (camera, hasGesture) {
            if (hasGesture && (_followId != null || _cameraAnimating)) {
              _camAnim?.stop();
              if (_followId != null) _stopFollow();
            }
          },
          onTap: (_, _) {
            if (!widget.interactive) {
              widget.onOpenFullScreen?.call(null);
            } else if (_selectedStop != null) {
              setState(() => _selectedStop = null);
            }
          },
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: AppEnv.packageName,
            maxNativeZoom: 19,
          ),
          PolylineLayer(polylines: [
            for (final r in routes)
              Polyline(
                points: r.points,
                strokeWidth: route == null ? 4 : 5,
                color: r.color.withValues(alpha: route == null ? 0.6 : 0.85),
                borderStrokeWidth: 1.5,
                borderColor: Colors.white,
              ),
          ]),
          MarkerLayer(markers: [
            for (final s in stops)
              Marker(
                point: s.point,
                width: 30,
                height: 30,
                child: _StopDot(
                  color: route?.color ?? AppColors.darkText,
                  selected: _selectedStop?.id == s.id,
                  onTap: widget.interactive
                      ? () => setState(() => _selectedStop = s)
                      : null,
                ),
              ),
            if (widget.userLocation != null)
              Marker(
                point: widget.userLocation!,
                width: 22,
                height: 22,
                child: const _UserDot(),
              ),
          ]),
          // Only this layer rebuilds every animation frame.
          ListenableBuilder(
            listenable: _motion,
            builder: (context, _) {
              final now = DateTime.now();
              return MarkerLayer(markers: [
                for (final a in _motion.buses)
                  Marker(
                    point: a.position,
                    width: 84,
                    height: 84,
                    child: _BusMarker(
                      label: a.bus.id,
                      heading: a.heading,
                      moving: a.bus.speedKmh > 3,
                      color: UpmRoutes.byId(a.bus.routeId)?.color ??
                          AppColors.brand,
                      stale: a.bus.freshness(now) != BusFreshness.live,
                      followed: a.bus.id == _followId,
                      onTap: () => _onBusTap(a.bus),
                    ),
                  ),
              ]);
            },
          ),
          // OpenStreetMap credit (required by the OSM tile usage policy).
          const _OsmAttribution(),
        ],
      ),
      Positioned(left: 10, right: 10, top: 10, child: _topOverlay()),
      if (widget.interactive && widget.showControls)
        Positioned(right: 12, bottom: 28, child: _controls()),
    ]);
  }

  Widget _topOverlay() {
    final c = settingsController;
    if (_selectedStop != null) return _stopCard(_selectedStop!);
    if (_followId != null) {
      return Align(
        alignment: Alignment.topCenter,
        child: _Pill(
          icon: Icons.my_location,
          text: c.trf('map_following', {'id': _followId!}),
          onClose: _stopFollow,
        ),
      );
    }
    if (_error != null) {
      return _Banner(
        icon: Icons.cloud_off_outlined,
        text: c.tr('map_error'),
        actionLabel: c.tr('retry'),
        onAction: () {
          setState(() {
            _error = null;
            _loading = true;
          });
          LiveBusRepository.instance.retry();
        },
      );
    }
    if (_loading) {
      return _Banner(icon: Icons.hourglass_top, text: c.tr('map_loading'));
    }
    if (_visible(_all).isEmpty) {
      return _Banner(
        icon: Icons.info_outline,
        text: UpmSchedule.isServiceRunning()
            ? c.tr('map_no_buses')
            : c.tr('map_service_ended'),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _stopCard(BusStop stop) {
    final c = settingsController;
    final routes = UpmRoutes.routesServing(stop.id);
    StopEta? best;
    String? bestBus;
    for (final bus in _visible(_all)) {
      if (bus.freshness() != BusFreshness.live) continue;
      final r = UpmRoutes.byId(bus.routeId);
      if (r == null || !r.servesStop(stop.id)) continue;
      final eta = EtaService.etaToStop(bus, r, stop.id);
      if (eta != null && (best == null || eta.minutes < best.minutes)) {
        best = eta;
        bestBus = bus.id;
      }
    }
    return Material(
      elevation: 3,
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(children: [
          const Icon(Icons.location_on, color: AppColors.brand),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(stop.name,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(routes.map((r) => r.shortName).join(' · '),
                    style:
                        const TextStyle(fontSize: 11, color: AppColors.greyText)),
                const SizedBox(height: 2),
                Text(
                  best == null
                      ? c.tr('map_no_live_bus_for_stop')
                      : c.trf('map_next_bus',
                          {'id': bestBus!, 'n': best.minutes}),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: best == null ? AppColors.greyText : AppColors.green,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => setState(() => _selectedStop = null),
          ),
        ]),
      ),
    );
  }

  Widget _controls() {
    final c = settingsController;
    Widget btn(String tag, IconData icon, String tip, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: FloatingActionButton.small(
            heroTag: '${tag}_${identityHashCode(this)}',
            tooltip: tip,
            backgroundColor: Colors.white,
            foregroundColor: AppColors.brand,
            onPressed: onTap,
            child: Icon(icon),
          ),
        );
    return Column(children: [
      btn('in', Icons.add, c.tr('map_zoom_in'), () => _zoom(1)),
      btn('out', Icons.remove, c.tr('map_zoom_out'), () => _zoom(-1)),
      btn('fit', Icons.center_focus_strong, c.tr('map_fit_route'), () {
        _stopFollow();
        _fitAll();
      }),
      if (widget.userLocation != null)
        btn('me', Icons.person_pin_circle_outlined, c.tr('map_my_location'),
            () {
          _stopFollow();
          _animateTo(widget.userLocation!, 17);
        }),
    ]);
  }
}

// ------------------------------------------------------------------ widgets

class _BusMarker extends StatelessWidget {
  const _BusMarker({
    required this.label,
    required this.heading,
    required this.moving,
    required this.color,
    required this.stale,
    required this.followed,
    required this.onTap,
  });

  final String label;
  final double heading;
  final bool moving;
  final Color color;
  final bool stale;
  final bool followed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fill = stale ? AppColors.stale : color;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Stack(alignment: Alignment.center, children: [
        if (moving && !stale)
          Transform.rotate(
            angle: heading * math.pi / 180,
            child: SizedBox(
              width: 52,
              height: 52,
              child: Align(
                alignment: Alignment.topCenter,
                child: Icon(Icons.navigation, size: 16, color: fill),
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(
                color: followed ? AppColors.darkText : Colors.white,
                width: followed ? 3 : 2),
            boxShadow: const [
              BoxShadow(color: Color(0x4D000000), blurRadius: 4, offset: Offset(0, 2)),
            ],
          ),
          child: const Icon(Icons.directions_bus_rounded,
              color: Colors.white, size: 18),
        ),
        Positioned(
          bottom: 4,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 80),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText)),
          ),
        ),
      ]),
    );
  }
}

class _StopDot extends StatelessWidget {
  const _StopDot({required this.color, required this.selected, this.onTap});
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: selected ? 22 : 14,
            height: selected ? 22 : 14,
            decoration: BoxDecoration(
              color: selected ? color : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 3),
            ),
          ),
        ),
      );
}

class _UserDot extends StatelessWidget {
  const _UserDot();
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E88E5),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x551E88E5), blurRadius: 8)],
        ),
      );
}

class _Banner extends StatelessWidget {
  const _Banner(
      {required this.icon, required this.text, this.actionLabel, this.onAction});
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        elevation: 2,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(children: [
            Icon(icon, size: 18, color: AppColors.brand),
            const SizedBox(width: 8),
            Expanded(
                child: Text(text, style: const TextStyle(fontSize: 12))),
            if (actionLabel != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ]),
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, required this.onClose});
  final IconData icon;
  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.darkText,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Text(text,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 16, color: Colors.white),
              onPressed: onClose,
            ),
          ]),
        ),
      );
}

/// Small "© OpenStreetMap contributors" label, required by the OSM tile usage
/// policy. Built with a plain Align so it doesn't depend on flutter_map's
/// (deprecated) RichAttributionWidget. Tapping opens the OSM copyright page.
class _OsmAttribution extends StatelessWidget {
  const _OsmAttribution();

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: GestureDetector(
            onTap: () => launchUrl(
              Uri.parse('https://www.openstreetmap.org/copyright'),
              mode: LaunchMode.externalApplication,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 10, color: Color(0xFF444444)),
              ),
            ),
          ),
        ),
      );
}