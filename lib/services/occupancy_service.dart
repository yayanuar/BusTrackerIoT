import '../models/bus.dart';

enum CrowdLevel { low, moderate, full }

class OccupancyEstimate {
  const OccupancyEstimate({
    required this.passengers,
    required this.capacity,
    required this.isDemo,
  });

  final int passengers;
  final int capacity;

  /// True while occupancy is simulated (no passenger counter installed yet).
  final bool isDemo;

  double get ratio =>
      capacity <= 0 ? 0 : (passengers / capacity).clamp(0.0, 1.0).toDouble();

  CrowdLevel get level {
    if (ratio < 0.5) return CrowdLevel.low;
    if (ratio < 0.85) return CrowdLevel.moderate;
    return CrowdLevel.full;
  }
}

/// PLACEHOLDER occupancy. Replace [estimate] with real sensor data
/// (e.g. IR door counter / camera) when it is available: just write
/// `occupancy` to the bus document and set [useDemoData] to false.
class OccupancyService {
  OccupancyService._();

  static const bool useDemoData = true;

  static OccupancyEstimate estimate(Bus bus, [DateTime? now]) {
    if (!useDemoData || bus.occupancy > 0) {
      return OccupancyEstimate(
          passengers: bus.occupancy, capacity: bus.capacity, isDemo: false);
    }
    // Deterministic demo value: stable for 5 minutes per bus, busier at
    // class-change peaks (07–09, 12–14, 17–19).
    final t = now ?? DateTime.now();
    final bucket = t.millisecondsSinceEpoch ~/ (5 * 60 * 1000);
    final seed = (bus.id.hashCode ^ bucket) & 0x7fffffff;
    final peak = (t.hour >= 7 && t.hour < 9) ||
        (t.hour >= 12 && t.hour < 14) ||
        (t.hour >= 17 && t.hour < 19);
    final base = peak ? 0.55 : 0.2;
    final ratio = (base + (seed % 35) / 100).clamp(0.0, 1.0);
    return OccupancyEstimate(
      passengers: (ratio * bus.capacity).round(),
      capacity: bus.capacity,
      isDemo: true,
    );
  }
}
