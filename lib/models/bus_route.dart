import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

class BusStop {
  const BusStop(this.id, this.name, this.point);

  final String id;
  final String name;
  final LatLng point;

  @override
  bool operator ==(Object other) => other is BusStop && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A loop route: the last stop is the same as the first (return leg).
class BusRoute {
  const BusRoute({
    required this.id,
    required this.busNumber,
    required this.title,
    required this.shortName,
    required this.color,
    required this.stops,
  });

  /// Stable id stored in Firestore `buses/{id}.routeId`.
  final String id;
  final String busNumber;
  final String title;
  final String shortName;
  final Color color;
  final List<BusStop> stops;

  List<LatLng> get points => [for (final s in stops) s.point];

  bool get isLoop => stops.length > 1 && stops.first.id == stops.last.id;

  /// Stops without the duplicated return stop (for markers and lists).
  List<BusStop> get uniqueStops =>
      isLoop ? stops.sublist(0, stops.length - 1) : stops;

  bool servesStop(String stopId) => stops.any((s) => s.id == stopId);
}
