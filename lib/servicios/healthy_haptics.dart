import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Retroalimentación háptica opcional, sin permisos especiales.
/// Respeta el interruptor de vibración de Configuración.
class HealthyHaptics {
  HealthyHaptics._();
  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
  static const _key = 'hh_vibracion_local';

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_key) ?? true;
    } catch (_) {
      enabled.value = true;
    }
  }

  static Future<void> setEnabled(bool value) async {
    final previous = enabled.value;
    enabled.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(_key, value)) {
        throw StateError('No se pudo guardar la vibración.');
      }
    } catch (_) {
      enabled.value = previous;
      rethrow;
    }
  }

  static Future<void> selection() async {
    if (!enabled.value) return;
    try { await HapticFeedback.selectionClick(); } catch (_) {}
  }

  static Future<void> success() async {
    if (!enabled.value) return;
    try { await HapticFeedback.mediumImpact(); } catch (_) {}
  }

  static Future<void> warning() async {
    if (!enabled.value) return;
    try { await HapticFeedback.heavyImpact(); } catch (_) {}
  }
}
