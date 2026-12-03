import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../config/app_env.dart';
import '../core/tracking/gps_kalman_filter.dart';
import '../models/bus.dart';

/// One shared, cached feed of live buses for the whole app.
///
/// Merges two sources:
///   * Firestore `buses` (phone-based driver app, already Kalman-filtered on
///     the driver's phone before upload)
///   * Realtime Database `/buses` (IoT GPS trackers, filtered here)
///
/// Every screen listens to the same subscription, so opening tabs or
/// rebuilding widgets never creates duplicate Firestore listeners.
class LiveBusRepository {
  LiveBusRepository._();
  static final LiveBusRepository instance = LiveBusRepository._();

  late final StreamController<List<Bus>> _controller =
      StreamController<List<Bus>>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );

  List<Bus>? _latest;
  Map<String, Bus> _driverBuses = {};
  Map<String, Bus> _iotBuses = {};
  final Map<String, GpsKalmanFilter> _iotFilters = {};
  final Map<String, DateTime> _iotLastFixTime = {};

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _fsSub;
  StreamSubscription<DatabaseEvent>? _rtdbSub;
  Timer? _freshnessTimer;
  bool _running = false;

  /// Latest value (live + stale buses), or null before the first event.
  List<Bus>? get latest => _latest;

  /// Emits the cached value immediately, then every update.
  /// Call once (e.g. in initState) and keep the stream.
  Stream<List<Bus>> watch() async* {
    if (_latest != null) yield _latest!;
    yield* _controller.stream;
  }

  /// Restart both listeners (e.g. after sign-in or a permission error).
  void retry() {
    _stop();
    if (_controller.hasListener) _start();
  }

  void _start() {
    if (_running) return;
    _running = true;

    _fsSub = FirebaseFirestore.instance
        .collection('buses')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .listen((snap) {
      _driverBuses = {
        for (final d in snap.docs) d.id: Bus.fromFirestore(d.id, d.data()),
      };
      _emit();
    }, onError: (Object e) {
      debugPrint('Firestore buses error: $e');
      _controller.addError(e);
    });

    final url = AppEnv.realtimeDatabaseUrl;
    if (url != null) {
      try {
        final db = FirebaseDatabase.instanceFor(app: Firebase.app(), databaseURL: url);
        _rtdbSub = db.ref('buses').onValue.listen(_onRtdb, onError: (Object e) {
          // IoT feed is optional; keep showing driver-app buses.
          debugPrint('RTDB buses error: $e');
        });
      } catch (e) {
        debugPrint('RTDB unavailable: $e');
      }
    }

    // Re-evaluate freshness so silent buses fade out without new data.
    _freshnessTimer =
        Timer.periodic(const Duration(seconds: 15), (_) => _emit());
  }

  void _stop() {
    _fsSub?.cancel();
    _rtdbSub?.cancel();
    _freshnessTimer?.cancel();
    _fsSub = null;
    _rtdbSub = null;
    _freshnessTimer = null;
    _running = false;
  }

  void _onRtdb(DatabaseEvent event) {
    final raw = event.snapshot.value;
    final now = DateTime.now();
    final next = <String, Bus>{};
    if (raw is Map) {
      raw.forEach((key, value) {
        if (value is! Map) return;
        var bus = Bus.fromRtdb(key.toString(), value, receivedAt: now);
        if (!bus.isActive || bus.lat == 0 || bus.lng == 0) return;
        bus = _filterIot(bus);
        next[bus.id] = bus;
      });
    }
    _iotBuses = next;
    _emit();
  }

  /// IoT trackers send raw NMEA positions; smooth them with a Kalman filter.
  Bus _filterIot(Bus bus) {
    final t = bus.lastUpdated ?? DateTime.now();
    final previous = _iotLastFixTime[bus.id];
    final filter = _iotFilters.putIfAbsent(bus.id, () => GpsKalmanFilter());
    if (previous != null && !t.isAfter(previous)) {
      // Same fix delivered again (another child changed); keep last output.
      final last = _iotBuses[bus.id];
      return last ?? bus;
    }
    _iotLastFixTime[bus.id] = t;
    final fix = filter.process(
      position: bus.position,
      timestamp: t,
      accuracyM: bus.accuracyM,
      speedMps: bus.speedKmh / 3.6,
      headingDeg: bus.speedKmh > 3 ? bus.heading : null,
    );
    if (fix == null) return bus;
    return bus.copyWith(
      lat: fix.position.latitude,
      lng: fix.position.longitude,
      speedKmh: fix.speedKmh,
      heading: fix.headingDeg,
    );
  }

  void _emit() {
    final now = DateTime.now();
    final merged = <String, Bus>{..._driverBuses};
    _iotBuses.forEach((id, iot) {
      final existing = merged[id];
      final newer = existing == null ||
          (iot.lastUpdated ?? DateTime(0))
              .isAfter(existing.lastUpdated ?? DateTime(0));
      if (newer) merged[id] = iot;
    });
    final list = merged.values
        .where((b) => b.freshness(now) != BusFreshness.offline)
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    _latest = list;
    if (!_controller.isClosed) _controller.add(list);
  }
}
