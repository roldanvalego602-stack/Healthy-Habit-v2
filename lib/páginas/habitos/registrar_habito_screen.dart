import '../niveles/levels_system.dart';
import '../estadisticas/daily_streak_screen.dart';
import '../estadisticas/daily_streak_reward_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:typed_data';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../servicios/healthy_retro_sound_service.dart';
import '../../tema/healthy_magic_guide.dart';
import 'package:image_picker/image_picker.dart';
import '../../tema/healthy_theme.dart';
import '../tienda/healthy_mascot_live.dart';
import '../../tema/healthy_celebration.dart';
import '../../tema/cosmos_interaction_fx.dart';
import 'temporary_evidence_service.dart';
import 'healthy_vision_preview_panel.dart';
import 'healthy_local_vision_panel.dart';
import '../../servicios/healthy_vision_debug_service.dart';
import '../../servicios/official_habit_emulator_service.dart';
import '../../servicios/beta_habit_gateway.dart';
import '../../servicios/beta_evidence_service.dart';
import '../../servicios/beta_evidence_vision_service.dart';
import '../../servicios/habit_evidence_image_preparer.dart';
import '../../servicios/operaciones_habitos_pendientes.dart';
import '../../servicios/healthy_reminders_service.dart';
import 'habit_interaction_card.dart';
import 'mental_habit_policy.dart';
import '../mente/mental_sudoku_screen.dart';
import '../mente/mental_word_search_screen.dart';
import 'dart:async';

class RegistrarHabitoScreen extends StatefulWidget {
  final String? habitId;
  final String? attemptId;
  final String? habitTitle;
  final String? category;
  final int? currentProgress;
  final int? goal;
  const RegistrarHabitoScreen({
    super.key,
    this.habitId,
    this.attemptId,
    this.habitTitle,
    this.category,
    this.currentProgress,
    this.goal,
  });
  @override
  State<RegistrarHabitoScreen> createState() => _RegistrarHabitoScreenState();
}

class _RegistrarHabitoScreenState extends State<RegistrarHabitoScreen> {
  late final FirebaseFirestore _db;
  final TextEditingController _notaController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  bool _eligiendoImagen = false;
  bool _mentalReady = false;
  bool _mentalRegisteredToday = false;
  bool _mentalRefreshing = false;
  Timer? _midnightRefresh;
  bool get _mentalHabit => MentalHabitPolicy.isMental(widget.habitId);
  XFile? _imagenSeleccionada;
  Uint8List? _bytesImagen;
  bool _guardando = false;
  bool _cloudVisionConsent = false;
  bool _modoPasos = false;
  bool _extrasOpen = false;
  int _pasoRegistro = 0;
  bool _cargando = true;
  bool _subiendoImagen = false;
  String _interactionType = 'manual';
  int _interactionTarget = 1;
  String _interactionUnit = 'vez';
  bool _interactionComplete = true;
  int _interactionValue = 0;
  String? _error;
  String _nombreHabito = 'Tomar 6 vasos de agua';
  String _categoria = 'Hidratación';
  int _progreso = 0;
  int _meta = 6;
  DocumentReference<Map<String, dynamic>>? _habitoRef;
  DocumentReference<Map<String, dynamic>>? _attemptRef;
  DocumentReference<Map<String, dynamic>> get _userDoc {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return _db.collection('users').doc(uid);
  }

  CollectionReference<Map<String, dynamic>> get _habitos {
    return _userDoc.collection('user_habits');
  }

  bool get _metaCompletada => _meta > 0 && _progreso >= _meta;
  bool get _puedeGuardar =>
      !_guardando && !_cargando && !_metaCompletada &&
      _interactionComplete && (!_mentalHabit ||
          (_mentalReady && !_mentalRegisteredToday));
  @override
  void initState() {
    super.initState();
    _db = FirebaseFirestore.instanceFor(
      app: Firebase.app(),
      databaseId: 'default',
    );
    _nombreHabito = widget.habitTitle ?? _nombreHabito;
    _categoria = widget.category ?? _categoria;
    _progreso = widget.currentProgress ?? 0;
    _meta = widget.goal ?? 6;
    _cargarHabito();
    TemporaryEvidenceService.cleanExpiredForCurrentUser().then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('No se pudieron limpiar evidencias vencidas: $error');
      },
    );
  }

  @override
  void dispose() {
    _midnightRefresh?.cancel();
    _notaController.dispose();
    super.dispose();
  }

  int _leerEntero(dynamic value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  Future<void> _refreshMentalState() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final id = widget.habitId;
    if (uid == null || id == null || !MentalHabitPolicy.isMental(id)) return;
    try {
      final finished = await MentalHabitPolicy.completedToday(id);
      final registered = await MentalHabitPolicy.registeredToday(uid, id);
      if (!mounted) return;
      setState(() {
        _mentalReady = finished;
        _mentalRegisteredToday = registered;
        _interactionComplete = finished && !registered;
        _interactionType = 'manual';
        _interactionValue = 0;
      });
      _midnightRefresh?.cancel();
      final delay = MentalHabitPolicy.nextLocalMidnight
          .difference(DateTime.now());
      _midnightRefresh = Timer(delay + const Duration(seconds: 1), () {
        if (mounted) _refreshMentalState();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mentalReady = false;
        _interactionComplete = false;
        _error = 'No se pudo comprobar el desafío diario local.';
      });
    }
  }

  Future<void> _openMentalChallenge() async {
    if (!_mentalHabit || _guardando || _mentalRegisteredToday ||
        _mentalRefreshing) return;
    setState(() => _mentalRefreshing = true);
    try {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => widget.habitId == MentalHabitPolicy.sudokuHabitId
            ? const MentalSudokuScreen()
            : const MentalWordSearchScreen(),
      ));
      if (mounted) await _refreshMentalState();
    } finally {
      if (mounted) setState(() => _mentalRefreshing = false);
    }
  }

  Widget _mentalChallengeCard() {
    final id = widget.habitId!;
    return Card(
      key: const ValueKey('habit-required-mental-game'),
      color: HealthyAdaptive.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(id == MentalHabitPolicy.sudokuHabitId
                ? Icons.grid_on_rounded : Icons.abc_rounded,
              color: HealthyAdaptive.accent, size: 28),
            const SizedBox(width: 9),
            Expanded(child: Text(MentalHabitPolicy.labelFor(id),
              style: const TextStyle(fontWeight: FontWeight.w900))),
          ]),
          const SizedBox(height: 9),
          Text(_mentalRegisteredToday
              ? 'Sesión registrada hoy. Disponible nuevamente '
                  'después de las 00:00 del siguiente día.'
              : _mentalReady
                  ? 'Desafío resuelto. Puedes registrar la sesión.'
                  : 'Resuelve el desafío antes de registrar la sesión. '
                    'Esta herramienta es fija y no puede cambiarse.'),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const ValueKey('habit-open-mental-game'),
            onPressed: _guardando || _mentalRegisteredToday
                ? null : _openMentalChallenge,
            icon: const Icon(Icons.play_circle_outline_rounded),
            label: Text(_mentalReady
                ? 'Ver desafío resuelto'
                : 'Resolver ${MentalHabitPolicy.labelFor(id)}'),
          ),
          const SizedBox(height: 6),
          const Text('El juego valida la solución localmente. '
              'El servidor limita a una sesión diaria y autoriza XP.',
            style: TextStyle(fontSize: 11)),
        ]),
      ),
    );
  }

  Future<void> _cargarHabito() async {
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) {
      if (mounted) {
        setState(() {
          _cargando = false;
          _error = 'Inicia sesión para registrar un hábito.';
        });
      }
      return;
    }
    try {
      if (widget.habitId == null ||
          widget.habitId!.isEmpty ||
          widget.attemptId == null ||
          widget.attemptId!.isEmpty) {
        throw Exception(
          'No se recibió el identificador del hábito y su intento.',
        );
      }
      final habitoRef = _habitos.doc(widget.habitId);
      final attemptRef = habitoRef.collection('attempts').doc(widget.attemptId);
      final resultados = await Future.wait([habitoRef.get(), attemptRef.get()]);
      final habitoSnapshot =
          resultados[0];
      final attemptSnapshot =
          resultados[1];
      if (!habitoSnapshot.exists) {
        throw Exception('No se encontró el hábito seleccionado.');
      }
      if (!attemptSnapshot.exists) {
        throw Exception('No se encontró el intento del hábito.');
      }
      final datosHabito = habitoSnapshot.data()!;
      final datosAttempt = attemptSnapshot.data()!;
      final estado = (datosAttempt['status'] ?? '').toString();
      if (estado != 'inProgress') {
        throw Exception(
          'Este intento ya no está activo y no admite registros.',
        );
      }
      _habitoRef = habitoRef;
      _attemptRef = attemptRef;
      _nombreHabito =
          (datosHabito['title'] ??
                  datosHabito['name'] ??
                  datosHabito['nombre'] ??
                  _nombreHabito)
              .toString();
      _categoria =
          (datosHabito['category'] ?? datosHabito['categoria'] ?? _categoria)
              .toString();
      _progreso = _leerEntero(datosAttempt['progress'], _progreso);
      // El objetivo interactivo es por sesión; no altera la meta del intento.
      final rawInteraction = datosHabito['interaction'];
      final interaction =
          rawInteraction is Map ? rawInteraction : <String, dynamic>{};
      final configuredType = (interaction['type'] ?? '').toString();
      final text = '$_nombreHabito $_categoria'.toLowerCase();
      final fallbackType =
          text.contains('agua') || text.contains('vaso')
              ? 'counter'
              : text.contains('caminar') ||
                  text.contains('correr') ||
                  text.contains('ejercicio')
              ? 'stopwatch'
              : 'manual';
      final type = configuredType.isEmpty ? fallbackType : configuredType;
      _interactionType =
          const {'counter', 'stopwatch', 'timer', 'steps', 'hydration', 'breathing', 'pomodoro'}.contains(type) ? type : 'manual';
      _interactionTarget = _leerEntero(
        interaction['target'],
        _interactionType == 'counter' ? 1 : 60,
      ).clamp(1, 86400);
      _interactionUnit =
          (interaction['unit'] ??
                  (_interactionType == 'counter' ? 'vaso' : 'segundos'))
              .toString();
      _interactionComplete = _interactionType == 'manual';
      // Preferencia no económica: cambia la herramienta de medición,
      // nunca la meta oficial ni el XP. Se aísla por usuario y hábito.
      final prefKey = 'hh_habit_tool_v1_${FirebaseAuth.instance.currentUser!.uid}_'
          '${widget.habitId}';
      final saved = await SharedPreferencesAsync().getString(prefKey);
      if (saved != null) {
        try {
          final decoded = jsonDecode(saved);
          if (decoded is Map &&
              const {'manual', 'counter', 'stopwatch', 'timer', 'steps',
                'breathing', 'pomodoro', 'hydration'}.contains(decoded['type']) &&
              decoded['target'] is int &&
              (decoded['target'] as int) >= 1 &&
              (decoded['target'] as int) <= 86400 &&
              decoded['unit'] is String &&
              (decoded['unit'] as String).isNotEmpty &&
              (decoded['unit'] as String).length <= 40) {
            _interactionType = decoded['type'] as String;
            _interactionTarget = decoded['target'] as int;
            _interactionUnit = decoded['unit'] as String;
            _interactionComplete = _interactionType == 'manual';
          }
        } catch (_) {
          // Una preferencia dañada no altera el intento oficial.
        }
      }
      if (_mentalHabit) {
        _interactionType = 'manual';
        _interactionTarget = 1;
        _interactionUnit = 'vez';
        _interactionComplete = false;
        await _refreshMentalState();
      }
      _meta = _leerEntero(datosAttempt['target'], widget.goal ?? 6);
      if (_meta < 1) _meta = 1;
      if (mounted) {
        setState(() {
          _cargando = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _cargando = false;
          _error = 'No se pudo cargar el hábito: $e';
        });
      }
    }
  }

  Future<void> _seleccionarImagen(ImageSource origen) async {
    if (_guardando || _cargando || _eligiendoImagen) return;
    setState(() => _eligiendoImagen = true);
    try {
      final imagen = await _imagePicker.pickImage(
        source: origen,
        imageQuality: 35,
        maxWidth: 640,
        maxHeight: 640,
      );
      if (!mounted || imagen == null) return;
      if (await imagen.length() >
          HabitEvidenceImagePreparer.maxInputBytes) {
        throw const FormatException(
          'La fotografía es demasiado grande. Elige otra de hasta 12 MB.');
      }
      final bytes = await imagen.readAsBytes();
      if (!mounted) return;
      // La compresión y el giro se ejecutan fuera del hilo principal.
      // Evita congelar la pantalla o agotar memoria al decodificar JPEG.
      final prepared = (await prepareHabitEvidenceOffMain(bytes)).bytes;
      if (!mounted) return;
      setState(() {
        _imagenSeleccionada = imagen;
        _bytesImagen = prepared;
        _cloudVisionConsent = false;
        _error = null;
      });
    } on FormatException catch (error) {
      _mostrarMensaje(error.message);
    } catch (error) {
      _mostrarMensaje('No se pudo abrir o preparar la fotografía. '
        'Prueba otra imagen y comprueba los permisos.');
    } finally {
      if (mounted) setState(() => _eligiendoImagen = false);
    }
  }

  Future<void> _editTool() async {
    if (_mentalHabit || _guardando || _metaCompletada) return;
    const types = <String, String>{
      'manual': 'Registro tradicional',
      'counter': 'Contador',
      'stopwatch': 'Cronómetro',
      'timer': 'Temporizador',
      'steps': 'Podómetro',
      'breathing': 'Respiración guiada',
      'pomodoro': 'Pomodoro',
      'hydration': 'Hidratación',
    };
    const timed = {'stopwatch', 'timer', 'breathing', 'pomodoro'};
    var type = _interactionType;
    var target = _interactionTarget;
    var unit = _interactionUnit;
    final controller = TextEditingController(text:
        (timed.contains(type) ? (target / 60).ceil() : target).toString());
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Editar herramienta de registro'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Herramienta', border: OutlineInputBorder()),
                items: types.entries.map((entry) => DropdownMenuItem(
                  value: entry.key, child: Text(entry.value))).toList(),
                onChanged: (value) {
                  if (value == null) return;
                  update(() {
                    type = value;
                    target = value == 'hydration' ? 2000 :
                        value == 'steps' ? 1000 :
                        value == 'counter' ? 6 : 600;
                    unit = value == 'hydration' ? 'ml' :
                        value == 'steps' ? 'pasos' :
                        timed.contains(value) ? 'segundos' : 'unidades';
                    controller.text = (timed.contains(value)
                        ? (target / 60).ceil() : target).toString();
                  });
                },
              ),
              if (type != 'manual') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: timed.contains(type)
                        ? 'Meta por sesión (minutos)' : 'Meta por sesión',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
              if (type == 'counter') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: const {'vasos','pasos','repeticiones','unidades'}
                      .contains(unit) ? unit : 'unidades',
                  decoration: const InputDecoration(labelText: 'Unidad'),
                  items: const [
                    DropdownMenuItem(value: 'vasos', child: Text('Vasos')),
                    DropdownMenuItem(value: 'pasos', child: Text('Pasos')),
                    DropdownMenuItem(value: 'repeticiones',
                        child: Text('Repeticiones')),
                    DropdownMenuItem(value: 'unidades',
                        child: Text('Unidades')),
                  ],
                  onChanged: (v) { if (v != null) update(() => unit = v); },
                ),
              ],
              const SizedBox(height: 8),
              const Text('Cambiar la herramienta no modifica el objetivo '
                  'oficial ni las recompensas.',
                  style: TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final n = int.tryParse(controller.text.trim());
                final maximum = timed.contains(type) ? 1440 : 10000;
                if (type != 'manual' &&
                    (n == null || n < 1 || n > maximum)) {
                  return;
                }
                Navigator.pop(dialogContext, {
                  'type': type,
                  'target': type == 'manual' ? 1 :
                      timed.contains(type) ? n! * 60 : n!,
                  'unit': type == 'manual' ? 'vez' : unit,
                });
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final key = 'hh_habit_tool_v1_${uid}_'
        '${widget.habitId}';
    try {
      await SharedPreferencesAsync().setString(key, jsonEncode(result));
      if (!mounted) return;
      setState(() {
        _interactionType = result['type'] as String;
        _interactionTarget = result['target'] as int;
        _interactionUnit = result['unit'] as String;
        _interactionValue = 0;
        _interactionComplete = _interactionType == 'manual';
      });
    } catch (_) {
      _mostrarMensaje('No se pudo guardar la configuración.');
    }
  }

  void _quitarImagen() {
    if (_guardando) return;
    setState(() {
      _imagenSeleccionada = null;
      _bytesImagen = null;
    });
  }

  // Fecha civil local, independiente de los cambios de horario de verano.
  String _fechaLocal(DateTime fecha) =>
      '${fecha.year.toString().padLeft(4, '0')}-'
      '${fecha.month.toString().padLeft(2, '0')}-'
      '${fecha.day.toString().padLeft(2, '0')}';

  int? _diasEntreFechas(String anterior, String actual) {
    final a = DateTime.tryParse(anterior);
    final b = DateTime.tryParse(actual);
    if (a == null || b == null) return null;
    final diaA = DateTime.utc(a.year, a.month, a.day);
    final diaB = DateTime.utc(b.year, b.month, b.day);
    return diaB.difference(diaA).inDays;
  }

  Future<void> _guardarRegistro() async {
    if (!_puedeGuardar) return;
    final usuario = FirebaseAuth.instance.currentUser;
    if (usuario == null) {
      _mostrarMensaje('Debes iniciar sesión para guardar el registro.');
      return;
    }
    final habitoRef = _habitoRef;
    final attemptRef = _attemptRef;
    if (habitoRef == null || attemptRef == null) {
      _mostrarMensaje('No se pudo identificar el intento del hábito.');
      return;
    }
    if (_mentalHabit) {
      await _refreshMentalState();
      if (!mounted) return;
      if (!_mentalReady || _mentalRegisteredToday) {
        _mostrarMensaje(_mentalRegisteredToday
            ? 'Ya registraste este desafío hoy. Reintenta mañana.'
            : 'Resuelve el juego diario antes de guardar.');
        return;
      }
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      // La foto opcional no concede XP adicional ni verifica el hábito.
      // Solo funciona en el proyecto aislado demo-healthy-habit.
      if (OfficialHabitEmulatorService.enabled || BetaHabitGateway.enabled) {
        if (!const {'manual', 'counter', 'hydration', 'timer', 'stopwatch',
              'breathing', 'pomodoro', 'steps'}
                .contains(_interactionType)) {
          throw StateError('Tipo de interacción no admitido en el piloto.');
        }
        // La sesión guiada o cronometrada es una declaración del cliente;
        // no acredita tiempo físicamente verificado. El backend
        // valida el formato y los periodos, nunca concede XP extra por
        // la cantidad informada.
        final Map<String, dynamic>? interaction =
            _mentalHabit
                ? <String, dynamic>{'type': 'counter', 'value': 1,
                    'target': 1, 'unit': 'sesion'}
                : _interactionType == 'manual' ? null : {
              'type': _interactionType,
              'value': _interactionValue,
              'target': _interactionTarget,
              'unit': _interactionType == 'steps'
                  ? 'pasos' : _interactionUnit,
            };
        const service = OfficialHabitEmulatorService();
        Uint8List? photoBytes = _bytesImagen;
        // La foto puede examinarse localmente aun con el backend desactivado.
        // Nunca se ignora una evidencia sin consentimiento expreso.
        if (BetaHabitGateway.enabled && photoBytes != null &&
            !BetaEvidenceService.enabled) {
          final withoutPhoto = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Fotografía solo analizada localmente'),
              content: const Text('La asociación de imágenes aún no está '
                'habilitada en esta beta. Puedes continuar con un registro '
                'declarado, pero la foto NO se guardará ni se verificará. '
                '¿Registrar el hábito sin adjuntar la fotografía?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Conservar fotografía'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Registrar sin foto'),
                ),
              ],
            ),
          );
          if (!mounted || withoutPhoto != true) return;
          photoBytes = null;
        }
        if (mounted) {
          setState(() => _subiendoImagen = photoBytes != null);
        }
        final response = BetaHabitGateway.enabled
            ? await const PendingBetaHabitOperations().execute(
                action: 'registrar',
                habitId: habitoRef.id,
                attemptId: attemptRef.id,
                note: _notaController.text.trim(),
                interaction: interaction,
                withEvidence: photoBytes != null,
                withVisionConsent:
                    photoBytes != null && _cloudVisionConsent,
                evidenceBytes: photoBytes,
              )
            : photoBytes == null
                ? await const PendingOfficialHabitOperations().register(
                    habitoRef.id, attemptRef.id,
                    note: _notaController.text.trim(),
                    interaction: interaction,
                  )
                : await const PendingOfficialHabitOperations()
                    .registerWithEvidence(
                    habitoRef.id, attemptRef.id,
                    imageBytes: photoBytes,
                    note: _notaController.text.trim(),
                    interaction: interaction,
                  );
        if (!mounted) return;
        String visualSummary = '';
        if (response['evidenceAttached'] == true &&
            _cloudVisionConsent && BetaEvidenceVisionService.enabled) {
          try {
            final assessment = await const BetaEvidenceVisionService().analyze(
              habitId: habitoRef.id,
              attemptId: attemptRef.id,
              operationId: response['evidenceOperationId'] as String,
            );
            if (!mounted) return;
            visualSummary = assessment['status'] == 'visual_match_only'
                ? ' · Objeto esperado reconocido (no prueba consumo)'
                : assessment['status'] == 'unsupported_habit'
                    ? ' · Hábito no verificable por foto'
                    : ' · Foto sin coincidencia suficiente';
          } catch (_) {
            // El registro confirmado conserva su recompensa normal.
            visualSummary = ' · Análisis opcional no disponible';
          }
        }
        if (!mounted) return;
        if (_mentalHabit) {
          try {
            await MentalHabitPolicy.markConfirmed(
              usuario.uid, widget.habitId!);
            if (mounted) setState(() => _mentalRegisteredToday = true);
          } catch (_) {
            // Nunca deshacer una confirmación del servidor por falla local.
          }
        }
        final xp = _leerEntero(response['xpAwarded'], 0);
        final coins = _leerEntero(response['coinsAwarded'], 0);
        final progress = _leerEntero(response['progress'], 0);
        final target = _leerEntero(response['target'], _meta);
        final completed = response['completed'] == true;
        if (OfficialHabitEmulatorService.enabled &&
            response['dailyStreakNew'] == true) {
          final dayCount = _leerEntero(response['dailyStreakCount'], 1);
          final bonus = _leerEntero(response['dailyStreakReward'], 2);
          final day = response['dailyStreakDay']?.toString() ?? '';
          final action = await showDialog<StreakRewardAction>(
            context: context,
            barrierDismissible: false,
            builder: (_) => DailyStreakRewardDialog(
              streak: dayCount,
              coins: bonus,
              xp: xp,
              onClaim: () => service.claimDailyStreakReward(day: day),
            ),
          );
          if (!mounted) return;
          if (action == StreakRewardAction.showHistory) {
            await Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const DailyStreakScreen(),
              ),
            );
            if (!mounted) return;
          } else if (action == StreakRewardAction.claimed ||
              action == StreakRewardAction.alreadyClaimed) {
            HealthyCelebration.show(
              context,
              title: action == StreakRewardAction.claimed
                  ? '¡Premio diario recogido!'
                  : 'Este premio ya se había recogido',
              subtitle: action == StreakRewardAction.claimed
                  ? '+$bonus Habit Coins por tu racha.'
                  : 'Puedes consultar tu historial de racha.',
              icon: Icons.redeem_rounded,
              effect: CosmosEffect.streak,
            );
          }
        } else {
          HealthyCelebration.show(
            context,
            title: completed ? '¡Hábito completado!' : '¡Registro guardado!',
            subtitle: '+$xp XP'
                '${coins > 0 ? ' · +$coins Habit Coins' : ''}'
                ' · $progress/$target registros'
                "${response['evidenceAttached'] == true ? ' · Foto recibida y vinculada' : ''}"
                '$visualSummary'
                "${photoBytes != null && response['evidenceAttached'] != true ? ' · No se confirmó la imagen' : ''}",
            icon: completed
                ? Icons.emoji_events_rounded : Icons.check_circle_rounded,
            effect: completed ? CosmosEffect.habit : CosmosEffect.reward,
          );
        }
        HealthyRetroSoundService.play(completed ? 'habit' : 'tap');
        // Registro oficial confirmado: cancelar avisos obsoletos.
        await HealthyRemindersService.instance.refreshForCurrentUser();
        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }
      final usuarioRef = _userDoc;
      // Los registros pertenecen al intento, no directamente
      // al documento principal del hábito.
      final registroRef = attemptRef.collection('logs').doc();
      final nota = _notaController.text.trim();
      if (!_interactionComplete) {
        throw Exception('Completa la actividad interactiva.');
      }
      final interactionType = _interactionType;
      final interactionValue = _interactionValue;
      final interactionUnit = _interactionUnit;
      final uid = usuario.uid;
      final bytesEvidencia = _bytesImagen;
      final tieneEvidenciaReal =
          _imagenSeleccionada != null && bytesEvidencia != null;
      if (tieneEvidenciaReal &&
          bytesEvidencia.lengthInBytes >
              TemporaryEvidenceService.maxImageBytes) {
        throw Exception('La fotografía supera el límite de 250 KB.');
      }
      // No se concede XP por subir una fotografía no verificada.
      // La vía normal no conserva imágenes Base64 en Firestore.
      const xpGanado = 10;

      final resultado = await _db.runTransaction((transaction) async {
        final attemptSnapshot = await transaction.get(attemptRef);
        final usuarioSnapshot = await transaction.get(usuarioRef);
        if (!attemptSnapshot.exists) {
          throw Exception('El intento ya no existe.');
        }
        final datosAttempt = attemptSnapshot.data()!;
        final datosUsuario = usuarioSnapshot.data() ?? <String, dynamic>{};
        // Comprobar el estado dentro de la transacción
        // evita guardar registros en intentos cancelados
        // o completados.
        final estado = (datosAttempt['status'] ?? '').toString();
        if (estado != 'inProgress') {
          throw Exception('El intento ya no está activo.');
        }
        final progresoActual = _leerEntero(datosAttempt['progress'], 0);
        final metaActual = _leerEntero(datosAttempt['target'], _meta);
        final metaSegura = metaActual < 1 ? 1 : metaActual;
        if (progresoActual >= metaSegura) {
          throw Exception('La meta de este hábito ya fue completada.');
        }
        // La racha se actualiza una sola vez por fecha local, dentro
        // de la misma transacción que crea el registro.
        final fechaHoy = _fechaLocal(DateTime.now().toLocal());
        final ultimaFecha = (datosUsuario['lastStreakDate'] ?? '').toString();
        final diferencia = _diasEntreFechas(ultimaFecha, fechaHoy);
        final rachaAnterior = _leerEntero(datosUsuario['currentStreak'], 0);
        final recordAnterior = _leerEntero(datosUsuario['longestStreak'], 0);
        final nuevaRacha =
            diferencia == 0
                ? (rachaAnterior > 0 ? rachaAnterior : 1)
                : diferencia == 1
                ? rachaAnterior + 1
                : 1;
        final nuevoRecord =
            nuevaRacha > recordAnterior ? nuevaRacha : recordAnterior;

        // HEALTHY_HABIT_LEVEL_REWARDS_V2
        final xpActual =
            _leerEntero(
              datosUsuario['xp'] ?? datosUsuario['currentXp'],
              0,
            ).clamp(0, 1000000000).toInt();

        final xpNuevo = xpActual + xpGanado;
        final nivelAnterior = LevelSystem.fromXp(xpActual).number;
        final nivelNuevo = LevelSystem.fromXp(xpNuevo).number;

        const recompensas = <int, int>{
          2: 25,
          3: 25,
          4: 25,
          5: 50,
          6: 50,
          7: 50,
          8: 50,
          9: 75,
          10: 75,
          11: 75,
          12: 75,
          13: 100,
          14: 100,
          15: 100,
          16: 100,
          17: 150,
          18: 150,
          19: 150,
          20: 300,
        };

        final reclamados = <int>{
          for (final valor
              in (datosUsuario['claimedLevelRewards'] is List
                  ? datosUsuario['claimedLevelRewards'] as List
                  : <dynamic>[]))
            if (_leerEntero(valor, 0) >= 2) _leerEntero(valor, 0),
        };

        var monedasGanadas = 0;

        for (var numero = nivelAnterior + 1; numero <= nivelNuevo; numero++) {
          if (reclamados.add(numero)) {
            monedasGanadas += recompensas[numero] ?? 0;
          }
        }

        final monedasActuales = _leerEntero(datosUsuario['habitCoins'], 0);

        final monedasNuevas = monedasActuales + monedasGanadas;

        final xpHabito = _leerEntero(datosAttempt['xpEarned'], 0);
        final nuevoProgreso = progresoActual + 1;
        final completado = nuevoProgreso >= metaSegura;
        final datosActualizacion = <String, dynamic>{
          'progress': nuevoProgreso,
          'target': metaSegura,
          'xpEarned': xpHabito + xpGanado,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (completado) {
          datosActualizacion['status'] = 'completed';
          datosActualizacion['completedAt'] = FieldValue.serverTimestamp();
        }
        transaction.update(attemptRef, datosActualizacion);
        transaction.set(habitoRef, {
          'latestAttemptId': attemptRef.id,
          'latestProgress': nuevoProgreso,
          'latestTarget': metaSegura,
          'latestStatus': completado ? 'completed' : 'inProgress',
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        transaction.set(usuarioRef, {
          'xp': xpNuevo,
          'currentXp': xpNuevo,
          'level': nivelNuevo,
          'habitCoins': monedasNuevas,
          'claimedLevelRewards': reclamados.toList()..sort(),
          'currentStreak': nuevaRacha,
          'streakDays': nuevaRacha,
          'longestStreak': nuevoRecord,
          'lastStreakDate': fechaHoy,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        // Ningún archivo se escribe a Firestore desde el cliente normal.
        transaction.set(registroRef, {
          'habitId': habitoRef.id,
          'attemptId': attemptRef.id,
          'habitTitle': _nombreHabito,
          'category': _categoria,
          'note': nota,
          'interactionType': interactionType,
          'interactionValue': interactionValue,
          'interactionUnit': interactionUnit,
          'hasEvidence': false,
          'imageUrl': null,
          'evidenceId': null,
          'evidenceExpiresAt': null,
          'xpEarned': xpGanado,
          'progressAfter': nuevoProgreso,
          'goal': metaSegura,
          'completed': completado,
          'createdAt': FieldValue.serverTimestamp(),
          'userId': uid,
        });
        // Solo devolvemos el resultado cuando Firestore confirma la transacción.
        // No conceder recompensas desde la interfaz ni dentro de callbacks visuales.
        return (
          completado: completado,
          rachaAnterior: rachaAnterior,
          nuevaRacha: nuevaRacha,
          nivelAnterior: nivelAnterior,
          nivelNuevo: nivelNuevo,
          xpGanado: xpGanado,
          monedasGanadas: monedasGanadas,
          progresoNuevo: nuevoProgreso,
          meta: metaSegura,
        );
      });
      if (!mounted) return;
      // Estas cifras provienen exclusivamente de una transacción confirmada.
      // El banner es informativo: nunca concede XP ni Habit Coins.
      final resumenRecompensa = [
        '+${resultado.xpGanado} XP',
        if (resultado.monedasGanadas > 0)
          '+${resultado.monedasGanadas} Habit Coins',
        '${resultado.progresoNuevo}/${resultado.meta} registros',
      ].join(' · ');
      if (resultado.nivelNuevo > resultado.nivelAnterior) {
        HealthyCelebration.show(
          context,
          title: '¡Subiste al nivel ${resultado.nivelNuevo}!',
          subtitle: resumenRecompensa,
          icon: Icons.workspace_premium_rounded,
          effect: CosmosEffect.level,
        );
      } else if (resultado.completado) {
        HealthyCelebration.show(
          context,
          title: '¡Hábito completado!',
          subtitle: resumenRecompensa,
          icon: Icons.emoji_events_rounded,
          effect: CosmosEffect.habit,
        );
      } else if (resultado.nuevaRacha > resultado.rachaAnterior) {
        HealthyCelebration.show(
          context,
          title: '¡${resultado.nuevaRacha} días de racha!',
          subtitle: resumenRecompensa,
          icon: Icons.local_fire_department_rounded,
          effect: CosmosEffect.streak,
        );
      } else {
        HealthyCelebration.show(
          context,
          title: '¡Registro guardado!',
          subtitle: resumenRecompensa,
          icon: Icons.check_circle_rounded,
          effect: CosmosEffect.reward,
        );
      }
      HealthyRetroSoundService.play(
        resultado.nivelNuevo > resultado.nivelAnterior
            ? 'achievement'
            : resultado.completado ? 'habit'
            : resultado.nuevaRacha > resultado.rachaAnterior
                ? 'reward' : 'tap');
      // Registro habitual confirmado en Firestore: reconstruir la agenda.
      await HealthyRemindersService.instance.refreshForCurrentUser();
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (BetaHabitGateway.enabled) {
        // El diario beta guarda el ID de operación antes de llamar a Functions.
        // Solo mostrar una solicitud local si existe realmente en disco.
        // Una solicitud NO equivale a XP, monedas o evidencia confirmados.
        try {
          final pending = await const PendingBetaHabitOperations()
              .listarPendientes();
          final held = pending.any((item) =>
              item.action == 'registrar' &&
              item.habitId == habitoRef.id &&
              item.attemptId == attemptRef.id);
          if (mounted && held) {
            setState(() {
              _error = 'Registro conservado solo como solicitud pendiente. '
                  'No se ha confirmado el hábito ni se acreditaron XP '
                  'o Habit Coins. Cuando vuelvas a tener conexión, '
                  'abre Hábitos y pulsa Recuperar. Si adjuntaste una foto, '
                  'podrías tener que seleccionarla nuevamente.';
            });
            _mostrarMensaje('Solicitud local sin confirmar. '
                'Recupérala en Hábitos cuando tengas conexión.');
            return;
          }
        } catch (_) {
          // Si el diario no puede leerse, nunca afirmar que se guardó.
        }
      }
      if (mounted) {
        setState(() {
          _error = 'No se pudo confirmar ni asegurar el registro local. '
              'Verifica tu conexión y los permisos de la cuenta.';
        });
        _mostrarMensaje('No se pudo guardar el registro: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _guardando = false;
          _subiendoImagen = false;
        });
      }
    }
  }

  void _mostrarMensaje(String mensaje) {
    if (!mounted) return;
    HealthyNotice.show(context, mensaje,
      error: mensaje.toLowerCase().contains('error') ||
          mensaje.toLowerCase().contains('no se pudo') ||
          mensaje.toLowerCase().contains('no está habilitada') ||
          mensaje.toLowerCase().contains('sin confirmar') ||
          mensaje.toLowerCase().contains('pendiente'));
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return Scaffold(
        backgroundColor: HealthyAdaptive.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: HealthyAdaptive.text),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      // La guía permanece accesible sin tapar textos o resultados visuales.
      backgroundColor: HealthyAdaptive.background,
      appBar: AppBar(
        actions: [
          IconButton(
            key: const ValueKey('registro-guia'),
            tooltip: 'Guía del registro',
            icon: const Icon(Icons.radar_rounded),
            onPressed: _guardando
                ? null : () => HealthyMagicGuide.open(context, 'registro'),
          ),
        ],
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: HealthyAdaptive.text),
          onPressed: _guardando ? null : () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Registrar Hábito',
              style: TextStyle(
                color: HealthyAdaptive.text,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
            Text(
              'Registra tu avance de hoy.',
              style: TextStyle(
                color: HealthyAdaptive.muted,
                fontSize: 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTarjetaHabito(),
            const SizedBox(height: 18),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false,
                    icon: Icon(Icons.view_agenda_outlined),
                    label: Text('Rápido')),
                ButtonSegment(value: true,
                    icon: Icon(Icons.route_outlined),
                    label: Text('Guiado')),
              ],
              selected: {_modoPasos},
              onSelectionChanged: _guardando ? null : (values) => setState(() {
                _modoPasos = values.first;
                _pasoRegistro = 0;
                if (!_modoPasos && (_bytesImagen != null ||
                    _notaController.text.trim().isNotEmpty)) {
                  _extrasOpen = true;
                }
              }),
            ),
            const SizedBox(height: 14),
            if (_modoPasos) ...[
              Text('Paso ${_pasoRegistro + 1} de 3: '
                '${['Actividad y evidencia', 'Nota personal', 'Confirmación'][_pasoRegistro]}',
                style: TextStyle(fontWeight: FontWeight.w800,
                    color: HealthyAdaptive.text)),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: (_pasoRegistro + 1) / 3),
              const SizedBox(height: 16),
            ],
            if (!_modoPasos) ...[
              Material(
                color: HealthyAdaptive.surface,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _guardando
                      ? null : () => setState(() => _extrasOpen = !_extrasOpen),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Icon(Icons.tune_rounded,
                        color: HealthyAdaptive.accent, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_extrasOpen
                          ? 'Ocultar opciones adicionales'
                          : 'Foto y nota (opcionales)',
                        style: TextStyle(color: HealthyAdaptive.text,
                          fontWeight: FontWeight.w800))),
                      Icon(_extrasOpen ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                        color: HealthyAdaptive.muted),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (!_modoPasos || _pasoRegistro == 0) ...[
            Row(children: [
              Expanded(child: Text('Herramienta de registro',
                style: TextStyle(fontWeight: FontWeight.w800,
                  color: HealthyAdaptive.text))),
              if (!_mentalHabit) TextButton.icon(
                key: const ValueKey('edit-habit-tool'),
                onPressed: _guardando ? null : _editTool,
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Cambiar'),
              ),
            ]),
            const SizedBox(height: 8),
            if (_mentalHabit) ...[
              _mentalChallengeCard(),
              const SizedBox(height: 16),
            ],
            if (!_mentalHabit && _interactionType != 'manual') ...[
              HabitInteractionCard(
                type: _interactionType,
                target: _interactionTarget,
                unit: _interactionUnit,
                enabled: !_guardando && !_metaCompletada,
                initialValue: _interactionValue,
                onChanged: (complete, value) {
                  if (!mounted) return;
                  setState(() {
                    _interactionComplete = complete;
                    _interactionValue = value;
                  });
                },
              ),
              const SizedBox(height: 24),
            ],
            if (_modoPasos || _extrasOpen) ...[
            _buildTituloSeccion('Fotografía', 'Opcional'),
            const SizedBox(height: 12),
            _buildFotografia(),
            const SizedBox(height: 8),
            Text(
              'Puedes adjuntar una fotografía para respaldar el registro. '
              'Adjuntarla NO verifica automáticamente que se realizó '
              'la actividad. La imagen se elimina tras 24 horas al '
              'ejecutar la limpieza.',
              style: TextStyle(fontSize: 12, color: HealthyAdaptive.muted),
            ),
            const SizedBox(height: 16),
            ],
            const SizedBox(height: 14),
            ],
            if ((_modoPasos && _pasoRegistro == 1) ||
                (!_modoPasos && _extrasOpen)) ...[
            _buildTituloSeccion('Añadir una nota', 'Opcional'),
            const SizedBox(height: 12),
            TextField(
              controller: _notaController,
              enabled: !_guardando,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Ej. Terminé mi botella durante el almuerzo.',
                hintStyle: TextStyle(
                  color: HealthyAdaptive.muted,
                  fontSize: 14,
                ),
                filled: true,
                fillColor: HealthyAdaptive.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: HealthyAdaptive.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: HealthyAdaptive.border),
                ),
              ),
            ),
            const SizedBox(height: 24),
            ],
            if (_modoPasos) ...[
              Row(children: [
                OutlinedButton.icon(
                  onPressed: _guardando || _pasoRegistro == 0
                      ? null : () => setState(() => _pasoRegistro--),
                  icon: const Icon(Icons.chevron_left_rounded),
                  label: const Text('Anterior'),
                ),
                const Spacer(),
                if (_pasoRegistro < 2)
                  FilledButton.icon(
                    onPressed: _guardando ? null :
                        () => setState(() => _pasoRegistro++),
                    icon: const Icon(Icons.chevron_right_rounded),
                    label: const Text('Siguiente'),
                  ),
              ]),
              const SizedBox(height: 16),
            ],
            if (!_modoPasos || _pasoRegistro == 2) ...[
            if (_modoPasos && !_interactionComplete) ...[
              Card(
                color: HealthyAdaptive.surface,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Falta completar la actividad',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      const Text('Regresa al primer paso para finalizar '
                        'el contador o temporizador. Lo que ya registraste '
                        'se conserva.'),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        key: const ValueKey('registro-volver-actividad'),
                        onPressed: () => setState(() => _pasoRegistro = 0),
                        icon: const Icon(Icons.arrow_back_rounded),
                        label: const Text('Volver a la actividad'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              'Resumen del registro',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: HealthyAdaptive.text,
              ),
            ),
            const SizedBox(height: 12),
            _buildTarjetasXP(),
            const SizedBox(height: 24),
            _buildPrivacidad(),
            if (_modoPasos || _extrasOpen) ...[
              const SizedBox(height: 14),
              _buildMrHealthy(),
            ],
            const SizedBox(height: 20),
            if (_error != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (_metaCompletada) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HealthyAdaptive.mint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '¡Meta completada! Este intento ya no admite '
                  'más registros.',
                  style: TextStyle(
                    color: HealthyAdaptive.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _puedeGuardar ? _guardarRegistro : null,
                icon:
                    _guardando
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Icon(Icons.check_circle_outline, size: 20),
                label: Text(
                  _guardando
                      ? (_subiendoImagen
                          ? 'Vinculando fotografía...'
                          : 'Guardando...')
                      : _metaCompletada
                      ? 'Meta completada'
                      : 'Guardar registro',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: HealthyAdaptive.accent,
                  foregroundColor: const Color(0xFF10392F),
                  disabledBackgroundColor: HealthyAdaptive.accent
                      .withValues(alpha: 0.6),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              height: 52,
              child: TextButton(
                onPressed: _guardando ? null : () => Navigator.pop(context),
                child: Text(
                  'Cancelar',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: HealthyAdaptive.accent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTarjetaHabito() {
    final progresoVisual =
        _meta > 0 ? (_progreso / _meta).clamp(0.0, 1.0).toDouble() : 0.0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HealthyAdaptive.water,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  _nombreHabito.toLowerCase().contains('agua')
                      ? Icons.water_drop_outlined
                      : Icons.check_circle_outline,
                  color: HealthyAdaptive.waterInk,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nombreHabito,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: HealthyAdaptive.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_categoria · Misión diaria',
                      style: TextStyle(
                        fontSize: 13,
                        color: HealthyAdaptive.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progresoVisual,
                    minHeight: 6,
                    backgroundColor: HealthyAdaptive.border,
                    valueColor: AlwaysStoppedAnimation(
                      HealthyAdaptive.waterInk,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$_progreso / $_meta',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: HealthyAdaptive.waterInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Al guardar, el progreso avanzará una unidad.',
              style: TextStyle(fontSize: 12, color: HealthyAdaptive.muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTituloSeccion(String titulo, String subtitulo) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          titulo,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: HealthyAdaptive.text,
          ),
        ),
        Text(
          subtitulo,
          style: TextStyle(fontSize: 13, color: HealthyAdaptive.muted),
        ),
      ],
    );
  }

  Widget _buildFotografia() {
    final tieneImagen = _bytesImagen != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: HealthyAdaptive.accent.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          if (tieneImagen) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(
                _bytesImagen!,
                width: double.infinity,
                height: 220,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.check_circle,
                  color: HealthyAdaptive.accent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Imagen seleccionada',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: HealthyAdaptive.text,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _guardando ? null : _quitarImagen,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Quitar'),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
              ],
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: HealthyAdaptive.mint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.camera_alt_outlined,
                color: HealthyAdaptive.accent,
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Añadir fotografía',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: HealthyAdaptive.text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Puedes analizar la foto localmente. En una beta autorizada '
              'también puedes vincularla de forma privada al registro.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: HealthyAdaptive.muted),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _guardando || _eligiendoImagen
                          ? null
                          : () => _seleccionarImagen(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt, size: 18),
                  label: const Text(
                    'Tomar fotografía',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: HealthyAdaptive.accent,
                    backgroundColor: HealthyAdaptive.mint,
                    side: BorderSide.none,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _guardando || _eligiendoImagen
                          ? null
                          : () => _seleccionarImagen(ImageSource.gallery),
                  icon: const Icon(Icons.image_outlined, size: 18),
                  label: const Text(
                    'Elegir de galería',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: HealthyAdaptive.text,
                    side: BorderSide(color: HealthyAdaptive.border),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_eligiendoImagen) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
            const SizedBox(height: 5),
            const Text('Preparando fotografía sin bloquear la pantalla…'),
          ],
          if (tieneImagen) ...[
            HealthyLocalVisionPanel(
              image: _bytesImagen!,
              saving: _guardando,
              habitTitle: _nombreHabito,
              category: _categoria,
            ),
            const SizedBox(height: 12),
          ],
          if (tieneImagen && BetaEvidenceVisionService.enabled) ...[
            CheckboxListTile(
              key: const Key('evidencia-consentimiento-vision'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Analizar también en la nube (opcional)',
                  style: TextStyle(fontWeight: FontWeight.w700,
                      fontSize: 13)),
              subtitle: const Text('Solo después de vincular la foto privada. '
                  'Google Cloud Vision identifica objetos visibles, '
                  'no demuestra consumo ni cumplimiento. '
                  'Puedes continuar sin marcar esta opción.',
                  style: TextStyle(fontSize: 11)),
              value: _cloudVisionConsent,
              onChanged: _guardando ? null :
                  (value) => setState(() =>
                      _cloudVisionConsent = value == true),
            ),
          ],
          if (tieneImagen && HealthyVisionDebugService.enabled) ...[
            HealthyVisionPreviewPanel(
              image: _bytesImagen!,
              category: _categoria,
              habitTitle: _nombreHabito,
              saving: _guardando,
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              BetaHabitGateway.enabled || OfficialHabitEmulatorService.enabled
                  ? 'Vincular fotografía privada al registro'
                  : 'Analizar fotografía en este dispositivo',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              tieneImagen
                  ? OfficialHabitEmulatorService.enabled
                      ? 'Reserva privada durante 60 minutos. '
                        'La limpieza del archivo puede demorarse.'
                      : BetaHabitGateway.enabled
                            ? BetaEvidenceService.enabled
                                ? 'Foto privada vinculada durante una hora. '
                                  'No demuestra cumplimiento.'
                                : 'Solo análisis visual local. La foto no '
                                  'puede adjuntarse hasta habilitar el '
                                  'servicio de evidencias beta.'
                            : 'Análisis local; esta foto no se guardará '
                              'en el servidor ni añadirá XP.'
                  : 'Selecciona una fotografía opcional. '
                      'También puedes registrar sin ella.',
              style: const TextStyle(fontSize: 11),
            ),
            value: tieneImagen,
            activeThumbColor: HealthyAdaptive.accent,
            onChanged: _guardando ? null
                    : (value) {
                      if (!value) {
                        _quitarImagen();
                      } else {
                        _seleccionarImagen(ImageSource.gallery);
                      }
                    },
          ),
        ],
      ),
    );
  }

  Widget _buildTarjetasXP() {
    if (OfficialHabitEmulatorService.enabled || BetaHabitGateway.enabled) {
      return Container(
        key: const ValueKey('habit-xp-preview'),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: HealthyAdaptive.mint,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color:
              HealthyAdaptive.accent.withValues(alpha: .35)),
        ),
        child: Row(children: [
          Icon(Icons.verified_outlined,
            color: HealthyAdaptive.accent, size: 24),
          const SizedBox(width: 11),
          Expanded(child: Text(
            'La recompensa se calcula en el servidor. '
            'Adjuntar una fotografía no da XP adicional.',
            style: TextStyle(color: HealthyAdaptive.text,
              fontSize: 12.5, fontWeight: FontWeight.w700),
          )),
        ]),
      );
    }
    final conEvidencia = _bytesImagen != null;
    final normalColor = conEvidencia
        ? HealthyAdaptive.surface
        : HealthyAdaptive.mint;
    final evidenceColor = conEvidencia
        ? HealthyAdaptive.mint
        : HealthyAdaptive.surface;
    final normalInk = conEvidencia
        ? HealthyAdaptive.text
        : HealthyAdaptive.accent;
    final evidenceInk = conEvidencia
        ? HealthyAdaptive.accent
        : HealthyAdaptive.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            (OfficialHabitEmulatorService.enabled || BetaHabitGateway.enabled)
                ? 'La recompensa se calcula en el servidor, sin bonus por foto.'
                : conEvidencia
                    ? 'Recompensa prevista: 15 XP con fotografía'
                    : 'Recompensa prevista: 10 XP sin fotografía',
            key: const ValueKey('habit-xp-preview'),
            style: TextStyle(
              color: HealthyAdaptive.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _tarjetaXP(
                titulo: 'Registro normal',
                xp: (OfficialHabitEmulatorService.enabled || BetaHabitGateway.enabled)
                    ? 'Según hábito' : '+10 XP',
                descripcion: conEvidencia ? 'Opción alternativa' : 'Seleccionado',
                color: normalColor,
                colorTexto: normalInk,
                borde: conEvidencia
                    ? HealthyAdaptive.border
                    : HealthyAdaptive.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _tarjetaXP(
                titulo: 'Con evidencia',
                xp: (OfficialHabitEmulatorService.enabled || BetaHabitGateway.enabled)
                    ? 'Sin bonus' : '+15 XP',
                descripcion: conEvidencia ? 'Seleccionado' : 'Añade una fotografía',
                color: evidenceColor,
                colorTexto: evidenceInk,
                borde: conEvidencia
                    ? HealthyAdaptive.accent
                    : HealthyAdaptive.border,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _tarjetaXP({
    required String titulo,
    required String xp,
    required String descripcion,
    required Color color,
    required Color colorTexto,
    required Color borde,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.bolt, color: colorTexto, size: 20),
              Flexible(
                child: Text(
                  xp,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            descripcion,
            style: TextStyle(fontSize: 11, color: HealthyAdaptive.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacidad() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lock_outline, size: 18, color: HealthyAdaptive.text),
              SizedBox(width: 8),
              Text(
                'Tu privacidad importa',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'La evidencia se utiliza para respaldar este registro y '
            'se manejará según tus preferencias de privacidad.',
            style: TextStyle(fontSize: 12, color: HealthyAdaptive.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildMrHealthy() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HealthyMascotLive(size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mr. Healthy',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: HealthyAdaptive.accent,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'La evidencia es opcional. Obtienes XP al registrar '
                'tu hábito; los Healthy Coins se obtienen al completar '
                'una misión, no por cada registro.',
                style: TextStyle(fontSize: 12, color: HealthyAdaptive.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
