import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../lib/páginas/tienda/season_pass_preview_screen.dart';
import '../../lib/tema/healthy_motion.dart';

void main() {
  testWidgets('el pase ficticio muestra recompensas sin cobrar',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      home: SeasonPassPreviewScreen(),
    ));
    expect(find.text('Cultiva tu leyenda'), findsOneWidget);
    expect(find.textContaining('precio ficticio'), findsOneWidget);

    final premiumButton = find.byKey(
      const ValueKey('season-demo-premium'));
    await tester.ensureVisible(premiumButton);
    await tester.pumpAndSettle();
    // La tarjeta puede quedar al borde inferior del viewport de prueba.
    await tester.drag(find.byType(ListView).first,
      const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(premiumButton);
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('al cambiar de carril se visualizan premios exclusivos',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: SeasonPassPreviewScreen(),
    ));
    expect(find.text('Ruta gratuita'), findsWidgets);
    await tester.tap(find.text('Ruta premium').first);
    await tester.pumpAndSettle();
    expect(find.text('Aura exclusiva'), findsOneWidget);
    expect(find.byKey(const ValueKey('season-reward-1-premium')),
      findsOneWidget);
  });
  testWidgets('el fondo ambiental se estabiliza sin bucles perpetuos',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: HealthyAmbientBackdrop()),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('jardín secreto es solo visual y requiere explorar',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      home: SeasonPassPreviewScreen(),
    ));
    for (var i = 0; i < 7; i++) {
      await tester.tap(find.text('Cultiva tu leyenda'));
      await tester.pump();
    }
    expect(find.textContaining('jardín secreto te saluda'), findsOneWidget);
  });

}
