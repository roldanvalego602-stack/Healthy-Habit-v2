import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/tema/healthy_celebration.dart';

void main() {
  testWidgets('aviso beta muestra mensaje animado sin ejecutar acciones',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) => TextButton(
          onPressed: () => HealthyNotice.beta(context,
            feature: 'Invitaciones a desafíos',
            detail: 'No se aplican las restricciones todavía.'),
          child: const Text('Probar aviso'),
        )),
      ),
    ));
    await tester.tap(find.text('Probar aviso'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('No disponible en la fase Beta'), findsOneWidget);
    expect(find.byKey(const ValueKey('healthy-beta-unavailable-notice')),
        findsOneWidget);
    expect(find.textContaining('Invitaciones a desafíos'), findsOneWidget);
  });
}
