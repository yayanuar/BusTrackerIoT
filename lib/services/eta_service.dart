import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../core/tracking/geo_utils.dart';
import '../models/bus.dart';
import '../models/bus_route.dart';

class StopEta {
  const StopEta({
    required this.stop,
    required this.stopIndex,
    required this.distanceM,
    required this.minutes,
  });

  final BusStop stop;
  final int stopIndex;
  final double distanceM;
  final int minutes;
}

class RidePlan {
  const RidePlan(
      {required this.path, required this.distanceM, required this.minutes});

  /// Stops from boarding stop to destination, inclusive.
  final List<BusStop> path;
  final double distanceM;
  final int minutes;

  int get stopCount => path.length - 1;
}

/// Along-route ETA (the bus must follow the stop sequence; straight-line
/// distance to a stop behind the bus would be misleading).
class EtaService {
  EtaService._();

  /// Stop lines are straight; real roads are longer.
  static const double roadDetourFactor = 1.25;

  /// Typical campus bus speed used when the bus is stopped/slow.
  static const double fallbackSpeedKmh = 18;
  static const Duration dwellPerStop = Duration(seconds: 25);

  /// If the bus is farther than this from the route line, assume it is not
  /// currently running that route.
  static const double maxOffRouteM = 250;

  static double _effectiveSpeedMps(Bus bus) =>
      math.max(bus.speedKmh, fallbackSpeedKmh) / 3.6;

  /// Next [count] stops ahead of the bus with distance and ETA.
  static List<StopEta> upcomingStops(Bus bus, BusRoute route, {int count = 5}) {
    final pts = route.points;
    final proj = PolylineUtils.project(pts, bus.position);
    if (proj == null || proj.distanceFromLineM > maxOffRouteM) return const [];

    final result = <StopEta>[];
    var dist = PolylineUtils.segmentLengthM(pts, proj.segmentIndex) *
        (1 - proj.fraction);
    var idx = proj.segmentIndex + 1;
    var stopsPassed = 0;
    final lastIndex = pts.length - 1;
    final seen = <String>{};

    while (result.length < count && stopsPassed <= lastIndex) {
      final stop = route.stops[idx];
      if (seen.add(stop.id)) {
        result.add(_eta(bus, stop, idx, dist, stopsPassed));
      }
      // Advance to next segment (loop routes wrap around).
      if (idx >= lastIndex) {
        if (!route.isLoop) break;
        idx = 0;
      }
      dist += PolylineUtils.segmentLengthM(pts, idx);
      idx++;
      stopsPassed++;
    }
    return result;
  }

  /// ETA of [bus] to a given stop, or null if the bus isn't on [route].
  static StopEta? etaToStop(Bus bus, BusRoute route, String stopId) {
    final list =
        upcomingStops(bus, route, count: route.uniqueStops.length);
    for (final e in list) {
      if (e.stop.id == stopId) return e;
    }
    return null;
  }

  static StopEta _eta(
      Bus bus, BusStop stop, int idx, double lineDistM, int stopsBetween) {
    final roadM = lineDistM * roadDetourFactor;
    final seconds = roadM / _effectiveSpeedMps(bus) +
        stopsBetween * dwellPerStop.inSeconds;
    return StopEta(
      stop: stop,
      stopIndex: idx,
      distanceM: roadM,
      minutes: math.max(1, (seconds / 60).ceil()),
    );
  }

  /// Ride along [route] from one stop to another (forward direction, wrapping
  /// around loop routes). Returns null if either stop is not on the route.
  static RidePlan? ride(BusRoute route, String fromStopId, String toStopId) {
    final stops = route.stops;
    final last = route.isLoop ? stops.length - 1 : stops.length;
    final from = stops.indexWhere((s) => s.id == fromStopId);
    if (from < 0 || from >= last && route.isLoop) return null;
    if (!route.servesStop(toStopId)) return null;

    final path = <BusStop>[stops[from]];
    var dist = 0.0;
    var i = from;
    for (var guard = 0; guard < stops.length; guard++) {
      if (stops[i].id == toStopId && path.length > 1) break;
      var next = i + 1;
      if (next >= stops.length) {
        if (!route.isLoop) return null;
        next = 1; // stops[0] == stops[last]
        i = 0;
      }
      dist += GeoUtils.distanceM(stops[i].point, stops[next].point);
      i = next;
      path.add(stops[i]);
      if (stops[i].id == toStopId) break;
    }
    if (path.last.id != toStopId) return null;
    final roadM = dist * roadDetourFactor;
    final seconds = roadM / (fallbackSpeedKmh / 3.6) +
        math.max(0, path.length - 2) * dwellPerStop.inSeconds;
    return RidePlan(
      path: path,
      distanceM: roadM,
      minutes: math.max(1, (seconds / 60).ceil()),
    );
  }

  /// Walking time at ~4.8 km/h.
  static int walkingMinutes(LatLng from, LatLng to) =>
      math.max(1, (GeoUtils.distanceM(from, to) * 1.2 / 80).ceil());

  static String formatDistance(double m) =>
      m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';
}
