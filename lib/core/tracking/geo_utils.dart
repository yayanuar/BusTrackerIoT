import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Small, dependency-free geodesy helpers used by tracking, ETA and search.
class GeoUtils {
  GeoUtils._();

  static const double earthRadiusM = 6371008.8;

  static double _rad(double deg) => deg * math.pi / 180.0;
  static double _deg(double rad) => rad * 180.0 / math.pi;

  /// Great-circle (haversine) distance in metres.
  static double distanceM(LatLng a, LatLng b) {
    final dLat = _rad(b.latitude - a.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(a.latitude)) *
            math.cos(_rad(b.latitude)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * earthRadiusM * math.asin(math.min(1.0, math.sqrt(h.toDouble())));
  }

  /// Initial bearing from [a] to [b], degrees clockwise from north (0..360).
  static double bearingDeg(LatLng a, LatLng b) {
    final lat1 = _rad(a.latitude);
    final lat2 = _rad(b.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final y = math.sin(dLng) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(dLng);
    return (_deg(math.atan2(y, x)) + 360) % 360;
  }

  /// Linear interpolation between two coordinates (fine for short hops).
  static LatLng lerp(LatLng a, LatLng b, double t) => LatLng(
        a.latitude + (b.latitude - a.latitude) * t,
        a.longitude + (b.longitude - a.longitude) * t,
      );

  /// Interpolates angles along the shortest arc (e.g. 350° -> 10° goes via 0°).
  static double lerpAngleDeg(double a, double b, double t) {
    final diff = ((b - a + 540) % 360) - 180;
    return (a + diff * t + 360) % 360;
  }

  static bool isValid(double lat, double lng) =>
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180 &&
      !(lat == 0 && lng == 0);
}

/// Equirectangular projection to a local metric plane around an origin.
/// Accurate to centimetres over a campus-sized area; used by the Kalman filter.
class LocalProjection {
  LocalProjection(this.origin)
      : _cosLat = math.cos(origin.latitude * math.pi / 180.0);

  final LatLng origin;
  final double _cosLat;
  static const double _mPerDeg = GeoUtils.earthRadiusM * math.pi / 180.0;

  /// Returns (east, north) in metres.
  (double, double) toMeters(LatLng p) => (
        (p.longitude - origin.longitude) * _mPerDeg * _cosLat,
        (p.latitude - origin.latitude) * _mPerDeg,
      );

  LatLng toLatLng(double east, double north) => LatLng(
        origin.latitude + north / _mPerDeg,
        origin.longitude + east / (_mPerDeg * _cosLat),
      );
}

/// Result of projecting a point onto a polyline.
class PolylineProjection {
  const PolylineProjection({
    required this.segmentIndex,
    required this.fraction,
    required this.distanceFromLineM,
    required this.snapped,
  });

  /// Index i of the segment points[i] -> points[i+1].
  final int segmentIndex;

  /// 0..1 position along that segment.
  final double fraction;
  final double distanceFromLineM;
  final LatLng snapped;
}

class PolylineUtils {
  PolylineUtils._();

  static PolylineProjection? project(List<LatLng> points, LatLng p) {
    if (points.length < 2) return null;
    final proj = LocalProjection(p);
    PolylineProjection? best;
    for (var i = 0; i < points.length - 1; i++) {
      final (ax, ay) = proj.toMeters(points[i]);
      final (bx, by) = proj.toMeters(points[i + 1]);
      final dx = bx - ax;
      final dy = by - ay;
      final len2 = dx * dx + dy * dy;
      // p is the origin (0,0) of the local projection.
      var t = len2 == 0 ? 0.0 : ((-ax) * dx + (-ay) * dy) / len2;
      t = t.clamp(0.0, 1.0);
      final sx = ax + t * dx;
      final sy = ay + t * dy;
      final d = math.sqrt(sx * sx + sy * sy);
      if (best == null || d < best.distanceFromLineM) {
        best = PolylineProjection(
          segmentIndex: i,
          fraction: t,
          distanceFromLineM: d,
          snapped: proj.toLatLng(sx, sy),
        );
      }
    }
    return best;
  }

  static double segmentLengthM(List<LatLng> pts, int i) =>
      GeoUtils.distanceM(pts[i], pts[i + 1]);
}
