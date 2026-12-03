import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:latlong2/latlong.dart';

import '../../models/bus.dart';
import 'geo_utils.dart';

/// Animated state of one bus for the current frame.
class AnimatedBus {
  AnimatedBus(this.bus, this.position, this.heading);
  Bus bus;
  LatLng position;
  double heading;
}

class _Track {
  _Track(this.bus, this.from, this.to, this.fromHeading, this.toHeading);

  Bus bus;
  LatLng from;
  LatLng to;
  double fromHeading;
  double toHeading;
  Duration start = Duration.zero;
  Duration duration = Duration.zero;
  DateTime lastTargetAt = DateTime.now();
  late AnimatedBus current = AnimatedBus(bus, to, toHeading);
}

/// Smoothly glides bus markers between position updates instead of jumping.
///
/// * Each new position becomes the animation target; the marker starts from
///   wherever it currently is on screen, so there are never visible jumps.
/// * Animation length = the measured interval between updates (clamped), so
///   a bus reporting every 3 s moves continuously rather than "stop-start".
/// * Heading rotates along the shortest arc.
/// * The ticker only runs while something is moving (no idle CPU/battery use).
class BusMotionController extends ChangeNotifier {
  BusMotionController(TickerProvider vsync) {
    _ticker = vsync.createTicker(_onTick);
  }

  static const Duration minDuration = Duration(milliseconds: 600);
  static const Duration maxDuration = Duration(milliseconds: 4500);

  /// Beyond this jump the marker teleports (e.g. bus reappears elsewhere).
  static const double teleportDistanceM = 1500;

  late final Ticker _ticker;
  final Map<String, _Track> _tracks = {};
  final Stopwatch _clock = Stopwatch()..start();
  Duration get _elapsed => _clock.elapsed;

  List<AnimatedBus> get buses =>
      [for (final t in _tracks.values) t.current];

  AnimatedBus? byId(String id) => _tracks[id]?.current;

  void update(List<Bus> buses) {
    final ids = <String>{};
    final now = DateTime.now();
    for (final bus in buses) {
      ids.add(bus.id);
      final target = bus.position;
      final track = _tracks[bus.id];
      if (track == null) {
        _tracks[bus.id] = _Track(bus, target, target, bus.heading, bus.heading)
          ..start = _elapsed;
        continue;
      }
      final moved = track.to != target || track.toHeading != bus.heading;
      track.bus = bus;
      track.current.bus = bus;
      if (!moved) continue;

      final jump = GeoUtils.distanceM(track.current.position, target);
      final interval = now.difference(track.lastTargetAt);
      track.lastTargetAt = now;
      track.from = track.current.position;
      track.fromHeading = track.current.heading;
      track.to = target;
      track.toHeading = bus.heading;
      track.start = _elapsed;
      track.duration = jump > teleportDistanceM
          ? Duration.zero
          : Duration(
              milliseconds: interval.inMilliseconds
                  .clamp(minDuration.inMilliseconds, maxDuration.inMilliseconds));
    }
    _tracks.removeWhere((id, _) => !ids.contains(id));
    _ensureTicking();
    notifyListeners();
  }

  void _ensureTicking() {
    // One frame is enough to settle finished/teleported tracks; _onTick
    // stops the ticker as soon as nothing is moving.
    if (_tracks.isNotEmpty && !_ticker.isActive) _ticker.start();
  }

  void _onTick(Duration _) {
    var stillMoving = false;
    for (final t in _tracks.values) {
      final dt = t.duration.inMicroseconds == 0
          ? 1.0
          : ((_elapsed - t.start).inMicroseconds / t.duration.inMicroseconds)
              .clamp(0.0, 1.0);
      // Ease-out-ish linear blend: constant speed looks most natural for a
      // vehicle, with a slight ease at the end to hide update jitter.
      final e = Curves.easeOutSine.transform(dt.toDouble());
      t.current.position = GeoUtils.lerp(t.from, t.to, e);
      t.current.heading = GeoUtils.lerpAngleDeg(t.fromHeading, t.toHeading, e);
      if (dt < 1.0) stillMoving = true;
    }
    notifyListeners();
    if (!stillMoving) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
