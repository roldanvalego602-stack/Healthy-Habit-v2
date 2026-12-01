import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:healthy_habit/páginas/home_section_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() => SharedPreferencesAsyncPlatform.instance = null);

  testWidgets('Inicio permite mostrar ranking y guardar las preferencias',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HomeSectionPreferences(
        userId: 'cuenta_1',
        builder: (context, visible, configure) => Column(
          children: [
            Text('Visible: ${visible.contains('ranking')}'),
            FilledButton(
              key: const ValueKey('test-open-settings'),
              onPressed: configure, child: const Text('Configurar')),
          ],
        ),
      )),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Visible: false'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('test-open-settings')));
    await tester.pumpAndSettle();
    // ListView solo construye las opciones visibles; Ranking puede estar
    // debajo del viewport del modal en pantallas pequeñas de prueba.
    final ranking = find.byKey(
      const ValueKey('home-section-toggle-ranking'));
    await tester.scrollUntilVisible(
      ranking, 160,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(ranking);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Visible: true'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
