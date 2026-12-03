import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'geo_utils.dart';

/// Output of [GpsKalmanFilter.process].
class FilteredFix {
  const FilteredFix({
    required this.position,
    required this.speedMps,
    required this.headingDeg,
    required this.positionStdDevM,
    required this.timestamp,
    required this.accepted,
  });

  final LatLng position;
  final double speedMps;

  /// Degrees clockwise from north. Held steady when the bus is stopped.
  final double headingDeg;

  /// 1-sigma horizontal uncertainty of the filtered position.
  final double positionStdDevM;
  final DateTime timestamp;

  /// False when the raw fix was rejected as an outlier (the returned position
  /// is then the filter's prediction).
  final bool accepted;

  double get speedKmh => speedMps * 3.6;
}

/// Constant-velocity Kalman filter for GPS tracking of a road vehicle.
///
/// State per axis (east, north): [position (m), velocity (m/s)] in a local
/// metric plane. The two axes are independent, so instead of 4x4 matrices we
/// run two 2x2 filters, which is numerically identical and much cheaper.
///
///  * Predict: x = F x,  P = F P Fᵀ + Q  (white-noise acceleration model)
///  * Update with GPS position, R = accuracy²
///  * Optional update with GPS Doppler velocity (speed + heading), which is
///    usually far more precise than differentiating positions.
///  * Chi-square gating rejects multipath "jumps" (99.9 %, 2 dof = 13.82).
///  * After [maxConsecutiveRejects] rejections in a row the filter resets, so
///    a genuine relocation (e.g. after a GPS outage) is accepted.
class GpsKalmanFilter {
  GpsKalmanFilter({
    this.accelerationStdDev = 1.0,
    this.minPositionStdDev = 3.0,
    this.defaultPositionStdDev = 10.0,
    this.maxAcceptedAccuracy = 60.0,
    this.gateChiSquare = 13.82,
    this.maxConsecutiveRejects = 3,
    this.maxGap = const Duration(seconds: 30),
    this.maxPlausibleSpeedMps = 33.0, // ~120 km/h: a campus bus never exceeds this
  });

  /// σa – how hard the bus can accelerate/brake (m/s²). Higher = more responsive,
  /// lower = smoother.
  final double accelerationStdDev;
  final double minPositionStdDev;
  final double defaultPositionStdDev;

  /// Fixes worse than this (metres) are ignored completely.
  final double maxAcceptedAccuracy;
  final double gateChiSquare;
  final int maxConsecutiveRejects;
  final Duration maxGap;
  final double maxPlausibleSpeedMps;

  LocalProjection? _proj;
  final _Axis _e = _Axis();
  final _Axis _n = _Axis();
  DateTime? _lastTime;
  double _headingDeg = 0;
  int _rejects = 0;

  bool get isInitialized => _proj != null;

  void reset() {
    _proj = null;
    _lastTime = null;
    _rejects = 0;
  }

  /// Feed one raw GPS fix. Returns null if the fix is unusable and the filter
  /// has nothing to report yet.
  ///
  /// [accuracyM]   horizontal accuracy (68 %) reported by the device, if any.
  /// [speedMps]    Doppler speed from the receiver (negative/null = unknown).
  /// [headingDeg]  course over ground (negative/null = unknown).
  FilteredFix? process({
    required LatLng position,
    required DateTime timestamp,
    double? accuracyM,
    double? speedMps,
    double? speedAccuracyMps,
    double? headingDeg,
  }) {
    if (!GeoUtils.isValid(position.latitude, position.longitude)) {
      return _current(timestamp, accepted: false);
    }
    final acc = (accuracyM == null || accuracyM <= 0)
        ? defaultPositionStdDev
        : accuracyM;
    if (acc > maxAcceptedAccuracy) {
      return _current(timestamp, accepted: false);
    }
    final r = math.pow(math.max(acc, minPositionStdDev), 2).toDouble();

    // First fix, or too long since the last one -> (re)initialise.
    if (_proj == null ||
        _lastTime == null ||
        timestamp.difference(_lastTime!) > maxGap ||
        timestamp.isBefore(_lastTime!)) {
      _initialise(position, timestamp, r, speedMps, headingDeg);
      return _current(timestamp, accepted: true);
    }

    final dt = timestamp.difference(_lastTime!).inMicroseconds / 1e6;
    if (dt > 0) {
      final q = accelerationStdDev * accelerationStdDev;
      _e.predict(dt, q);
      _n.predict(dt, q);
    }
    _lastTime = timestamp;

    // Re-anchor the local plane if we drift far from the origin (keeps the
    // equirectangular approximation precise).
    final (ze, zn) = _proj!.toMeters(position);
    if (ze.abs() > 20000 || zn.abs() > 20000) {
      _initialise(position, timestamp, r, speedMps, headingDeg);
      return _current(timestamp, accepted: true);
    }

    // Innovation gating (Mahalanobis distance, 2 dof).
    final ye = ze - _e.p;
    final yn = zn - _n.p;
    final d2 = ye * ye / (_e.p00 + r) + yn * yn / (_n.p00 + r);
    if (d2 > gateChiSquare) {
      _rejects++;
      if (_rejects >= maxConsecutiveRejects) {
        _initialise(position, timestamp, r, speedMps, headingDeg);
        return _current(timestamp, accepted: true);
      }
      return _current(timestamp, accepted: false);
    }
    _rejects = 0;

    _e.updatePosition(ze, r);
    _n.updatePosition(zn, r);

    // Fuse Doppler velocity when the receiver provides it.
    if (speedMps != null && speedMps >= 0 && speedMps < maxPlausibleSpeedMps) {
      final sAcc = (speedAccuracyMps != null && speedAccuracyMps > 0)
          ? speedAccuracyMps
          : 1.0;
      final rv = math.pow(math.max(sAcc, 0.3), 2).toDouble();
      if (speedMps < 0.3) {
        // Stationary: a zero-velocity update kills GPS drift at bus stops.
        _e.updateVelocity(0, rv);
        _n.updateVelocity(0, rv);
      } else if (headingDeg != null && headingDeg >= 0) {
        final h = headingDeg * math.pi / 180;
        _e.updateVelocity(speedMps * math.sin(h), rv);
        _n.updateVelocity(speedMps * math.cos(h), rv);
      }
    }

    // Physical plausibility clamp.
    final speed = math.sqrt(_e.v * _e.v + _n.v * _n.v);
    if (speed > maxPlausibleSpeedMps) {
      final k = maxPlausibleSpeedMps / speed;
      _e.v *= k;
      _n.v *= k;
    }
    return _current(timestamp, accepted: true);
  }

  void _initialise(LatLng position, DateTime t, double r, double? speedMps,
      double? headingDeg) {
    _proj = LocalProjection(position);
    _lastTime = t;
    _rejects = 0;
    var ve = 0.0, vn = 0.0;
    if (speedMps != null &&
        speedMps > 0.3 &&
        headingDeg != null &&
        headingDeg >= 0) {
      final h = headingDeg * math.pi / 180;
      ve = speedMps * math.sin(h);
      vn = speedMps * math.cos(h);
      _headingDeg = headingDeg;
    }
    _e.init(0, ve, r, 25);
    _n.init(0, vn, r, 25);
  }

  FilteredFix? _current(DateTime t, {required bool accepted}) {
    final proj = _proj;
    if (proj == null) return null;
    final speed = math.sqrt(_e.v * _e.v + _n.v * _n.v);
    if (speed > 1.0) {
      _headingDeg = (math.atan2(_e.v, _n.v) * 180 / math.pi + 360) % 360;
    }
    return FilteredFix(
      position: proj.toLatLng(_e.p, _n.p),
      speedMps: speed < 0.3 ? 0 : speed,
      headingDeg: _headingDeg,
      positionStdDevM: math.sqrt((_e.p00 + _n.p00) / 2),
      timestamp: t,
      accepted: accepted,
    );
  }
}

/// One axis of the constant-velocity model: state [p, v], covariance P (2x2).
class _Axis {
  double p = 0, v = 0;
  double p00 = 1, p01 = 0, p10 = 0, p11 = 1;

  void init(double pos, double vel, double posVar, double velVar) {
    p = pos;
    v = vel;
    p00 = posVar;
    p01 = 0;
    p10 = 0;
    p11 = velVar;
  }

  void predict(double dt, double q) {
    p += v * dt;
    final dt2 = dt * dt;
    final dt3 = dt2 * dt;
    final dt4 = dt3 * dt;
    final n00 = p00 + dt * (p01 + p10) + dt2 * p11 + q * dt4 / 4;
    final n01 = p01 + dt * p11 + q * dt3 / 2;
    final n10 = p10 + dt * p11 + q * dt3 / 2;
    final n11 = p11 + q * dt2;
    p00 = n00;
    p01 = n01;
    p10 = n10;
    p11 = n11;
  }

  /// Measurement H = [1, 0].
  void updatePosition(double z, double r) {
    final s = p00 + r;
    final k0 = p00 / s;
    final k1 = p10 / s;
    final y = z - p;
    p += k0 * y;
    v += k1 * y;
    final n00 = (1 - k0) * p00;
    final n01 = (1 - k0) * p01;
    final n10 = p10 - k1 * p00;
    final n11 = p11 - k1 * p01;
    p00 = n00;
    p01 = n01;
    p10 = n10;
    p11 = n11;
  }

  /// Measurement H = [0, 1].
  void updateVelocity(double z, double r) {
    final s = p11 + r;
    final k0 = p01 / s;
    final k1 = p11 / s;
    final y = z - v;
    p += k0 * y;
    v += k1 * y;
    final n00 = p00 - k0 * p10;
    final n01 = p01 - k0 * p11;
    final n10 = (1 - k1) * p10;
    final n11 = (1 - k1) * p11;
    p00 = n00;
    p01 = n01;
    p10 = n10;
    p11 = n11;
  }
}
