import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/servicios/healthy_retro_sound_service.dart';

void main() {
  test('prioriza subida de nivel frente a monedas y registro', () {
    expect(
      HealthyRetroSoundService.efectoPrincipal(
        const ['coins_gain', 'habit_register', 'level_up'],
      ),
      'level_up',
    );
  });

  test('prioriza un logro frente a un hábito completado', () {
    expect(
      HealthyRetroSoundService.efectoPrincipal(
        const ['tap', 'habit', 'achievement'],
      ),
      'achievement',
    );
  });

  test('la recompensa de racha se oye antes que las monedas', () {
    expect(
      HealthyRetroSoundService.efectoPrincipal(
        const ['coins_gain', 'streak_reward'],
      ),
      'streak_reward',
    );
  });

  test('registrar no equivale a completar un hábito', () {
    expect(
      HealthyRetroSoundService.efectoPrincipal(
        const ['habit_register'],
      ),
      'habit_register',
    );
    expect(
      HealthyRetroSoundService.efectoPrincipal(
        const ['habit_register', 'habit'],
      ),
      'habit',
    );
  });

  test('las entradas desconocidas no generan sonido', () {
    expect(HealthyRetroSoundService.efectoPrincipal(
      const ['premiar_monedas', 'desconocido']), isNull);
    expect(HealthyRetroSoundService.efectoPrincipal(const []), isNull);
  });
}
