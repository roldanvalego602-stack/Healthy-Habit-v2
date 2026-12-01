import 'dart:math' as math;
import 'package:flutter/widgets.dart';

class HealthyUfoNudge {
  const HealthyUfoNudge(this.title, this.message, this.destination);
  final String title;
  final String message;
  final String destination;

  static const nudges = <HealthyUfoNudge>[
    HealthyUfoNudge('¡Crea tu propia rutina!',
      'Organiza pequeñas actividades en una rutina personal.', 'rutinas'),
    HealthyUfoNudge('Un hábito para hoy',
      '¿Y si exploras un objetivo de tu nivel?', 'habitos'),
    HealthyUfoNudge('Conoce el catálogo',
      'Hay ideas de alimentos y datos que podrían interesarte.', 'catalogo'),
    HealthyUfoNudge('¿Qué sabe Mr. Healthy?',
      'Pregúntame por hábitos, alimentación o funciones de la app.', 'chatbot'),
    HealthyUfoNudge('¿Has visto la tienda?',
      'Descubre artículos y opciones para personalizar tu perfil.', 'tienda'),
    HealthyUfoNudge('Hay secretos...',
      'Explora el catálogo y la tienda con atención. Podrías hallar pistas.', 'catalogo'),
  ];

  /// Evita avisos incesantes al navegar entre pantallas o sesiones.
  static const cooldown = Duration(minutes: 45);
  // Más recorrido por cada píxel del dedo, con límites de pantalla.
  static const dragSensitivity = 2.35;

  static bool canSuggest(DateTime now, DateTime? last) =>
      last == null || now.difference(last) >= cooldown;

  static Offset applyDrag(Offset position, Offset delta,
      {required double minX, required double maxX,
       required double minY, required double maxY}) =>
      Offset(
        math.max(minX, math.min(maxX,
            position.dx + delta.dx * dragSensitivity)),
        math.max(minY, math.min(maxY,
            position.dy + delta.dy * dragSensitivity)),
      );
}
