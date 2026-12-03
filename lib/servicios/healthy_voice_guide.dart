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
  static const String _easyNavKey = 'hh_accessible_navigation_enabled';
  final ValueNotifier<bool> easyNavigation = ValueNotifier<bool>(false);

  Future<void> setEasyNavigation(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_easyNavKey, value)) {
      throw StateError('No se pudo conservar el modo de navegación.');
    }
    easyNavigation.value = value;
    if (enabled.value) {
      await speak(value
          ? 'Navegación asistida activada. Usa el botón Accesos '
            'para abrir opciones grandes de navegación.'
          : 'Navegación asistida desactivada.');
    }
  }

  final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);
  final FlutterTts _tts = FlutterTts();

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_settingKey) ?? false;
      easyNavigation.value = prefs.getBool(_easyNavKey) ?? false;
    } catch (_) {
      enabled.value = false;
      easyNavigation.value = false;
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
    final clean = text.trim().replaceAll(RegExp(r'\s+'), ' ');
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

  static const Map<String, String> _sectionHelp = {
    'inicio': 'Inicio. Consulta tu progreso, nivel, monedas y racha. '
        'Usa la navegación inferior para cambiar de sección.',
    'habitos': 'Hábitos. Revisa tus actividades, registra sesiones, '
        'organiza rutinas y consulta tus solicitudes pendientes. '
        'Los premios solo se acreditan tras confirmación del servidor.',
    'tienda': 'Tienda. Explora recompensas y ofertas, consulta '
        'los Habit Coins y toca un artículo para ver sus detalles.',
    'catalogo': 'Catálogo. Busca alimentos, bebidas y ejercicios. '
        'Selecciona entre dos y tres elementos y utiliza Comparar.',
    'perfil': 'Perfil. Consulta tus logros, amistades y preferencias '
        'de accesibilidad en Configuración.',
    'notificaciones': 'Notificaciones. Consulta avisos y administra '
        'los recordatorios locales que deseas recibir.',
  };

  /// Lector interno contextual, sin requerir que TalkBack esté activado.
  /// Se mantiene bajo control del usuario; no narra datos privados.
  Future<void> readSection(String section, {bool preview = false}) =>
      speak(_sectionHelp[section] ??
          'Explora esta pantalla de Healthy Habit.', preview: preview);

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {
      // La falta de motor TTS no debe bloquear la navegación.
    }
  }
}
