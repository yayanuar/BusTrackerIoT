/// Timetable from the official UPM bus schedule.
/// Range entries ("07:00 - 10:00") mean buses run continuously in that window.
class UpmSchedule {
  UpmSchedule._();

  static const List<String> weekday = [
    '07:00 - 10:00',
    '10:30',
    '11:00',
    '11:30',
    '12:00 - 14:00',
    '14:30',
    '15:00',
    '15:30',
    '16:00 - 19:00',
    '19:30',
    '20:00',
    '20:30',
    '21:00',
    '21:30',
    '22:00',
    '22:30',
    '23:00',
  ];

  /// Saturday, Sunday, public holidays and semester break.
  static const List<String> weekend = [
    '07:30',
    '08:30',
    '09:30',
    '10:30',
    '11:30',
    '12:30',
    '13:30',
    '14:30',
    '15:30',
    '16:30',
    '17:30',
    '18:30',
    '19:30',
    '20:30',
    '21:30',
    '22:30',
    '23:00',
  ];

  /// Same timetable for both routes (as in the original app). Change here if
  /// K12/K13/K14 gets its own timetable.
  static Map<String, (List<String>, List<String>)> get byRoute => {
        'kpz_ktag': (weekday, weekend),
        'k12_k13_k14': (weekday, weekend),
      };

  /// Malaysia time (UTC+8), independent of the phone's timezone setting.
  static DateTime nowMyt() =>
      DateTime.now().toUtc().add(const Duration(hours: 8));

  static bool isWeekend(DateTime myt) =>
      myt.weekday == DateTime.saturday || myt.weekday == DateTime.sunday;

  /// Buses run from the first departure until 15 minutes after the last one.
  static bool isServiceRunning([DateTime? myt]) {
    final now = myt ?? nowMyt();
    final minutes = now.hour * 60 + now.minute;
    final start = isWeekend(now) ? 7 * 60 + 30 : 7 * 60;
    const end = 23 * 60 + 15;
    return minutes >= start && minutes < end;
  }
}
