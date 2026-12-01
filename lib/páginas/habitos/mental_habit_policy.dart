import 'package:shared_preferences/shared_preferences.dart';

import '../mente/mental_progress_service.dart';
import '../mente/mental_puzzles.dart';

/// Vínculo fijo de un hábito con su único desafío diario.
/// El progreso del juego es local; Functions verifica el cupo diario
/// del intento antes de conceder XP, nunca confía en este reloj para pagos.
class MentalHabitPolicy {
  const MentalHabitPolicy._();

  static const sudokuHabitId = 'ment_001';
  static const wordsHabitId = 'ment_002';

  static bool isMental(String? habitId) =>
      habitId == sudokuHabitId || habitId == wordsHabitId;

  static String gameFor(String habitId) {
    if (habitId == sudokuHabitId) return 'sudoku';
    if (habitId == wordsHabitId) return 'sopa';
    throw ArgumentError.value(habitId, 'habitId', 'No es un desafío mental');
  }

  static String labelFor(String habitId) =>
      habitId == sudokuHabitId ? 'Sudoku diario' : 'Sopa de letras diaria';

  static String get localDay => MentalDailyKey.forDate(DateTime.now());

  static String _registrationKey(String uid, String habitId) =>
      'hh_mental_confirmed_v1_${uid}_${habitId}';

  /// Un juego solo cuenta si el servicio local guardó su finalización.
  static Future<bool> completedToday(String habitId) async {
    final result = await const MentalProgressService().progress(DateTime.now());
    return gameFor(habitId) == 'sudoku'
        ? result.sudoku : result.wordSearch;
  }

  static Future<bool> registeredToday(
      String uid, String habitId) async =>
      await SharedPreferencesAsync()
          .getString(_registrationKey(uid, habitId)) == localDay;

  /// Marca auxiliar tras respuesta confirmada del servidor. No concede XP.
  static Future<void> markConfirmed(
      String uid, String habitId) async {
    await SharedPreferencesAsync()
        .setString(_registrationKey(uid, habitId), localDay);
  }

  static DateTime get nextLocalMidnight {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1);
  }
}
