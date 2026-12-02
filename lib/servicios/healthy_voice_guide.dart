import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lectura guiada de Healthy Habit, independiente de activar TalkBack.
/// Usa el motor TTS instalado en Android; sin una voz TTS disponible no
/// es posible sintetizar cualquier texto dinámico sin un modelo integrado.
class HealthyVoiceGuide {
  HealthyVoiceGuide._();
  static final HealthyVoiceGuide instance = HealthyVoiceGuide._();

  static const String _settingKey = 'hh_voice_guide_enabled';
  final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);
  final FlutterTts _tts = FlutterTts();

  Future<void> load() async {
    try {
      enabled.value =
          (await SharedPreferences.getInstance()).getBool(_settingKey) ?? false;
    } catch (_) {
      enabled.value = false;
    }
  }

  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_settingKey, value)) {
      throw StateError('No se pudo conservar el ajuste de lectura.');
    }
    enabled.value = value;
    if (!value) await stop();
  }

  Future<void> speak(String text, {bool preview = false}) async {
    if (!preview && !enabled.value) return;
    final clean = text.trim().replaceAll(RegExp(r'\\s+'), ' ');
    if (clean.isEmpty) return;
    try {
      await _tts.stop();
      await _tts.setLanguage('es-MX');
      await _tts.setSpeechRate(0.46);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.speak(clean.length > 550 ? clean.substring(0, 550) : clean);
    } catch (error) {
      debugPrint('No se pudo sintetizar la lectura: $error');
      if (preview) rethrow;
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {
      // La falta de motor TTS no debe bloquear la navegación.
    }
  }
}
