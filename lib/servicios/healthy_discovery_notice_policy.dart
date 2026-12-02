/// Avisos editoriales locales para el piloto; no afirman que existan
/// ofertas nuevas ni que un hábito haya sido cumplido.
class HealthyDiscoveryNotice {
  const HealthyDiscoveryNotice({
    required this.weekday,
    required this.slot,
    required this.hour,
    required this.minute,
    required this.title,
    required this.body,
    required this.setting,
  });
  final int weekday;
  final int slot;
  final int hour;
  final int minute;
  final String title;
  final String body;
  final String setting;
}

class HealthyDiscoveryNoticePolicy {
  const HealthyDiscoveryNoticePolicy._();

  /// Tres avisos editoriales como máximo; respetan preferencias y descanso.
  static List<HealthyDiscoveryNotice> plan(
      Map<String, dynamic> settings) {
    const morning = <(String, String, String)>[
      ('¿Has probado tus rutinas?', 'Agrupa hábitos y diseña una rutina personal en Healthy Habit.', 'recordatorioExploracion'),
      ('Mr. Healthy tiene ideas', 'Pregúntale cómo empezar un hábito o cómo funciona la app.', 'recordatorioAsistente'),
      ('Prueba algo pequeño hoy', 'Explora hábitos que se ajusten a tus intereses y dificultad.', 'recordatorioExploracion'),
    ];
    const afternoon = <(String, String, String)>[
      ('Una pausa también cuenta', 'Recuerda hidratarte y descansar cuando lo necesites.', 'recordatorioExploracion'),
      ('Aprende algo en un minuto', 'Compara fichas de alimentos y bebidas dentro del catálogo.', 'recordatorioCatalogo'),
      ('¿Cómo va tu día?', 'Consulta tus rutinas y descubre tu siguiente paso.', 'recordatorioExploracion'),
      ('Una idea de Mr. Healthy', 'Explora consejos breves en el asistente de Healthy Habit.', 'recordatorioAsistente'),
    ];
    const evening = <(String, String, String)>[
      ('Explora nuestro catálogo', 'Descubre información y curiosidades de los alimentos.', 'recordatorioCatalogo'),
      ('Una visita a la tienda', 'Consulta los artículos destacados y su disponibilidad actual.', 'recordatorioTienda'),
      ('¿Un secreto por descubrir?', 'Explora la app: algunas sorpresas se encuentran observando con atención.', 'recordatorioExploracion'),
    ];
    final result = <HealthyDiscoveryNotice>[];
    for (var day = 1; day <= 7; day++) {
      if (day == DateTime.sunday && settings['descansoSemanal'] == true) {
        continue;
      }
      final first = morning[(day - 1) % morning.length];
      final middle = afternoon[(day - 1) % afternoon.length];
      final second = evening[(day - 1) % evening.length];
      for (final (slot, hour, minute, entry) in [
        (0, 11, 0, first),
        (1, 15, 30, middle),
        (2, 18, 30, second),
      ]) {
        if (settings[entry.$3] == false) continue;
        result.add(HealthyDiscoveryNotice(
          weekday: day, slot: slot, hour: hour, minute: minute,
          title: entry.$1, body: entry.$2, setting: entry.$3,
        ));
      }
    }
    return result;
  }
}
