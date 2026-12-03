import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

/// Where a live position came from.
enum BusSource { driverApp, iotTracker }

/// How recent a bus's last position is.
enum BusFreshness { live, stale, offline }

/// One bus and its latest telemetry, regardless of source.
class Bus {
  const Bus({
    required this.id,
    required this.routeId,
    required this.lat,
    required this.lng,
    required this.speedKmh,
    required this.heading,
    required this.isActive,
    required this.lastUpdated,
    required this.source,
    this.driverName = '',
    this.accuracyM,
    this.capacity = 40,
    this.occupancy = 0,
  });

  /// Shown as "live" if updated within this window.
  static const Duration liveWindow = Duration(seconds: 90);

  /// Shown greyed out ("last seen …") until this age, then hidden.
  static const Duration staleWindow = Duration(minutes: 5);

  final String id;
  final String routeId; // empty = not assigned
  final double lat;
  final double lng;
  final double speedKmh;
  final double heading;
  final bool isActive;
  final DateTime? lastUpdated;
  final BusSource source;
  final String driverName;
  final double? accuracyM;
  final int capacity;
  final int occupancy;

  LatLng get position => LatLng(lat, lng);

  BusFreshness freshness([DateTime? now]) {
    if (!isActive || lastUpdated == null) return BusFreshness.offline;
    final age = (now ?? DateTime.now()).difference(lastUpdated!);
    if (age <= liveWindow) return BusFreshness.live;
    if (age <= staleWindow) return BusFreshness.stale;
    return BusFreshness.offline;
  }

  Bus copyWith({
    double? lat,
    double? lng,
    double? speedKmh,
    double? heading,
    String? routeId,
  }) =>
      Bus(
        id: id,
        routeId: routeId ?? this.routeId,
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        speedKmh: speedKmh ?? this.speedKmh,
        heading: heading ?? this.heading,
        isActive: isActive,
        lastUpdated: lastUpdated,
        source: source,
        driverName: driverName,
        accuracyM: accuracyM,
        capacity: capacity,
        occupancy: occupancy,
      );

  static double _d(Object? v) => v is num ? v.toDouble() : 0.0;
  static int _i(Object? v, int fallback) => v is num ? v.toInt() : fallback;

  /// Firestore `buses/{busId}` written by the driver app.
  factory Bus.fromFirestore(String id, Map<String, dynamic> map) {
    final ts = map['lastUpdated'];
    return Bus(
      id: id,
      routeId: (map['routeId'] ?? '').toString(),
      driverName: (map['driverName'] ?? '').toString(),
      lat: _d(map['lat']),
      lng: _d(map['lng']),
      speedKmh: _d(map['speedKmh']),
      heading: _d(map['heading']),
      accuracyM: map['accuracyM'] is num ? _d(map['accuracyM']) : null,
      isActive: map['isActive'] == true,
      lastUpdated: ts is Timestamp ? ts.toDate() : null,
      capacity: _i(map['capacity'], 40),
      occupancy: _i(map['occupancy'], 0),
      source: BusSource.driverApp,
    );
  }

  /// Realtime Database `/buses/{key}` written by the IoT GPS tracker.
  factory Bus.fromRtdb(String key, Map<dynamic, dynamic> map,
      {required DateTime receivedAt}) {
    final status = (map['status'] ?? '').toString().toUpperCase();
    return Bus(
      id: (map['bus_id'] ?? key).toString(),
      routeId: (map['routeId'] ?? map['route_id'] ?? '').toString(),
      driverName: (map['driverName'] ?? '').toString(),
      lat: _d(map['latitude'] ?? map['lat']),
      lng: _d(map['longitude'] ?? map['lng']),
      speedKmh: _d(map['speed_kmph'] ?? map['speedKmh']),
      heading: _d(map['heading'] ?? map['course']),
      accuracyM: map['hdop'] is num ? _d(map['hdop']) * 5.0 : null,
      isActive: status == 'ONLINE' || map['isActive'] == true,
      lastUpdated: _parseDeviceTime(
              map['timestamp'] ?? map['updated_at'] ?? map['lastUpdated']) ??
          receivedAt,
      capacity: _i(map['capacity'], 40),
      occupancy: _i(map['occupancy'], 0),
      source: BusSource.iotTracker,
    );
  }

  static DateTime? _parseDeviceTime(Object? v) {
    if (v is num) {
      final n = v.toInt();
      if (n > 1000000000000) return DateTime.fromMillisecondsSinceEpoch(n);
      if (n > 1000000000) return DateTime.fromMillisecondsSinceEpoch(n * 1000);
      return null;
    }
    if (v is String) return DateTime.tryParse(v);
    return null;
  }
}
