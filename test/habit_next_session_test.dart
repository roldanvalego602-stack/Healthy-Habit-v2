import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/servicios/habit_next_session.dart';

void main() {
  test('cupo diario UTC abre al día siguiente y respeta medianoche', () {
    final result = HabitNextSession.period(
      now: DateTime.utc(2026, 12, 2, 19, 30),
      frequency: 'daily',
      zone: 'UTC',
    );
    expect(result.key, 'day_2026-12-02');
    expect(result.next.toUtc(), DateTime.utc(2026, 12, 3));
  });

  test('el contador semanal abre el lunes siguiente en la zona del intento', () {
    final result = HabitNextSession.period(
      now: DateTime.utc(2026, 12, 2, 19),
      frequency: 'weekly',
      zone: 'America/Monterrey',
    );
    expect(result.key, 'week_2026-11-30');
    expect(result.next.toUtc(), DateTime.utc(2026, 12, 7, 6));
  });

  test('el horario de invierno y verano no se confunde con 24 horas fijas', () {
    final result = HabitNextSession.period(
      now: DateTime.utc(2026, 3, 8, 6, 30),
      frequency: 'daily',
      zone: 'America/New_York',
    );
    expect(result.key, 'day_2026-03-08');
    // Comienza el 9 de marzo a las 00:00 EDT.
    expect(result.next.toUtc(), DateTime.utc(2026, 3, 9, 4));
  });

  test('se descartan frecuencias fuera del calendario oficial', () {
    expect(() => HabitNextSession.period(
      now: DateTime.utc(2026, 12, 2),
      frequency: 'hourly',
      zone: 'UTC',
    ), throwsArgumentError);
  });
}
