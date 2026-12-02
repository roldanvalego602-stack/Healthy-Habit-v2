import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/habitos/healthy_local_vision_panel.dart';

void main() {
  testWidgets('seleccionar una foto no inicia automáticamente ML Kit',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: HealthyLocalVisionPanel(
          image: Uint8List.fromList([1, 2, 3]),
          habitTitle: 'Comer frutas y verduras',
          category: 'Frutas y verduras',
        ),
      )),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('healthy-local-vision-analyze')),
        findsOneWidget);
    // El motor nativo no debe ejecutarse en tests, web ni escritorio.
    expect(find.byKey(const ValueKey('healthy-local-vision-verdict')),
        findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hábito difícil indica que debe realizarse el análisis',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: HealthyLocalVisionPanel(
          image: Uint8List.fromList([1, 2, 3]),
          requiredForRegistration: true,
          habitTitle: 'Menú semanal saludable',
          category: 'Alimentación',
        ),
      )),
    ));
    await tester.pump();
    expect(find.textContaining('requiere ejecutar el reconocimiento'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('registro habilita análisis local sin exigir subir evidencia',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: HealthyLocalVisionPanel(
          image: Uint8List.fromList([1, 2, 3]),
          analyzeOnSelection: true,
          habitTitle: 'Comer frutas y verduras',
          category: 'Frutas y verduras',
        ),
      )),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('healthy-local-vision-panel')),
        findsOneWidget);
    // Los dispositivos sin soporte de ML Kit no deben bloquear el registro.
    expect(tester.takeException(), isNull);
  });
}
