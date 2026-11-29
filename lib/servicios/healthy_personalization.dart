import '../páginas/habitos/modelo/habit.dart';

/// Las preferencias solo ordenan sugerencias: nunca cambian los requisitos,
/// recompensas o dificultad oficial de un hábito.
class HealthyPersonalization {
  const HealthyPersonalization._();

  static const categories = <String>[
    'Alimentación', 'Hidratación', 'Energía', 'Bienestar',
  ];
  static const difficulties = <String>['Fácil', 'Moderado', 'Difícil'];

  static String normalizeDifficulty(String? value) {
    switch (value) {
      case 'Fácil':
      case 'Sencillo':
        return 'Sencillo';
      case 'Difícil':
        return 'Difícil';
      default:
        return 'Moderado';
    }
  }

  static Set<String> interests(Map<String, dynamic> settings) {
    final raw = settings['categoriasInteres'];
    if (raw is! List) return const <String>{};
    return raw.whereType<String>().where(categories.contains).toSet();
  }

  static int preferenceScore(
    Habit habit, {
    required Set<String> interests,
    required String difficulty,
  }) {
    final preferred = normalizeDifficulty(difficulty);
    final difference = (difficulties.indexOf(
      preferred == 'Sencillo' ? 'Fácil' : preferred,
    ) - difficulties.indexOf(
      habit.difficulty == 'Sencillo' ? 'Fácil' : habit.difficulty,
    )).abs();
    return (interests.contains(habit.category) ? 220 : 0) +
        (difference == 0 ? 170 : difference == 1 ? 35 : 0);
  }
}
