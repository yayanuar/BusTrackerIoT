import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationAccess { granted, serviceDisabled, denied, deniedForever }

/// Device location helpers for students (nearest bus / nearby stops).
/// Location is only requested when the user taps a feature that needs it.
class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  LatLng? _cached;
  DateTime? _cachedAt;

  Future<LocationAccess> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
        return LocationAccess.denied;
      case LocationPermission.deniedForever:
        return LocationAccess.deniedForever;
      default:
        return LocationAccess.granted;
    }
  }

  /// True if permission was already granted (never shows a prompt).
  Future<bool> hasPermission() async {
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  }

  /// Current user location, cached for 30 s to avoid hammering the GPS.
  Future<LatLng?> currentLocation({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _cached != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < const Duration(seconds: 30)) {
      return _cached;
    }
    Position? last;
    try {
      last = await Geolocator.getLastKnownPosition(); // not supported on web
    } catch (_) {}
    Position pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (_) {
      if (last == null) return _cached;
      pos = last;
    }
    _cached = LatLng(pos.latitude, pos.longitude);
    _cachedAt = DateTime.now();
    return _cached;
  }

  Future<void> openSettings(LocationAccess access) async {
    if (access == LocationAccess.serviceDisabled) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}
