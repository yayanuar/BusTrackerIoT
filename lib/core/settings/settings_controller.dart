import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';

/// App-wide user preferences, stored locally on the device.
class SettingsController extends ChangeNotifier {
  SettingsController._();
  static final SettingsController instance = SettingsController._();

  static const _kAnnouncementAlerts = 'settings_announcement_alerts';
  static const _kLanguage = 'settings_language';
  static const _kLastSeenAnnouncement = 'settings_last_seen_announcement_ms';

  SharedPreferences? _prefs;

  bool loaded = false;

  /// Show an in-app banner + unread badge when a new announcement is published.
  bool announcementAlerts = true;
  String languageCode = 'en';

  /// createdAt (ms) of the newest announcement the user has already seen.
  int lastSeenAnnouncementMs = 0;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    announcementAlerts = _prefs!.getBool(_kAnnouncementAlerts) ?? true;
    final lang = _prefs!.getString(_kLanguage) ?? 'en';
    languageCode = AppStrings.supported.contains(lang) ? lang : 'en';
    lastSeenAnnouncementMs = _prefs!.getInt(_kLastSeenAnnouncement) ?? 0;
    loaded = true;
    notifyListeners();
  }

  String tr(String key) => AppStrings.get(languageCode, key);

  /// Translation with placeholders, e.g. trf('eta_min', {'n': 5}).
  String trf(String key, Map<String, Object> args) {
    var s = tr(key);
    args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  String timeAgo(DateTime? t) {
    if (t == null) return tr('time_unknown');
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 10) return tr('time_just_now');
    if (d.inSeconds < 60) return trf('time_seconds_ago', {'n': d.inSeconds});
    if (d.inMinutes < 60) return trf('time_minutes_ago', {'n': d.inMinutes});
    return trf('time_hours_ago', {'n': d.inHours});
  }

  Future<void> setAnnouncementAlerts(bool value) async {
    announcementAlerts = value;
    await _prefs?.setBool(_kAnnouncementAlerts, value);
    notifyListeners();
  }

  Future<void> setLanguage(String value) async {
    if (!AppStrings.supported.contains(value)) return;
    languageCode = value;
    await _prefs?.setString(_kLanguage, value);
    notifyListeners();
  }

  Future<void> markAnnouncementsSeen(int newestCreatedAtMs) async {
    if (newestCreatedAtMs <= lastSeenAnnouncementMs) return;
    lastSeenAnnouncementMs = newestCreatedAtMs;
    await _prefs?.setInt(_kLastSeenAnnouncement, newestCreatedAtMs);
    notifyListeners();
  }

  Future<void> reset() async {
    await _prefs?.remove(_kAnnouncementAlerts);
    await _prefs?.remove(_kLanguage);
    announcementAlerts = true;
    languageCode = 'en';
    notifyListeners();
  }
}

final SettingsController settingsController = SettingsController.instance;
