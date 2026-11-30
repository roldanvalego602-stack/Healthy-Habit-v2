import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthy_habit/páginas/healthy_offline_companion_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('la modalidad local permite avanzar sin Firebase ni sesión',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const HealthyOfflineCompanionApp());
    await tester.pumpAndSettle();

    expect(find.text('Healthy Habit · modo local'), findsOneWidget);
    expect(find.textContaining('NO se'), findsOneWidget);
    expect(find.byKey(const ValueKey('companion-goal-0')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('companion-goal-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 de 5 realizados'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sudoku y niveles se ofrecen como actividades independientes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const HealthyOfflineCompanionApp());
    await tester.pumpAndSettle();
    final sudoku = find.byKey(const ValueKey('companion-sudoku'));
    await tester.ensureVisible(sudoku);
    await tester.pumpAndSettle();
    await tester.tap(sudoku);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mental-sudoku-board')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
