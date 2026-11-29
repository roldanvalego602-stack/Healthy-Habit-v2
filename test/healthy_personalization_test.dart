import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/habitos/modelo/habit.dart';
import 'package:healthy_habit/páginas/habitos/habit_recommendation_service.dart';
import 'package:healthy_habit/servicios/healthy_personalization.dart';

Habit sample(String id, String category, String difficulty) => Habit(
  id: id, title: id, category: category, difficulty: difficulty,
  subtitle: '', xp: 10, target: 1,
);

void main() {
  test('Fácil equivale a Sencillo y no modifica el catálogo', () {
    expect(HealthyPersonalization.normalizeDifficulty('Fácil'), 'Sencillo');
    expect(HealthyPersonalization.normalizeDifficulty('Difícil'), 'Difícil');
    expect(HealthyPersonalization.interests({'categoriasInteres': [
      'Hidratación', 'Desconocida',
    ]}), {'Hidratación'});
  });

  test('las categorías y la dificultad cambian realmente la recomendación', () {
    final habits = [
      sample('a', 'Alimentación', 'Difícil'),
      sample('b', 'Hidratación', 'Sencillo'),
      sample('c', 'Hidratación', 'Moderado'),
    ];
    final service = HabitRecommendationService();
    final ranked = service.rank(
      candidates: habits, history: const [],
      activeCategories: const {}, isUnlocked: (_) => true,
      preferredCategories: {'Hidratación'}, preferredDifficulty: 'Fácil',
    );
    expect(ranked.first.id, 'b');
    final hard = service.rank(
      candidates: habits, history: const [],
      activeCategories: const {}, isUnlocked: (_) => true,
      preferredCategories: {'Alimentación'}, preferredDifficulty: 'Difícil',
    );
    expect(hard.first.id, 'a');
    expect(habits.first.difficulty, 'Difícil');
  });
}
