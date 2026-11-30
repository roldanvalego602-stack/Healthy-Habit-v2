import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:healthy_habit/páginas/healthy_offline_companion_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // La portada utiliza SharedPreferencesAsync, mientras que los juegos
  // usan SharedPreferences.getInstance() (API clásica). Ambas deben tener
  // almacenamiento simulado, o Sudoku permanece esperando la partida local
  // y el CircularProgressIndicator impide que pumpAndSettle termine.
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() => SharedPreferencesAsyncPlatform.instance = null);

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
    // Reabrir la app demuestra que el cambio persistió en el almacén
    // asíncrono, y no solamente en el estado temporal del widget.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const HealthyOfflineCompanionApp());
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
    // ListView construye elementos conforme aparecen. ensureVisible falla
    // si el elemento todavía no está materializado fuera del viewport.
    await tester.scrollUntilVisible(
      sudoku,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(sudoku);
    await tester.pumpAndSettle();
    expect(find.text('Sudoku diario'), findsOneWidget);
    expect(find.byKey(const ValueKey('mental-sudoku-grid')),
        findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Sopa de letras abre sin dejar una carga permanente',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const HealthyOfflineCompanionApp());
    await tester.pumpAndSettle();

    final sopa = find.byKey(const ValueKey('companion-word-search'));
    await tester.scrollUntilVisible(
      sopa,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(sopa);
    await tester.pumpAndSettle();

    expect(find.text('Sopa de letras diaria'), findsOneWidget);
    expect(find.byKey(const ValueKey('mental-wordsearch-grid')),
        findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

}
