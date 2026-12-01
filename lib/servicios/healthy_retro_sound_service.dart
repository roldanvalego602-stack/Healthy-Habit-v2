import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../tema/healthy_theme.dart';

/// Sonidos originales sintetizados en Android: sin voz humana ni audios
/// tomados de videojuegos. No altera datos, XP, saldos ni registros.
class HealthyRetroSoundService {
  HealthyRetroSoundService._();

  static const MethodChannel _channel =
      MethodChannel('healthy_habit/retro_sounds');

  // Orden para múltiples resultados de una misma operación confirmada.
  // Un solo efecto por operación evita superposiciones de XP, monedas y logros.
  static const Map<String, int> _prioridad = <String, int>{
    'level_up': 100,
    'achievement': 95,
    'streak_reward': 85,
    'habit': 80,
    'coins_gain': 75,
    'purchase': 70,
    'reward': 65,
    'error': 60,
    'habit_register': 50,
    'equip': 45,
    'tap': 10,
  };
  static final Set<String> _eventosReproducidos = <String>{};
  static final List<String> _ordenEventos = <String>[];

  /// Selecciona el efecto principal sin tocar audio ni economía.
  /// Útil también en las pruebas unitarias sin Android.
  static String? efectoPrincipal(Iterable<String> eventos) {
    String? principal;
    var prioridad = -1;
    for (final evento in eventos) {
      final nivel = _prioridad[evento];
      if (nivel != null && nivel > prioridad) {
        principal = evento;
        prioridad = nivel;
      }
    }
    return principal;
  }

  /// Un resultado de servidor produce como máximo un efecto. El ID opcional
  /// impide repetirlo al reconstruir widgets o recuperar una petición.
  /// Es una protección local de UX; no sustituye la idempotencia del backend.
  static Future<void> playConfirmed(
    Iterable<String> eventos, {String? eventId},
  ) async {
    final principal = efectoPrincipal(eventos);
    if (principal == null) return;
    if (eventId != null && eventId.isNotEmpty) {
      if (!_eventosReproducidos.add(eventId)) return;
      _ordenEventos.add(eventId);
      if (_ordenEventos.length > 256) {
        _eventosReproducidos.remove(_ordenEventos.removeAt(0));
      }
    }
    await play(principal);
  }

  static bool? _soundEnabled;
  static DateTime? _lastTap;

  /// Actualiza la preferencia sin esperar a que expire la caché de Firestore.
  static void setEnabled(bool value) {
    _soundEnabled = value;
    _readAt = DateTime.now();
  }
  static DateTime? _readAt;

  /// Reproduce una muestra directamente en Android y devuelve el diagnóstico.
  /// Solo se invoca por una acción explícita del usuario en Configuración.
  static Future<String> preview(String kind) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return 'La vista previa está disponible en Android.';
    }
    try {
      final result = await _channel.invokeMethod<String>(
        'preview', {'kind': HealthyAdaptive.isCosmos ? 'cosmos_$kind' : kind});
      return result ?? 'Android no devolvió un diagnóstico de audio.';
    } on MissingPluginException {
      return 'Canal de audio no disponible. Cierra y recompila la app.';
    } on PlatformException catch (error) {
      return 'Error Android: ${error.message ?? error.code}';
    } catch (error) {
      return 'No se pudo reproducir: $error';
    }
  }

  static Future<void> play(String kind) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (!const {
      'talk', 'purchase', 'reward', 'achievement', 'friend', 'tap',
      'guide', 'open', 'habit', 'equip', 'error', 'coins_gain',
      'level_up', 'habit_register', 'streak_reward',
    }.contains(kind)) {
      return;
    }
    // Evita acumulación de clics cuando alguien navega muy rápido.
    if (kind == 'tap') {
      final now = DateTime.now();
      if (_lastTap != null &&
          now.difference(_lastTap!) < const Duration(milliseconds: 85)) {
        return;
      }
      _lastTap = now;
    }
    try {
      // Caché corta: un tap no debe consultar Firestore por cada pulsación.
      final now = DateTime.now();
      if (_readAt == null ||
          now.difference(_readAt!) > const Duration(minutes: 3)) {
        _readAt = now;
        try {
          final user = FirebaseAuth.instance.currentUser;
          if (user != null) {
            final db = FirebaseFirestore.instanceFor(
              app: Firebase.app(), databaseId: 'default');
            final document = await db.collection('users').doc(user.uid).get();
            final settings = document.data()?['settings'];
            // Un «false» explícito desactiva el sonido. La ausencia
            // de preferencia conserva el comportamiento predeterminado.
            final disabled = settings is Map &&
                settings['sonidosApp'] == false;
            _soundEnabled = !disabled;
          } else {
            _soundEnabled = true;
          }
        } catch (_) {
          // Si no hay conexión, respetar la última preferencia conocida.
        }
      }
      if (_soundEnabled == false) return;
      final sound = HealthyAdaptive.isCosmos ? 'cosmos_$kind' : kind;
      await _channel.invokeMethod<void>('play', {'kind': sound});
    } on MissingPluginException {
      // Demo y pruebas de widgets sin Android: silencio intencional.
    } on PlatformException {
      // Nunca bloquear una acción real por un efecto ornamental.
    } catch (_) {
      // Desconexión o perfil no disponible: el sonido es opcional.
    }
  }
}
