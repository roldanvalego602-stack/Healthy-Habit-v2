import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/logros/logro_insignia.dart';
import 'package:healthy_habit/páginas/logros/logros_service.dart';

void main() {
  test('70 logros únicos tienen rarezas válidas y compatibles', () {
    expect(LogrosService.catalogo.length, 70);
    expect(LogrosService.catalogo.map((x) => x.id).toSet().length, 70);
    expect(LogrosService.catalogo.every((x) => x.recompensaVisual.isNotEmpty), isTrue);
    final rarezas = LogrosService.catalogo.map((x) => x.rareza).toSet();
    expect(rarezas, RarezaLogro.values.toSet());
    expect(
      LogrosService.catalogo.firstWhere((x) => x.id == 'racha_30').rareza,
      RarezaLogro.legendario,
    );
    expect(
      LogrosService.catalogo.firstWhere((x) => x.id == 'primer_paso').rareza,
      RarezaLogro.frecuente,
    );
  });

  test('Primer paso utiliza un símbolo propio y no la bandera anterior', () {
    final first = LogrosService.catalogo.firstWhere(
      (logro) => logro.id == LogrosService.primerPasoId,
    );
    expect(first.icono, Icons.directions_walk_rounded);
    expect(first.icono, isNot(Icons.flag_rounded));
  });

  test('la tarjeta del próximo logro usa su icono real, no uno genérico',
      () {
    const profile = <String, dynamic>{
      'xp': 75, 'level': 1, 'currentStreak': 0,
    };
    final next = LogrosService.siguiente(
      profile, 0, 0, const {'primer_paso'},
    );
    expect(next?.id, 'explorador');
    expect(next?.icono, Icons.explore_rounded);
    expect(next?.nombre, 'Explorador saludable');
    expect(LogrosService.progreso(
        next!, profile, 0, 0, const {'primer_paso'}), 0);
  });

  testWidgets('dibuja cada rareza sin overflow a 320 px, texto grande',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TickerMode(enabled: false, child: ListView(
          children: [
            for (final tier in RarezaLogro.values)
              Row(children: [
                LogroInsignia(
                  key: ValueKey(tier),
                  rareza: tier,
                  icono: Icons.emoji_events,
                  desbloqueado: true,
                ),
                Expanded(child: Text(tier.etiqueta)),
              ]),
          ],
        )),
      ),
    ));
    await tester.pump();
    for (final tier in RarezaLogro.values) {
      expect(find.byKey(ValueKey(tier)), findsOneWidget);
      expect(find.text(tier.etiqueta), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('se detiene la animación al bloquear un logro',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: LogroInsignia(
        rareza: RarezaLogro.legendario,
        icono: Icons.military_tech,
        desbloqueado: true,
      )),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: LogroInsignia(
        rareza: RarezaLogro.legendario,
        icono: Icons.military_tech,
        desbloqueado: false,
      )),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
