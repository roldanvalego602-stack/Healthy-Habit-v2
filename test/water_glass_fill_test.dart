import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/habitos/habit_interaction_card.dart';

void main() {
  testWidgets('el vaso anima el nivel real de mililitros registrados',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: WaterGlassFill(amountMl: 250, goalMl: 1000)),
    ));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const ValueKey('habit-water-fill-animation')),
        findsOneWidget);
    expect(find.text('250 / 1000 ml'), findsOneWidget);
    expect(find.text('25 %'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el indicador no desborda si se supera el objetivo',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: WaterGlassFill(amountMl: 1500, goalMl: 1000)),
    ));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('100 %'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
