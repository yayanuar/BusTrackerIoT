import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/tracking/geo_utils.dart';
import '../core/tracking/gps_kalman_filter.dart';
import 'location_service.dart';

enum TrackingState { idle, starting, tracking, stopping, error }

@immutable
class DriverTrackingStatus {
  const DriverTrackingStatus({
    this.state = TrackingState.idle,
    this.fix,
    this.rawAccuracyM,
    this.lastUpload,
    this.message,
    this.uploadsOk = 0,
    this.rejectedFixes = 0,
  });

  final TrackingState state;
  final FilteredFix? fix;
  final double? rawAccuracyM;
  final DateTime? lastUpload;
  final String? message;
  final int uploadsOk;
  final int rejectedFixes;

  DriverTrackingStatus copyWith({
    TrackingState? state,
    FilteredFix? fix,
    double? rawAccuracyM,
    DateTime? lastUpload,
    String? message,
    bool clearMessage = false,
    int? uploadsOk,
    int? rejectedFixes,
  }) =>
      DriverTrackingStatus(
        state: state ?? this.state,
        fix: fix ?? this.fix,
        rawAccuracyM: rawAccuracyM ?? this.rawAccuracyM,
        lastUpload: lastUpload ?? this.lastUpload,
        message: clearMessage ? null : (message ?? this.message),
        uploadsOk: uploadsOk ?? this.uploadsOk,
        rejectedFixes: rejectedFixes ?? this.rejectedFixes,
      );
}

/// Streams the driver's GPS, smooths it with a Kalman filter, and uploads it
/// to Firestore `buses/{busId}` with sensible throttling.
///
/// Write policy (keeps Firestore costs low but the map smooth):
///  * at most one write every [minInterval]
///  * write when moved >= [minDistanceM] or turned >= [minHeadingChange]
///  * heartbeat every [heartbeat] even when parked, so the bus is not shown
///    as "stale" while waiting at a stop.
class DriverTrackingService {
  DriverTrackingService({
    required this.busId,
    required this.routeId,
    required this.driverName,
    required this.driverUid,
  });

  final String busId;
  final String routeId;
  final String driverName;
  final String driverUid;

  static const Duration minInterval = Duration(seconds: 3);
  static const Duration heartbeat = Duration(seconds: 15);
  static const double minDistanceM = 8;
  static const double minHeadingChange = 20;

  final ValueNotifier<DriverTrackingStatus> status =
      ValueNotifier(const DriverTrackingStatus());

  final GpsKalmanFilter _filter = GpsKalmanFilter(accelerationStdDev: 1.2);
  StreamSubscription<Position>? _sub;
  Timer? _heartbeatTimer;
  FilteredFix? _lastUploadedFix;
  DateTime? _lastUploadAt;

  DocumentReference<Map<String, dynamic>> get _ref =>
      FirebaseFirestore.instance.collection('buses').doc(busId);

  bool get isRunning =>
      status.value.state == TrackingState.tracking ||
      status.value.state == TrackingState.starting;

  Future<void> start() async {
    if (isRunning) return;
    _set(status.value.copyWith(state: TrackingState.starting, clearMessage: true));

    final access = await LocationService.instance.ensurePermission();
    if (access != LocationAccess.granted) {
      _set(status.value.copyWith(
        state: TrackingState.error,
        message: access == LocationAccess.serviceDisabled
            ? 'Turn on Location (GPS) to start the trip.'
            : 'Location permission is required to broadcast the bus position.',
      ));
      return;
    }

    _filter.reset();
    _lastUploadedFix = null;
    _lastUploadAt = null;

    _sub = Geolocator.getPositionStream(locationSettings: _platformSettings())
        .listen(_onPosition, onError: (Object e) {
      _set(status.value.copyWith(message: 'GPS error: $e'));
    });
    _heartbeatTimer = Timer.periodic(heartbeat, (_) => _onHeartbeat());
    _set(status.value.copyWith(state: TrackingState.tracking));
  }

  Future<void> stop() async {
    _set(status.value.copyWith(state: TrackingState.stopping));
    await _sub?.cancel();
    _sub = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    try {
      await _ref.set({
        'isActive': false,
        'driverUid': driverUid,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
      _set(const DriverTrackingStatus());
    } catch (e) {
      // Offline: Firestore queues the write and sends it later. The bus also
      // auto-hides for students after Bus.staleWindow.
      _set(const DriverTrackingStatus(
          message: 'Trip ended. Status will sync when back online.'));
    }
  }

  void dispose() {
    _sub?.cancel();
    _heartbeatTimer?.cancel();
    status.dispose();
  }

  LocationSettings _platformSettings() {
    if (kIsWeb) {
      return const LocationSettings(accuracy: LocationAccuracy.high);
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return AndroidSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 2),
          // Keeps tracking alive when the screen is off / app in background.
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'UPM Bus: trip in progress',
            notificationText: 'Sharing this bus location with students.',
            enableWakeLock: true,
          ),
        );
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return AppleSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          activityType: ActivityType.automotiveNavigation,
          distanceFilter: 0,
          pauseLocationUpdatesAutomatically: false,
          showBackgroundLocationIndicator: true,
          allowBackgroundLocationUpdates: true,
        );
      default:
        return const LocationSettings(accuracy: LocationAccuracy.high);
    }
  }

  void _onPosition(Position p) {
    if (status.value.state != TrackingState.tracking) return;

    // Anti-spoofing: refuse positions from mock-location apps.
    if (p.isMocked) {
      _set(status.value.copyWith(
          message: 'Mock location detected. Disable fake GPS apps to continue.'));
      return;
    }

    final fix = _filter.process(
      position: LatLng(p.latitude, p.longitude),
      timestamp: p.timestamp,
      accuracyM: p.accuracy,
      speedMps: p.speed,
      speedAccuracyMps: p.speedAccuracy,
      headingDeg: p.heading,
    );
    if (fix == null) return;

    _set(status.value.copyWith(
      fix: fix,
      rawAccuracyM: p.accuracy,
      rejectedFixes: status.value.rejectedFixes + (fix.accepted ? 0 : 1),
      clearMessage: status.value.message?.startsWith('Mock') == true,
    ));
    if (fix.accepted) _maybeUpload(fix);
  }

  void _onHeartbeat() {
    final fix = status.value.fix;
    if (fix == null || status.value.state != TrackingState.tracking) return;
    // Don't keep re-sending a position that is too old (GPS lost).
    if (DateTime.now().difference(fix.timestamp) > const Duration(minutes: 1)) {
      _set(status.value.copyWith(message: 'Waiting for GPS signal…'));
      return;
    }
    _maybeUpload(fix, force: true);
  }

  void _maybeUpload(FilteredFix fix, {bool force = false}) {
    final now = DateTime.now();
    final last = _lastUploadedFix;
    final since = _lastUploadAt == null ? null : now.difference(_lastUploadAt!);

    var should = last == null || since == null;
    if (!should && since >= minInterval) {
      final moved = GeoUtils.distanceM(last.position, fix.position);
      final turned =
          (((fix.headingDeg - last.headingDeg + 540) % 360) - 180).abs();
      should = force ||
          moved >= minDistanceM ||
          (turned >= minHeadingChange && fix.speedMps > 1) ||
          since >= heartbeat;
    }
    if (!should) return;

    _lastUploadedFix = fix;
    _lastUploadAt = now;

    // Not awaited: when offline Firestore queues the write and the listener
    // must not block. Only the latest queued state matters.
    _ref.set({
      'routeId': routeId,
      'driverName': driverName,
      'driverUid': driverUid,
      'lat': fix.position.latitude,
      'lng': fix.position.longitude,
      'speedKmh': double.parse(fix.speedKmh.toStringAsFixed(1)),
      'heading': double.parse(fix.headingDeg.toStringAsFixed(1)),
      'accuracyM': double.parse(fix.positionStdDevM.toStringAsFixed(1)),
      'isActive': true,
      'source': 'driver_app',
      'fixTime': Timestamp.fromDate(fix.timestamp),
      'lastUpdated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)).then((_) {
      _set(status.value.copyWith(
        lastUpload: DateTime.now(),
        uploadsOk: status.value.uploadsOk + 1,
        clearMessage: status.value.message?.startsWith('Upload') == true ||
            status.value.message?.startsWith('Waiting') == true,
      ));
    }).catchError((Object e) {
      final denied = e is FirebaseException && e.code == 'permission-denied';
      _set(status.value.copyWith(
        message: denied
            ? 'Upload blocked: this account is not assigned to bus $busId.'
            : 'Upload failed, retrying: $e',
      ));
    });
  }

  void _set(DriverTrackingStatus s) {
    // ValueNotifier throws if used after dispose.
    try {
      status.value = s;
    } catch (_) {}
  }
}
