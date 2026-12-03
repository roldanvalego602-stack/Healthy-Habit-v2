import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Información visual calculada con el mismo calendario que usa el backend.
/// No decide permisos ni concede registros; Firestore sigue siendo autoritativo.
class HabitNextSession {
  const HabitNextSession._();

  static bool _initialized = false;
  static void _init() {
    if (!_initialized) {
      tz_data.initializeTimeZones();
      _initialized = true;
    }
  }

  static ({String key, DateTime next}) period({
    required DateTime now,
    required String frequency,
    required String zone,
  }) {
    _init();
    final location = tz.getLocation(zone);
    final date = tz.TZDateTime.from(now, location);
    final day = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    if (frequency == 'daily') {
      return (key: 'day_$day',
        next: tz.TZDateTime(location, date.year, date.month, date.day + 1));
    }
    if (frequency == 'weekly') {
      final monday = tz.TZDateTime(location,
          date.year, date.month, date.day - (date.weekday - 1));
      final mondayKey = '${monday.year.toString().padLeft(4, '0')}-'
          '${monday.month.toString().padLeft(2, '0')}-'
          '${monday.day.toString().padLeft(2, '0')}';
      return (key: 'week_$mondayKey',
        next: tz.TZDateTime(
          location, date.year, date.month, date.day + 8 - date.weekday));
    }
    throw ArgumentError.value(frequency, 'frequency');
  }

  static String display(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month a las $hour:$minute (hora del teléfono)';
  }
}
