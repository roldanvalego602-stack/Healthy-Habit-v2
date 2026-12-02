import 'mental_habit_policy.dart';
import 'catalogo.dart';

/// Asignación estable de herramientas según el identificador oficial.
/// No altera el objetivo ni el XP fijados por el catálogo del servidor.
class HabitDefaultToolPolicy {
  const HabitDefaultToolPolicy._();

  /// Regla de presentación. El backend repite la comprobación usando
  /// su propio catálogo y el estado privado de la evidencia.
  static bool requiresPhoto(String? habitId) {
    if (habitId == null) return false;
    final definition = findHabitById(habitId);
    return definition?['difficulty'] == 'Difícil';
  }

  static Map<String, dynamic> forId(String habitId) {
    if (MentalHabitPolicy.isMental(habitId)) {
      // La partida se abre por separado: 'manual' aquí configura solamente
      // la activación. El registro exige completar el juego local.
      return const {'type': 'manual', 'target': 1, 'unit': 'vez'};
    }

    if (habitId.startsWith('hidr_')) {
      final target = switch (habitId) {
        'hidr_004' || 'hidr_006' => 2000,
        'hidr_005' || 'hidr_007' => 750,
        _ => 250,
      };
      return {'type': 'hydration', 'target': target, 'unit': 'ml'};
    }

    if (habitId == 'ener_001') {
      return const {'type': 'timer', 'target': 600, 'unit': 'segundos'};
    }
    if (habitId == 'ener_005') {
      return const {'type': 'timer', 'target': 1800, 'unit': 'segundos'};
    }
    if (habitId == 'ener_002' || habitId == 'ener_003' ||
        habitId == 'ener_006') {
      return const {'type': 'timer', 'target': 300, 'unit': 'segundos'};
    }
    if (habitId.startsWith('ener_')) {
      return const {'type': 'counter', 'target': 1, 'unit': 'sesion'};
    }
    if (habitId == 'bien_001') {
      return const {'type': 'breathing', 'target': 180, 'unit': 'segundos'};
    }
    if (habitId == 'bien_002' || habitId == 'bien_004' ||
        habitId == 'bien_005') {
      return const {'type': 'timer', 'target': 600, 'unit': 'segundos'};
    }

    // Comer, reflexionar o descansar no pueden verificarse automáticamente
    // mediante un contador físico: el registro queda declarado.
    return const {'type': 'manual', 'target': 1, 'unit': 'vez'};
  }

  static String label(String habitId) {
    if (MentalHabitPolicy.isMental(habitId)) {
      return MentalHabitPolicy.labelFor(habitId);
    }
    return switch (forId(habitId)['type']) {
      'hydration' => 'Vaso de agua',
      'timer' => 'Temporizador',
      'breathing' => 'Respiración guiada',
      'counter' => 'Contador de sesiones',
      _ => 'Registro sencillo',
    };
  }
}
