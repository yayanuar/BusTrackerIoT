import 'package:latlong2/latlong.dart';

import '../core/tracking/geo_utils.dart';
import '../data/upm_routes.dart';
import '../models/bus.dart';
import '../models/bus_route.dart';
import 'eta_service.dart';

class JourneyOption {
  const JourneyOption({
    required this.route,
    required this.destination,
    this.boardStop,
    this.walkMinutes,
    this.ride,
    this.nextBusId,
    this.nextBusMinutes,
  });

  final BusRoute route;
  final BusStop destination;

  /// Null when the user's location is unknown.
  final BusStop? boardStop;
  final int? walkMinutes;
  final RidePlan? ride;
  final String? nextBusId;
  final int? nextBusMinutes;

  bool get alreadyThere => boardStop?.id == destination.id;

  /// Walk + wait + ride. Unknown waits count as 15 min (typical headway).
  int get totalMinutes =>
      (walkMinutes ?? 0) +
      (nextBusMinutes == null
          ? 15
          : (nextBusMinutes! > (walkMinutes ?? 0)
              ? nextBusMinutes! - (walkMinutes ?? 0)
              : 0)) +
      (ride?.minutes ?? 0);
}

class NearbyStop {
  const NearbyStop(this.stop, this.distanceM, this.walkMinutes);
  final BusStop stop;
  final double distanceM;
  final int walkMinutes;
}

/// Simple campus journey planner: pick the route + boarding stop that gets the
/// student to the destination soonest, using live bus ETAs when available.
class JourneyPlanner {
  JourneyPlanner._();

  static List<NearbyStop> nearbyStops(LatLng user, {int limit = 6}) {
    final list = [
      for (final s in UpmRoutes.allStops)
        NearbyStop(s, GeoUtils.distanceM(user, s.point),
            EtaService.walkingMinutes(user, s.point)),
    ]..sort((a, b) => a.distanceM.compareTo(b.distanceM));
    return list.take(limit).toList();
  }

  static BusStop nearestStopOn(BusRoute route, LatLng user) {
    var best = route.uniqueStops.first;
    var bestD = double.infinity;
    for (final s in route.uniqueStops) {
      final d = GeoUtils.distanceM(user, s.point);
      if (d < bestD) {
        bestD = d;
        best = s;
      }
    }
    return best;
  }

  /// Soonest live bus arriving at [stop] on [route].
  static (String, int)? nextBus(BusRoute route, BusStop stop, List<Bus> buses) {
    (String, int)? best;
    for (final b in buses) {
      if (b.routeId != route.id || b.freshness() != BusFreshness.live) continue;
      final eta = EtaService.etaToStop(b, route, stop.id);
      if (eta != null && (best == null || eta.minutes < best.$2)) {
        best = (b.id, eta.minutes);
      }
    }
    return best;
  }

  static List<JourneyOption> plan({
    required BusStop destination,
    required LatLng? user,
    required List<Bus> buses,
  }) {
    final options = <JourneyOption>[];
    for (final route in UpmRoutes.routesServing(destination.id)) {
      if (user == null) {
        options.add(JourneyOption(route: route, destination: destination));
        continue;
      }
      final board = nearestStopOn(route, user);
      final walk = EtaService.walkingMinutes(user, board.point);
      if (board.id == destination.id) {
        options.add(JourneyOption(
            route: route,
            destination: destination,
            boardStop: board,
            walkMinutes: walk));
        continue;
      }
      final ride = EtaService.ride(route, board.id, destination.id);
      final next = nextBus(route, board, buses);
      options.add(JourneyOption(
        route: route,
        destination: destination,
        boardStop: board,
        walkMinutes: walk,
        ride: ride,
        nextBusId: next?.$1,
        nextBusMinutes: next?.$2,
      ));
    }
    options.sort((a, b) => a.totalMinutes.compareTo(b.totalMinutes));
    return options;
  }
}
