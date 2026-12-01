import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/tema/healthy_ufo_nudge.dart';

void main() {
  test('UFO recorre la pantalla con mayor sensibilidad y sin salir de ella', () {
    final p = HealthyUfoNudge.applyDrag(
      const Offset(50, 50), const Offset(10, -10),
      minX: 0, maxX: 100, minY: 0, maxY: 100,
    );
    expect(p.dx, greaterThan(60));
    expect(p.dy, lessThan(40));
    final capped = HealthyUfoNudge.applyDrag(
      const Offset(100, 0), const Offset(100, -100),
      minX: 0, maxX: 100, minY: 0, maxY: 100,
    );
    expect(capped, const Offset(100, 0));
  });
  test('un gesto pequeño desplaza el UFO más de dos veces el recorrido', () {
    final p = HealthyUfoNudge.applyDrag(
      const Offset(50, 50), const Offset(2, -3),
      minX: 0, maxX: 100, minY: 0, maxY: 100,
    );
    expect(p.dx, greaterThan(54));
    expect(p.dy, lessThan(44));
    expect(HealthyUfoNudge.dragSensitivity, greaterThan(2));
  });

  test('no repite sugerencias antes del periodo de espera', () {
    final now = DateTime(2026, 11, 28, 10);
    expect(HealthyUfoNudge.canSuggest(now, null), isTrue);
    expect(HealthyUfoNudge.canSuggest(now,
        now.subtract(const Duration(minutes: 5))), isFalse);
    expect(HealthyUfoNudge.canSuggest(now,
        now.subtract(const Duration(minutes: 46))), isTrue);
  });
}
