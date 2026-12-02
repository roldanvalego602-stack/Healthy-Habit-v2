import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/habitos/catalogo.dart';
import 'package:healthy_habit/páginas/habitos/habit_default_tool_policy.dart';
import 'package:healthy_habit/páginas/habitos/mental_habit_policy.dart';

void main() {
  test('el catálogo exige fotografía a los doce hábitos difíciles', () {
    const categories = ['alim', 'hidr', 'ener', 'bien'];
    for (final prefix in categories) {
      for (var number = 1; number <= 9; number++) {
        final habitId = '${prefix}_00$number';
        expect(HabitDefaultToolPolicy.requiresPhoto(habitId),
            number >= 7, reason: habitId);
      }
    }
    expect(HabitDefaultToolPolicy.requiresPhoto('ment_001'), isFalse);
    expect(HabitDefaultToolPolicy.requiresPhoto('ment_002'), isFalse);
    expect(HabitDefaultToolPolicy.requiresPhoto('desconocido'), isFalse);
  });


  test('los 38 hábitos tienen una herramienta predeterminada válida', () {
    expect(habitCatalog.length, 38);
    const types = {
      'manual', 'counter', 'hydration', 'timer', 'breathing',
    };
    for (final habit in habitCatalog) {
      final id = habit['id'] as String;
      final config = HabitDefaultToolPolicy.forId(id);
      expect(types.contains(config['type']), isTrue, reason: id);
      expect(config['target'], isA<int>(), reason: id);
      expect((config['target'] as int), inInclusiveRange(1, 86400),
          reason: id);
      expect(config['unit'], isA<String>(), reason: id);
      expect((config['unit'] as String).isNotEmpty, isTrue, reason: id);
    }
  });

  test('hidratación se mide en mililitros, no en sesiones arbitrarias', () {
    final tool = HabitDefaultToolPolicy.forId('hidr_004');
    expect(tool, {'type': 'hydration', 'target': 2000, 'unit': 'ml'});
    expect(HabitDefaultToolPolicy.forId('hidr_001')['unit'], 'ml');
  });

  test('Sudoku y sopa tienen un juego fijo sin cambiar de herramienta', () {
    expect(MentalHabitPolicy.isMental('ment_001'), isTrue);
    expect(MentalHabitPolicy.isMental('ment_002'), isTrue);
    expect(HabitDefaultToolPolicy.label('ment_001'), 'Sudoku diario');
    expect(HabitDefaultToolPolicy.label('ment_002'),
        'Sopa de letras diaria');
    expect(HabitDefaultToolPolicy.forId('ment_001'), {
      'type': 'manual', 'target': 1, 'unit': 'vez',
    });
  });
}
