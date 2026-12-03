import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/tema/healthy_context_help_card.dart';
import 'package:healthy_habit/páginas/tienda/healthy_mascot_live.dart';

void main() {
  testWidgets('tarjeta contextual abre la ayuda sin controles flotantes',
      (tester) async {
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HealthyContextHelpCard(
        title: '¿Tienes dudas?',
        message: 'Pregunta a Mr. Healthy.',
        onOpen: () => opened++,
      )),
    ));
    expect(find.text('¿Tienes dudas?'), findsOneWidget);
    expect(find.byType(HealthyMascotLive), findsOneWidget);
    expect(find.byKey(const ValueKey('mr-healthy-context-card')),
      findsOneWidget);
    await tester.tap(find.text('¿Tienes dudas?'));
    expect(opened, 1);
  });
  testWidgets('tarjeta compacta mantiene mascota y acceso sin ocupar la lista',
      (tester) async {
    var opened = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HealthyContextHelpCard(
        compact: true,
        title: '¿Dudas? Pregúntale a Mr. Healthy',
        message: 'Ayuda del catálogo',
        onOpen: () => opened = true,
      )),
    ));
    expect(find.byKey(const ValueKey('mr-healthy-context-card-compact')),
      findsOneWidget);
    expect(find.byType(HealthyMascotLive), findsOneWidget);
    expect(find.text('Ayuda del catálogo'), findsNothing);
    await tester.tap(find.byKey(
      const ValueKey('mr-healthy-context-card-compact')));
    expect(opened, isTrue);
  });

}
