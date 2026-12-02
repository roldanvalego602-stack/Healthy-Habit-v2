import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/guia/guide_screen_routes.dart';
import 'package:healthy_habit/guia/guide_step.dart';
import 'package:healthy_habit/guia/guide_target.dart';
import 'package:healthy_habit/guia/healthy_guide_overlay.dart';

void main() {
  test('cuatro pantallas tienen recorridos completos y objetivos distintos', () {
    for (final section in HealthyGuideScreenRoutes.supported) {
      final steps = HealthyGuideScreenRoutes.forSection(section);
      expect(steps.length, 4, reason: section);
      expect(steps.every((s) => s.targetKey != null), isTrue,
          reason: section);
      expect(steps.map((s) => s.targetKey).toSet().length, steps.length,
          reason: section);
      expect(steps.every((s) =>
          s.title.isNotEmpty && s.description.isNotEmpty), isTrue,
          reason: section);
      for (var i = 0; i < steps.length; i++) {
        expect(steps[i].targetKey,
            HealthyGuideTargets.forSectionStep(section, i));
      }
    }
    expect(HealthyGuideScreenRoutes.forSection('inexistente'), isEmpty);
  });

  test('Inicio adaptativo describe solo bloques visibles y sus datos', () {
    HealthyGuideScreenRoutes.updateHome(
      visible: {'coins', 'mission', 'stats'},
      level: 7,
      xp: 1250,
      coins: 180,
      streak: 4,
      completed: 2,
      total: 3,
      hasMission: true,
    );
    final first = HealthyGuideScreenRoutes.forSection('inicio');
    expect(first.any((step) => step.title == 'Habit Coins' &&
        step.description.contains('180')), isTrue);
    expect(first.any((step) => step.title == 'Nivel y experiencia'), isFalse);
    expect(first.any((step) => step.title == 'Estadísticas rápidas' &&
        step.description.contains('4 días')), isTrue);
    expect(first.any((step) => step.title == 'Tu misión del día'), isTrue);

    HealthyGuideScreenRoutes.updateHome(
      visible: {'level', 'ranking'},
      level: 8,
      xp: 2000,
      coins: 100,
      streak: 0,
      completed: 0,
      total: 1,
      hasMission: false,
    );
    final updated = HealthyGuideScreenRoutes.forSection('inicio');
    expect(updated.any((step) => step.title == 'Habit Coins'), isFalse);
    expect(updated.any((step) => step.title == 'Nivel y experiencia' &&
        step.description.contains('nivel 8')), isTrue);
    expect(updated.any((step) => step.title == 'Ranking'), isTrue);
    expect(updated.any((step) => step.title == 'Tu misión del día'), isFalse);
  });

  test('no se capturan datos privados ni elementos de compra', () {
    final profile = HealthyGuideScreenRoutes.forSection('perfil');
    expect(profile.every((step) => !step.extract), isTrue);
    final store = HealthyGuideScreenRoutes.forSection('tienda');
    expect(store.where((step) => step.extract).length, 1);
    expect(store[1].extract, isTrue);
    expect(store[2].extract, isFalse);
    expect(store[3].extract, isFalse);
  });

  testWidgets('recorrido completo con objetivos no montados sigue navegable',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: Text('Pantalla cargando'))),
    ));
    final context = tester.element(find.byType(Scaffold));
    final done = HealthyGuideOverlay.show(context,
      sectionTitle: 'Catálogo',
      steps: HealthyGuideScreenRoutes.forSection('catalogo'),
    );
    await tester.pump();
    expect(find.text('Secciones del catálogo'), findsOneWidget);
    expect(find.textContaining('no esté visible'), findsOneWidget);
    for (final title in [
      'Busca información',
      'Filtra por etiquetas',
      'Orden y presentación',
    ]) {
      await tester.tap(find.text('Siguiente'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(title), findsOneWidget);
    }
    await tester.tap(find.text('Finalizar'));
    await tester.pump();
    await done;
    expect(find.text('Secciones del catálogo'), findsNothing);
  });

  testWidgets('el overlay se puede cerrar en una pantalla compacta',
      (tester) async {
    tester.view.physicalSize = const Size(340, 470);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: Text('Pantalla compacta'))),
    ));
    final context = tester.element(find.byType(Scaffold));
    final done = HealthyGuideOverlay.show(context,
      sectionTitle: 'Perfil',
      steps: HealthyGuideScreenRoutes.forSection('perfil'));
    await tester.pump();
    // La prueba debe fallar si algún RenderFlex produce overflow.
    expect(tester.takeException(), isNull);
    final button = find.byTooltip('Cerrar guía');
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(470));
    await tester.tap(button);
    await tester.pump();
    await done;
    expect(find.text('Tu identidad en Healthy Habit'), findsNothing);
  });

  testWidgets('objetivo montado se reconoce sin ejecutar su acción',
      (tester) async {
    final target = HealthyGuideTargets.catalogSearch;
    var presses = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: Center(child: ElevatedButton(
        key: target,
        onPressed: () => presses++,
        child: const Text('Control real'),
      )),
    )));
    final context = tester.element(find.byType(Scaffold));
    final done = HealthyGuideOverlay.show(context, steps: [
      HealthySpotlightStep(
        title: 'Búsqueda guiada', description: 'Solo explicación.',
        icon: Icons.search, targetKey: target),
    ]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Búsqueda guiada'), findsOneWidget);
    expect(presses, 0);
    await tester.tap(find.text('Finalizar'));
    await tester.pump();
    await done;
    expect(presses, 0);
  });
}
