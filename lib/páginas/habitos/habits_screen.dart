import '../../tema/healthy_celebration.dart';
import '../../tema/healthy_loading.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../tema/healthy_theme.dart';
import '../../tema/healthy_context_help_card.dart';
import '../chatbot/nutrichat.dart';
import '../../tema/cosmos_theme.dart';
import '../../tema/healthy_coin.dart';
import '../../tema/healthy_motion.dart';
import '../../tema/healthy_visual_mode.dart';
import '../../guia/guide_target.dart';
import 'catalogo.dart';
import 'habit_action_service.dart';
import '../../servicios/healthy_reminders_service.dart';
import '../../servicios/operaciones_habitos_pendientes.dart';
import '../../servicios/official_habit_emulator_service.dart';
import '../../servicios/beta_habit_gateway.dart';
import '../../servicios/beta_evidence_service.dart';
import '../../servicios/beta_evidence_vision_service.dart';
import '../../servicios/habit_evidence_image_preparer.dart';
import 'package:image_picker/image_picker.dart';
import 'habit_add_sheet.dart';
import 'habit_popularity_service.dart';
import 'habit_recommendation_service.dart';
import '../../servicios/healthy_personalization.dart';
import '../../servicios/habit_next_session.dart';
import 'modelo/habit.dart';
import 'registrar_habito_screen.dart';
import 'personal_routines_screen.dart';
import 'habitos_en_pareja_screen.dart';
import '../mente/mental_training_screen.dart';
import '../niveles/levels_system.dart';

class HabitsScreen extends StatefulWidget {
  const HabitsScreen({super.key, this.initialSearch = ''});
  final String initialSearch;
  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _ActiveHabitEntry {
  final Habit habit;
  final UserHabit attempt;
  const _ActiveHabitEntry({required this.habit, required this.attempt});
}

class _HabitsScreenState extends State<HabitsScreen> {
  Color get navy => HealthyAdaptive.text;
  Color get green => HealthyAdaptive.accent;
  Color get greenDark => HealthyAdaptive.accent;
  Color get background => HealthyAdaptive.background;
  Color get muted => HealthyAdaptive.muted;
  Color get border => HealthyAdaptive.border;
  static const int initialHabitSlots = 3;
  final HabitActionService _habitActions = const HabitActionService();
  final TextEditingController searchController = TextEditingController();
  String selectedCategory = 'Todos';
  String selectedDifficulty = 'Todos';
  bool searching = false;
  bool showingFullCatalog = false;
  int _habitsView = 0;
  final PageController _suggestedPager = PageController(viewportFraction: 0.94);
  final PageController _popularPager = PageController(viewportFraction: 0.94);
  int _suggestedPage = 0;
  int _popularPage = 0;
  bool loading = true;
  bool _fromCachedData = false;
  bool saving = false;
  bool loadingPopularity = false;
  bool _recuperando = false;
  List<OperacionHabitoPendiente> _pendientes = [];
  List<BetaHabitPendingEntry> _betaPendientes = [];
  List<HabitPopularity> popularMetrics = [];
  List<HabitUsageSignal> usageHistory = [];
  Set<String> preferredCategories = const <String>{};
  String preferredDifficulty = 'Moderado';
  final HabitRecommendationService _recommendationService =
      const HabitRecommendationService();
  final HabitPopularityService _popularityService = const HabitPopularityService();
  int xp = 0;
  int coins = 0;
  int level = 1;
  int habitSlots = initialHabitSlots;
  List<_ActiveHabitEntry> active = [];
  FirebaseFirestore get _db =>
      FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: 'default');
  User? get _user => FirebaseAuth.instance.currentUser;
  DocumentReference<Map<String, dynamic>>? get _userDoc {
    final user = _user;
    if (user == null) return null;
    return _db.collection('users').doc(user.uid);
  }

  CollectionReference<Map<String, dynamic>>? get _habitsCollection {
    final userDoc = _userDoc;
    if (userDoc == null) return null;
    return userDoc.collection('user_habits');
  }

  /// Convierte el catálogo local en objetos Habit.*
  List<Habit> get recommendations {
    return habitCatalog.map((data) {
      return Habit.fromMap(
        Map<String, dynamic>.from(data),
        data['id'] as String,
      );
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialSearch.trim().isNotEmpty) {
      searching = true;
      searchController.text = widget.initialSearch.trim();
    }
    _load();
    _loadPopularity();
    _cargarPendientes();
  }

  @override
  void dispose() {
    searchController.dispose();
    _suggestedPager.dispose();
    _popularPager.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => loading = true);
    try {
      final userDoc = _userDoc;
      final collection = _habitsCollection;
      if (userDoc == null || collection == null) {
        if (!mounted) return;
        setState(() {
          active = [];
          usageHistory = [];
          xp = 0;
          coins = 0;
          level = 1;
          habitSlots = initialHabitSlots;
          loading = false;
        });
        return;
      }
      final results = await Future.wait([userDoc.get(), collection.get()]);
      final userSnapshot = results[0] as DocumentSnapshot<Map<String, dynamic>>;
      final habitsSnapshot = results[1] as QuerySnapshot<Map<String, dynamic>>;
      final userData = userSnapshot.data() ?? {};
      final fromCache = userSnapshot.metadata.isFromCache ||
          habitsSnapshot.metadata.isFromCache;
      final rawSettings = userData['settings'];
      final userSettings = rawSettings is Map
          ? Map<String, dynamic>.from(rawSettings)
          : <String, dynamic>{};
      final rawXp = userData['xp'] ?? userData['currentXp'];

      final loadedXp =
          rawXp is num
              ? rawXp.toInt().clamp(0, 1000000000).toInt()
              : (int.tryParse('$rawXp') ?? 0).clamp(0, 1000000000).toInt();

      final loadedCoins = (userData['habitCoins'] as num?)?.toInt() ?? 0;

      final loadedLevel = LevelSystem.fromXp(loadedXp).number;
      final loadedSlots =
          (userData['habitSlots'] as num?)?.toInt() ?? initialHabitSlots;
      final List<_ActiveHabitEntry> loadedActive = [];
      final List<HabitUsageSignal> loadedHistory = [
        for (final habitDoc in habitsSnapshot.docs)
          if ((habitDoc.data()['latestProgress'] as num?) != null)
            HabitUsageSignal(
              habitId: habitDoc.id,
              category: habitDoc.data()['category']?.toString() ?? '',
              registrations: (habitDoc.data()['latestProgress'] as num)
                  .toInt()
                  .clamp(0, 1000000)
                  .toInt(),
              lastActivity: habitDoc.data()['updatedAt'] is Timestamp
                  ? (habitDoc.data()['updatedAt'] as Timestamp).toDate()
                  : null,
            ),
      ];
      final groups = await Future.wait(
        habitsSnapshot.docs.map((habitDoc) async {
          final habit = Habit.fromMap(habitDoc.data(), habitDoc.id);
          final attemptsSnapshot =
              await habitDoc.reference
                  .collection('attempts')
                  .where('status', isEqualTo: 'inProgress')
                  .get();
          return attemptsSnapshot.docs
              .map(
                (doc) => _ActiveHabitEntry(
                  habit: habit,
                  attempt: UserHabit.fromMap(doc.data(), doc.id),
                ),
              )
              .where((entry) => entry.attempt.isInProgress)
              .toList();
        }),
      );
      for (final group in groups) {
        loadedActive.addAll(group);
      }
      if (!mounted) return;
      setState(() {
        active = loadedActive;
        usageHistory = loadedHistory;
        preferredCategories = HealthyPersonalization.interests(userSettings);
        preferredDifficulty = (userSettings['dificultad'] ?? 'Moderado').toString();
        xp = loadedXp;
        coins = loadedCoins;
        level = loadedLevel;
        habitSlots = loadedSlots;
        _fromCachedData = fromCache;
        loading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('Error cargando hábitos: $e');
      debugPrint('$stackTrace');
      if (!mounted) return;
      setState(() {
        loading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudieron cargar los hábitos. '
            'Revisa tu conexión y las reglas de Firestore.',
          ),
        ),
      );
    }
  }

  Future<void> _cargarPendientes() async {
    if (BetaHabitGateway.enabled) {
      try {
        final items = await const PendingBetaHabitOperations()
            .listarPendientes();
        if (mounted) setState(() => _betaPendientes = items);
      } catch (error) {
        if (mounted) {
          _showMessage('No se pudieron leer solicitudes de '
              'beta pendientes: $error');
        }
      }
      return;
    }
    if (!OfficialHabitEmulatorService.enabled) return;
    try {
      final items = await const PendingOfficialHabitOperations()
          .listarPendientes();
      if (mounted) setState(() => _pendientes = items);
    } catch (error) {
      if (mounted) {
        _showMessage('No se pudieron leer operaciones '
            'pendientes: $error');
      }
    }
  }

  Future<void> _recuperarPendiente(OperacionHabitoPendiente item) async {
    if (_recuperando || saving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recuperar operación'),
        content: Text(
          'Se volverá a consultar la operación ${item.accion} '
          'del hábito ${item.habitoId}, usando el mismo identificador. '
          'No se generará una operación nueva.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Recuperar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _recuperando = true);
    try {
      final response = await const PendingOfficialHabitOperations()
          .recuperar(item);
      if (!mounted) return;
      _showMessage(response['alreadyProcessed'] == true
          ? 'Operación recuperada: el servidor ya la había confirmado.'
          : 'Operación confirmada correctamente por el servidor.');
      await _load();
      await _cargarPendientes();
    } catch (error) {
      if (mounted) _showMessage('No se pudo recuperar la operación: $error');
    } finally {
      if (mounted) setState(() => _recuperando = false);
    }
  }

  Future<void> _recuperarBetaPendiente(BetaHabitPendingEntry item) async {
    if (_recuperando || saving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recuperar solicitud de beta'),
        content: Text(
          'Se volverá a consultar ${item.action} para el hábito '
          '${item.habitId} con el mismo identificador de operación. '
          'El servidor podría haberla confirmado anteriormente. '
          'No se generará una solicitud diferente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Recuperar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _recuperando = true);
    try {
      Map<String, dynamic> response;
      try {
        response = await const PendingBetaHabitOperations().recuperar(item);
      } on EvidencePhotoRequired {
        if (!mounted) return;
        final source = await showModalBottomSheet<ImageSource>(
          context: context,
          builder: (sheetContext) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Padding(
                padding: EdgeInsets.all(15),
                child: Text('Recuperar fotografía pendiente. '
                    'Selecciona la misma imagen; no se creará otro registro.'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Elegir fotografía original'),
                onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Tomar nueva fotografía'),
                subtitle: const Text('Solo si no se había subido otra imagen.'),
                onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
              ),
            ]),
          ),
        );
        if (!mounted || source == null) return;
        final photo = await ImagePicker().pickImage(
          source: source, imageQuality: 35,
          maxWidth: 640, maxHeight: 640,
        );
        if (!mounted || photo == null) return;
        final prepared = const HabitEvidenceImagePreparer()
            .prepare(await photo.readAsBytes());
        response = await const PendingBetaHabitOperations().recuperar(
          item, evidenceBytes: prepared.bytes,
        );
      }
      if (!mounted) return;
      var visionNote = '';
      if (item.consentimientoVision &&
          response['evidenceAttached'] == true &&
          BetaEvidenceVisionService.enabled) {
        try {
          final summary = await const BetaEvidenceVisionService().analyze(
            habitId: item.habitId,
            attemptId: item.attemptId,
            operationId: item.operationId,
          );
          visionNote = summary['status'] == 'visual_match_only'
              ? ' · Foto visualmente relacionada, no verifica consumo'
              : ' · Análisis visual inconcluso';
        } catch (_) {
          visionNote = ' · Análisis visual opcional no disponible';
        }
      }
      if (!mounted) return;
      _showMessage((response['alreadyProcessed'] == true
          ? 'El servidor ya había confirmado esta operación.'
          : 'Operación recuperada y confirmada por el servidor.') + visionNote);
      await _load();
      await _cargarPendientes();
    } catch (error) {
      if (mounted) {
        final reason = error is FirebaseFunctionsException
            ? (error.message ?? error.code) : '$error';
        _showMessage(error is FirebaseFunctionsException &&
                error.code == 'failed-precondition'
            ? 'Firebase rechazó esta solicitud: $reason '
              'Si ya registraste hoy, descarta la copia local.'
            : 'No se pudo recuperar la operación: $reason');
      }
    } finally {
      if (mounted) setState(() => _recuperando = false);
    }
  }

  Future<void> _descartarBetaPendiente(BetaHabitPendingEntry item) async {
    if (_recuperando || saving) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Descartar solicitud del dispositivo'),
        content: Text('Se eliminará solamente el reintento local de '
          '${item.habitId}. No se modifica el hábito, el XP ni las '
          'monedas en Firebase. Utiliza esta opción únicamente cuando '
          'el servidor rechazó definitivamente la solicitud o ya '
          'confirmaste el registro por otro medio.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Conservar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Descartar copia local'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _recuperando = true);
    try {
      await const PendingBetaHabitOperations().descartarLocal(item);
      await _cargarPendientes();
      if (mounted) _showMessage('Se descartó únicamente la copia local.');
    } catch (error) {
      if (mounted) _showMessage('No se pudo descartar la solicitud: $error');
    } finally {
      if (mounted) setState(() => _recuperando = false);
    }
  }

  Widget _avisoBetaPendientes() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Solicitudes de beta sin confirmar',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('Hay solicitudes guardadas en el teléfono. '
                'Recuperar vuelve a enviar exactamente la misma operación: '
                'no crea otra recompensa. Si Firebase ya rechazó el registro '
                'por límite diario, puedes descartar la copia local '
                'después de verificar que no corresponde reintentar.'),
            for (final item in _betaPendientes)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${item.action}: ${item.habitId}'),
                subtitle: Text(item.conEvidencia
                    ? 'Foto privada pendiente · intento: ${item.attemptId}'
                    : 'Intento: ${item.attemptId}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Descartar solo esta solicitud local',
                      onPressed: _recuperando || saving
                          ? null : () => _descartarBetaPendiente(item),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                    TextButton(
                      onPressed: _recuperando || saving
                          ? null : () => _recuperarBetaPendiente(item),
                      child: const Text('Recuperar'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _avisoPendientes() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Operaciones pendientes de confirmar',
              style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('El servidor podría haberlas procesado. '
              'Recupéralas con su identificador original.'),
            for (final item in _pendientes)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${item.accion}: ${item.habitoId}'),
                subtitle: Text('Intento: ${item.intentoId}'),
                trailing: TextButton(
                  onPressed: _recuperando || saving
                      ? null : () => _recuperarPendiente(item),
                  child: const Text('Recuperar'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadPopularity() async {
    if (!mounted) return;
    setState(() => loadingPopularity = true);
    try {
      final values = await _popularityService.fetchVerified();
      if (!mounted) return;
      setState(() {
        popularMetrics = values;
        loadingPopularity = false;
      });
    } catch (error) {
      // Es información opcional: permisos insuficientes, falta de red o una
      // colección aún no publicada no impiden usar los hábitos oficiales.
      debugPrint('Estadísticas de popularidad no disponibles: $error');
      if (mounted) {
        setState(() {
          popularMetrics = [];
          loadingPopularity = false;
        });
      }
    }
  }

  List<Habit> get _popularHabits {
    final visible = {
      for (final habit in visibleRecommendations) habit.id: habit,
    };
    return [
      for (final score in popularMetrics)
        if (visible.containsKey(score.habitId)) visible[score.habitId]!,
    ].take(8).toList();
  }

  Future<void> _confirmAddHabit(Habit habit) async {
    if (saving) return;
    late final HabitActionPreview preview;
    try {
      // Las comprobaciones siguen ocurriendo antes de abrir la ficha.
      preview = await _habitActions.preview(habit.id, remove: false);
    } catch (error) {
      if (mounted) _showMessage('$error');
      return;
    }
    if (!mounted) return;
    // Una sola ficha y una sola confirmación, sin alterar el backend.
    final interaction = await HabitAddSheet.open(
      context, habit, preview.estimatedCost,
    );
    if (interaction != null && mounted) {
      await addHabit(habit, preview: preview, interaction: interaction);
    }
  }

  Future<void> _confirmLegacyHabitCancellation(
      _ActiveHabitEntry entry) async {
    if (!BetaHabitGateway.enabled) {
      _showMessage('Este hábito histórico requiere la versión beta actual.');
      return;
    }
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Retirar hábito antiguo?'),
        content: Text('Se retirará “${entry.habit.title}” de tus hábitos '
            'activos. Se conservarán el historial, las sesiones '
            'anteriores, tus monedas y tu XP.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Conservar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Retirar'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    setState(() => saving = true);
    try {
      final operationId = _db.collection('_local_operation_ids').doc().id;
      await FirebaseFunctions.instanceFor(
        app: Firebase.app(), region: 'us-central1',
      ).httpsCallable('cancelLegacyHabitBeta').call({
        'habitId': entry.habit.id,
        'attemptId': entry.attempt.id,
        'operationId': operationId,
      });
      if (FirebaseAuth.instance.currentUser?.uid != uid) {
        throw StateError('La sesión cambió.');
      }
      unawaited(HealthyRemindersService.instance.refreshForCurrentUser()
          .catchError((Object error) {
        debugPrint('Recordatorios no actualizados: $error');
      }));
      if (!mounted) { return; }
      _showMessage('Hábito antiguo retirado. Tu historial se conserva.');
      await _load();
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        _showMessage('No se pudo retirar el hábito: ${error.message ?? error.code}');
      }
    } catch (_) {
      if (mounted) {
        _showMessage('No se pudo retirar el hábito antiguo. Comprueba tu conexión.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _confirmCancelHabit(_ActiveHabitEntry entry) async {
    if (saving) return;
    if (HabitActionService.findCatalogHabit(entry.habit.id) == null) {
      await _confirmLegacyHabitCancellation(entry);
      return;
    }
    late final HabitActionPreview preview;
    try {
      preview = await _habitActions.preview(entry.habit.id, remove: true);
      if (preview.attemptId != entry.attempt.id) {
        throw StateError('El intento cambió. Actualiza la pantalla.');
      }
    } catch (error) {
      if (mounted) _showMessage('$error');
      return;
    }
    if (!mounted) return;
    final fee = preview.estimatedCost;
    final accepted = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('¿Abandonar hábito?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.habit.title),
                const SizedBox(height: 10),
                Text(
                  'Sesiones realizadas: ${entry.attempt.progress} de ${entry.attempt.target}',
                ),
                const SizedBox(height: 8),
                const Text('Penalización estimada:'),
                HealthyCoinAmount(amount: '$fee',
                  size: 20, suffix: ' Habit Coins'),
                const SizedBox(height: 8),
                const Text(
                  'Se conservarán tus sesiones anteriores y el XP obtenido.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Conservar hábito'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                ),
                child: const Text('Abandonar'),
              ),
            ],
          ),
    );
    if (accepted == true && mounted) {
      await _cancelHabit(entry, preview: preview);
    }
  }

  /// Comparte las mismas validaciones y transacciones que Mr. Healthy.
  Future<void> _cancelHabit(_ActiveHabitEntry entry, {
    HabitActionPreview? preview,
  }) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final checked = preview ??
          await _habitActions.preview(entry.habit.id, remove: true);
      if (checked.attemptId != entry.attempt.id) {
        throw StateError('El intento cambió; actualiza tus hábitos.');
      }
      final result = await _habitActions.execute(checked);
      unawaited(HealthyRemindersService.instance.refreshForCurrentUser()
          .catchError((Object error) {
        debugPrint('Recordatorios no actualizados: $error');
      }));
      if (!mounted) return;
      _showMessage(result.chargedCoins == 0
          ? 'Hábito abandonado. Tu historial se conserva.'
          : 'Hábito abandonado. Se descontaron ${result.chargedCoins} Habit Coins.');
      await _load();
    } catch (error) {
      if (mounted) _showMessage('No se pudo abandonar: $error');
    } finally {
      if (mounted) setState(() => saving = false);
      await _cargarPendientes();
    }
  }

  Future<void> addHabit(Habit habit, {
    HabitActionPreview? preview,
    Map<String, dynamic>? interaction,
  }) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final checked = preview ??
          await _habitActions.preview(habit.id, remove: false);
      await _habitActions.execute(checked, interaction: interaction);
      unawaited(HealthyRemindersService.instance.refreshForCurrentUser()
          .catchError((Object error) {
        debugPrint('Recordatorios no actualizados: $error');
      }));
      if (!mounted) return;
      _showMessage('“${habit.title}” se añadió a tus hábitos.');
      await _load();
    } catch (error) {
      if (mounted) _showMessage('No se pudo agregar el hábito: $error');
    } finally {
      if (mounted) setState(() => saving = false);
      await _cargarPendientes();
    }
  }

  bool _isUnlocked(Habit habit) => HabitActionService.isUnlocked(
    habit,
    xp: xp,
    coins: coins,
    activeIds: active.map((entry) => entry.habit.id).toSet(),
  );

  void _showMessage(String message) {
    if (!mounted) return;
    HealthyNotice.show(context, message, error:
        message.startsWith('No se pudo') ||
        message.startsWith('Bad state') ||
        message.startsWith('Este hábito'));
  }

  bool _checkingNextSession = false;

  Future<bool> _checkPeriodBeforeRegister(_ActiveHabitEntry entry) async {
    if (_userDoc == null) return true;
    if (_checkingNextSession) return false;
    setState(() => _checkingNextSession = true);
    try {
      final attemptRef = _userDoc!.collection('user_habits')
          .doc(entry.habit.id).collection('attempts').doc(entry.attempt.id);
      final snapshot = await attemptRef.get(
        const GetOptions(source: Source.server));
      if (!snapshot.exists) return true;
      final data = snapshot.data()!;
      // Esta fecha también se mantiene en el recorrido de desarrollo.
      // El aviso debe presentarse ANTES de abrir RegistrarHabitoScreen.
      final nextRaw = data['nextAvailableAt'];
      final nextAvailableAt = nextRaw is Timestamp
          ? nextRaw.toDate()
          : nextRaw is DateTime
              ? nextRaw
              : nextRaw is String
                  ? DateTime.tryParse(nextRaw)
                  : null;
      final zone = data['calendarTimeZone']?.toString() ?? 'UTC';
      final frequency = data['frequencyType']?.toString() ??
          entry.attempt.frequencyType;
      final limit = (data['registrationsPerPeriod'] as num?)?.toInt()
          ?? entry.attempt.registrationsPerPeriod;
      final calendar = HabitNextSession.period(
        now: DateTime.now(), frequency: frequency, zone: zone);
      final periodDoc = await attemptRef.collection('registration_periods')
          .doc(calendar.key).get(const GetOptions(source: Source.server));
      var count = (periodDoc.data()?['count'] as num?)?.toInt() ?? 0;
      // El cliente debug heredado guarda los registros en logs y no en
      // registration_periods. Contarlos evita abrir el formulario cuando
      // el hábito ya agotó las sesiones del día o la semana.
      if (!BetaHabitGateway.enabled && !periodDoc.exists) {
        final logs = await attemptRef.collection('logs')
            .orderBy('createdAt', descending: true)
            .limit(120)
            .get(const GetOptions(source: Source.server));
        count = logs.docs.where((log) {
          final createdAt = log.data()['createdAt'];
          if (createdAt is! Timestamp) return false;
          return HabitNextSession.period(
            now: createdAt.toDate(),
            frequency: frequency,
            zone: zone,
          ).key == calendar.key;
        }).length;
      }
      final legacy = entry.habit.id == 'hidr_001'
          ? await attemptRef.collection('registration_days')
              .doc(DateTime.now().toUtc().toIso8601String().substring(0, 10))
              .get(const GetOptions(source: Source.server))
          : null;
      if (!mounted) return false;
      final nextByCooldown = nextAvailableAt != null &&
          nextAvailableAt.isAfter(DateTime.now());
      if (count >= limit || legacy?.exists == true || nextByCooldown) {
        final nextSession = nextByCooldown
            ? nextAvailableAt
            : calendar.next;
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24)),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule_rounded, size: 42,
                    color: Theme.of(dialogContext).colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(frequency == 'weekly'
                      ? 'Ya completaste las sesiones de esta semana'
                      : 'Ya registraste el hábito hoy',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  const Text('Tu registro está guardado. '
                    'El siguiente periodo todavía no comienza.',
                    textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  Text('Tu próxima sesión comienza el '
                      '${HabitNextSession.display(nextSession)}.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Theme.of(dialogContext).colorScheme.primary)),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Entendido')),
                ],
              ),
            ),
          ),
        );
        return false;
      }
      return true;
    } on FirebaseException catch (error) {
      // Nunca afirmar que el plazo terminó sin haber leído el servidor.
      debugPrint('No se pudo verificar el periodo: ${error.code}');
      // Sin conexión, no afirmar erróneamente que ya puede registrar.
      if (mounted) {
        _showMessage(
          'No se pudo consultar tu próxima sesión. Comprueba la conexión.');
      }
      return false;
    } catch (error) {
      debugPrint('Calendario del intento no disponible: $error');
      if (mounted) {
        _showMessage(
          'No se pudo comprobar el horario del hábito. Inténtalo de nuevo.');
      }
      return false;
    } finally {
      if (mounted) setState(() => _checkingNextSession = false);
    }
  }

  Future<void> _abrirRegistroHabito(_ActiveHabitEntry entry) async {
    final habit = entry.habit;
    final attempt = entry.attempt;
    if (!await _checkPeriodBeforeRegister(entry) || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => RegistrarHabitoScreen(
              habitId: habit.id,
              attemptId: attempt.id,
              habitTitle: habit.title,
              category: habit.category,
              currentProgress: attempt.progress,
              goal: attempt.target,
            ),
      ),
    );
    if (mounted) {
      await _load();
      await _cargarPendientes();
    }
  }

  Color categoryBg(String category) {
    if (HealthyAdaptive.isCosmos) {
      return switch (category) {
        'Alimentación' => const Color(0xE635294C),
        'Hidratación' => const Color(0xE615355C),
        'Energía' => const Color(0xE63E3158),
        'Bienestar' => const Color(0xE632285C),
        _ => HealthyAdaptive.surface,
      };
    }
    if (HealthyAdaptive.isDark) {
      switch (category) {
        case 'Alimentación': return const Color(0xFF302A32);
        case 'Hidratación': return HealthyAdaptive.water;
        case 'Energía': return HealthyAdaptive.yellow;
        case 'Bienestar': return HealthyAdaptive.lavender;
        default: return HealthyAdaptive.surface;
      }
    }
    switch (category) {
      case 'Alimentación': return const Color(0xFFFFEFEC);
      case 'Hidratación': return const Color(0xFFE4F5FB);
      case 'Energía': return const Color(0xFFFFF5D9);
      case 'Bienestar': return const Color(0xFFF2ECFC);
      default: return HealthyAdaptive.surface;
    }
  }

  Color categoryInk(String category) {
    if (HealthyAdaptive.isCosmos) {
      return switch (category) {
        'Alimentación' => const Color(0xFFFFAECF),
        'Hidratación' => const Color(0xFF9CEBFF),
        'Energía' => const Color(0xFFFFE4AA),
        'Bienestar' => const Color(0xFFD2B9FF),
        _ => CosmosPalette.cyan,
      };
    }
    switch (category) {
      case 'Alimentación':
        return const Color(0xFFE66C65);
      case 'Hidratación':
        return const Color(0xFF299FCB);
      case 'Energía':
        return const Color(0xFFB88713);
      case 'Bienestar':
        return const Color(0xFF9473C9);
      default:
        return greenDark;
    }
  }

  IconData categoryIcon(String category) {
    switch (category) {
      case 'Alimentación':
        return Icons.restaurant_rounded;
      case 'Hidratación':
        return Icons.water_drop_rounded;
      case 'Energía':
        return Icons.bolt_rounded;
      case 'Bienestar':
        return Icons.favorite_rounded;
      default:
        return Icons.track_changes_rounded;
    }
  }

  bool matches(Habit habit) {
    final categoryOk =
        selectedCategory == 'Todos' || habit.category == selectedCategory;
    final difficultyOk =
        selectedDifficulty == 'Todos' || habit.difficulty == selectedDifficulty;
    final query = searchController.text.trim().toLowerCase();
    final searchOk =
        query.isEmpty ||
        habit.title.toLowerCase().contains(query) ||
        habit.category.toLowerCase().contains(query) ||
        habit.difficulty.toLowerCase().contains(query) ||
        habit.subtitle.toLowerCase().contains(query);
    return categoryOk && difficultyOk && searchOk;
  }

  List<_ActiveHabitEntry> get visibleActive {
    return active.where((entry) => matches(entry.habit)).toList();
  }

  List<Habit> get visibleRecommendations {
    return recommendations.where((habit) {
      final alreadyActive = active.any((entry) => entry.habit.id == habit.id);
      return !alreadyActive && matches(habit);
    }).toList();
  }

  Set<String> get _activeCategories =>
      active.map((entry) => entry.habit.category).toSet();

  List<Habit> get _suggestedHabits =>
      _recommendationService.rank(
        candidates: visibleRecommendations,
        history: usageHistory,
        activeCategories: _activeCategories,
        isUnlocked: _isUnlocked,
        preferredCategories: preferredCategories,
        preferredDifficulty: preferredDifficulty,
      ).take(8).toList();

  String _suggestionDescription() =>
      _recommendationService.explanation(
        history: usageHistory,
        activeCategories: _activeCategories,
        preferredCategories: preferredCategories,
      );

  Widget _twoRowRecommendationCarousel(List<Habit> habits, {
    String carouselId = 'habits-suggested-carousel',
  }) {
    if (habits.isEmpty) return const SizedBox.shrink();
    final popular = carouselId == 'habits-popular-carousel';
    final pager = popular ? _popularPager : _suggestedPager;
    final page = (popular ? _popularPage : _suggestedPage)
        .clamp(0, habits.length - 1).toInt();
    return Column(
      key: ValueKey(carouselId),
      children: [
        SizedBox(
          height: 285,
          child: PageView.builder(
            controller: pager,
            itemCount: habits.length,
            onPageChanged: (index) => setState(() {
              if (popular) {
                _popularPage = index;
              } else {
                _suggestedPage = index;
              }
            }),
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.only(right: 10, bottom: 6),
              child: SingleChildScrollView(
                child: _recommendationCard(habits[index]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            tooltip: 'Hábito anterior',
            onPressed: page == 0
                ? null : () => pager.animateToPage(page - 1,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text('${page + 1} de ${habits.length}',
            style: TextStyle(color: muted, fontWeight: FontWeight.w700,
                fontSize: 12)),
          const SizedBox(width: 12),
          for (var i = 0; i < habits.length && i < 8; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: i == page ? 14 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == page ? green : border,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          IconButton(
            tooltip: 'Siguiente hábito',
            onPressed: page >= habits.length - 1
                ? null : () => pager.animateToPage(page + 1,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ]),
      ],
    );
  }

  Widget _vistasHabitos() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Cómo ver los hábitos', style: TextStyle(
        color: navy, fontWeight: FontWeight.w700, fontSize: 12)),
      const SizedBox(height: 8),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 0, icon: Icon(Icons.view_list_rounded),
            label: Text('Lista')),
          ButtonSegment(value: 1, icon: Icon(Icons.grid_view_rounded),
            label: Text('Tarjetas')),
          ButtonSegment(value: 2, icon: Icon(Icons.swipe_rounded),
            label: Text('Deslizar')),
        ],
        selected: {_habitsView},
        showSelectedIcon: false,
        onSelectionChanged: (value) => setState(
          () => _habitsView = value.first),
        ),
      ),
    ]),
  );

  Widget _vistaDeRecomendaciones(List<Habit> habits, {bool popular = false}) {
    if (_habitsView == 2) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Desliza a los lados para explorar', style: TextStyle(
          fontSize: 12, color: muted)),
        const SizedBox(height: 8),
        _twoRowRecommendationCarousel(habits,
          carouselId: popular ? 'habits-popular-carousel'
              : 'habits-suggested-carousel'),
      ]);
    }
    if (_habitsView == 1) {
      return LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth < 550 ? 1 : 2;
        final width = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final habit in habits)
              SizedBox(
                width: width,
                child: Column(children: [
                  Container(
                    width: double.infinity,
                    height: 96,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        categoryBg(habit.category),
                        HealthyAdaptive.surface,
                      ]),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(20)),
                    ),
                    child: Center(
                      child: Icon(categoryIcon(habit.category),
                        color: categoryInk(habit.category), size: 48),
                    ),
                  ),
                  _recommendationCard(habit),
                ]),
              ),
          ],
        );
      });
    }
    return Column(children: [
      for (final habit in habits)
        Padding(padding: const EdgeInsets.only(bottom: 12),
          child: _recommendationCard(habit)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child:
            loading
                ? const HealthyLoadingView(message: 'Cargando tus hábitos...')
                : Column(
                  children: [
                    KeyedSubtree(key: HealthyGuideTargets.habitsHeader,
                      child: _header()),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                        children: [
                          HealthyCachedDataNotice(fromCache: _fromCachedData),
                          if (_fromCachedData)
                            const SizedBox(height: 12),
                          Text(
                            '¿Qué quieres mejorar?',
                            style: TextStyle(
                              color: navy,
                              fontSize: 28,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Pequeños cambios, grandes resultados. '
                            'Elige tu siguiente misión.',
                            style: TextStyle(
                              color: muted,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 12),
                          HealthyContextHelpCard(
                            title: '¿Qué hábito te conviene?',
                            message: 'Pide a Mr. Healthy una explicación '
                                'de las opciones disponibles.',
                            actionLabel: 'Preguntar al asistente',
                            onOpen: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const NutriChatPage(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (_pendientes.isNotEmpty) ...[
                            _avisoPendientes(),
                            const SizedBox(height: 14),
                          ],
                          if (BetaHabitGateway.enabled &&
                              _betaPendientes.isNotEmpty) ...[
                            _avisoBetaPendientes(),
                            const SizedBox(height: 14),
                          ],
                          const SizedBox(height: 20),
                          KeyedSubtree(
                            key: HealthyGuideTargets.habitsRoutines,
                            child: Row(
                            children: [
                              Expanded(child: OutlinedButton.icon(
                                key: const ValueKey('personal-routines-entry'),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const PersonalRoutinesScreen(),
                                  ),
                                ),
                                icon: const Icon(Icons.tune_rounded, size: 18),
                                label: const Text('Mis rutinas',
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              )),
                              const SizedBox(width: 10),
                              Expanded(child: OutlinedButton.icon(
                                key: const ValueKey('shared-habits-entry'),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const HabitosEnParejaScreen(),
                                  ),
                                ),
                                icon: const Icon(Icons.people_alt_outlined, size: 18),
                                label: const Text('En pareja',
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              )),
                            ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Card(
                            key: const ValueKey('mental-training-entry'),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const MentalTrainingScreen(),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(15),
                                child: Row(children: [
                                  Container(
                                    padding: const EdgeInsets.all(11),
                                    decoration: BoxDecoration(
                                      color: HealthyAdaptive.accent
                                          .withValues(alpha: .12),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      Icons.psychology_alt_rounded,
                                      size: 28,
                                      color: HealthyAdaptive.accent,
                                    ),
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('Entrena tu mente',
                                        style: TextStyle(
                                          color: HealthyAdaptive.text,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                        )),
                                      const SizedBox(height: 3),
                                      Text('Sudoku y sopa de letras · '
                                        'reto mental diario y racha local',
                                        style: TextStyle(
                                          color: HealthyAdaptive.muted,
                                          fontSize: 12,
                                        )),
                                    ],
                                  )),
                                  Icon(Icons.chevron_right_rounded,
                                    color: HealthyAdaptive.accent),
                                ]),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          RepaintBoundary(
                            key: HealthyGuideTargets.habitsCategories,
                            child: _categoryGrid(),
                          ),
                          const SizedBox(height: 18),
                          _difficultyFilter(),
                          const SizedBox(height: 28),
                          KeyedSubtree(
                            key: HealthyGuideTargets.habitsActive,
                            child: _sectionHeader(
                            'Mis hábitos activos',
                            '${active.length}/$habitSlots espacios',
                          )),
                          const SizedBox(height: 14),
                          if (visibleActive.isEmpty)
                            _empty(
                              'Todavía no tienes hábitos activos en '
                              'esta categoría. ¡Elige uno para comenzar!',
                            )
                          else
                            ...visibleActive.asMap().entries.map(
                              (item) => Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: item.key == 0
                                    ? RepaintBoundary(
                                        key: HealthyGuideTargets.habitsCard,
                                        child: _activeCard(item.value),
                                      )
                                    : _activeCard(item.value),
                              ),
                            ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _sectionHeader(
                                  showingFullCatalog
                                      ? 'Catálogo completo'
                                      : 'Hábitos sugeridos',
                                  '',
                                ),
                              ),
                              TextButton.icon(
                                key: const ValueKey('habits-catalog-toggle'),
                                onPressed: () => setState(
                                  () => showingFullCatalog = !showingFullCatalog,
                                ),
                                icon: Icon(
                                  showingFullCatalog
                                      ? Icons.auto_awesome_rounded
                                      : Icons.menu_book_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  showingFullCatalog
                                      ? 'Ver sugeridos'
                                      : 'Ver todos',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            showingFullCatalog
                                ? 'Estás viendo todos los hábitos. Pulsa «Ver sugeridos» para volver a una selección personalizada.'
                                : 'Estas son sugerencias para ti. Pulsa «Ver todos» para consultar todos los hábitos. ${_suggestionDescription()}',
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                          const SizedBox(height: 14),
                          _vistasHabitos(),
                          if (visibleRecommendations.isEmpty)
                            _empty('No hay hábitos disponibles con estos filtros.')
                          else
                            _vistaDeRecomendaciones(showingFullCatalog
                              ? visibleRecommendations : _suggestedHabits),

                          if (!showingFullCatalog) ...[
                            const SizedBox(height: 24),
                            _sectionHeader('Hábitos populares', ''),
                            const SizedBox(height: 6),
                            Text(
                              'Basados en activaciones verificadas de la comunidad.',
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                            const SizedBox(height: 12),
                            if (loadingPopularity)
                              const Center(child: CircularProgressIndicator())
                            else if (_popularHabits.isEmpty)
                              _empty(
                                'Aún no hay estadísticas públicas verificadas. '
                                'Los hábitos populares aparecerán cuando estén disponibles.',
                              )
                            else
                              _vistaDeRecomendaciones(
                                _popularHabits, popular: true,
                              ),
                          ],
                          const SizedBox(height: 18),
                          _encouragement(),
                        ],
                      ),
                    ),
                  ],
                ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      child: Row(
        children: [
          if (searching)
            Expanded(
              child: TextField(
                controller: searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Buscar hábitos...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      setState(() {
                        searching = false;
                        searchController.clear();
                      });
                    },
                  ),
                  filled: true,
                  fillColor: HealthyAdaptive.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(25),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            )
          else ...[
            Expanded(
              child: Text(
                'Hábitos',
                style: TextStyle(
                  color: navy,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Material(
              color: HealthyAdaptive.surface,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Buscar hábitos',
                onPressed: () {
                  setState(() => searching = true);
                },
                icon: Icon(Icons.search_rounded, color: navy, size: 25),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _categoryGrid() {
    const cats = [
      ('Alimentación', Icons.restaurant_rounded),
      ('Hidratación', Icons.water_drop_rounded),
      ('Energía', Icons.bolt_rounded),
      ('Bienestar', Icons.favorite_rounded),
    ];
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _categoryButton(cats[0].$1, cats[0].$2)),
            const SizedBox(width: 10),
            Expanded(child: _categoryButton(cats[1].$1, cats[1].$2)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _categoryButton(cats[2].$1, cats[2].$2)),
            const SizedBox(width: 10),
            Expanded(child: _categoryButton(cats[3].$1, cats[3].$2)),
          ],
        ),
        if (selectedCategory != 'Todos')
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() => selectedCategory = 'Todos');
              },
              icon: const Icon(Icons.close_rounded, size: 16),
              label: const Text('Mostrar todas las categorías'),
              style: TextButton.styleFrom(foregroundColor: greenDark),
            ),
          ),
      ],
    );
  }

  Widget _categoryButton(String category, IconData icon) {
    final selected = selectedCategory == category;
    final color = categoryInk(category);
    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: () {
        setState(() {
          selectedCategory = selected ? 'Todos' : category;
        });
      },
      child: AnimatedContainer(
        duration: HealthyVisualEffects.duration(context, const Duration(milliseconds: 180)),
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: categoryBg(category),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: selected ? color : HealthyAdaptive.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: navy,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: color, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _difficultyFilter() {
    const difficulties = ['Todos', 'Sencillo', 'Moderado', 'Difícil'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dificultad',
          style: TextStyle(
            color: navy,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              difficulties.map((difficulty) {
                final selected = selectedDifficulty == difficulty;
                return ChoiceChip(
                  label: Text(difficulty),
                  selected: selected,
                  onSelected: (_) {
                    setState(() {
                      selectedDifficulty = difficulty;
                    });
                  },
                  selectedColor: HealthyAdaptive.mint,
                  backgroundColor: HealthyAdaptive.surface,
                  labelStyle: TextStyle(
                    color: selected ? HealthyAdaptive.text : muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide(color: selected ? green : border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                );
              }).toList(),
        ),
      ],
    );
  }

  Widget _sectionHeader(String title, String trailing) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: navy,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (trailing.isNotEmpty)
          Text(
            trailing,
            style: TextStyle(
              color: greenDark,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
      ],
    );
  }

  Widget _activeCard(_ActiveHabitEntry entry) {
    final habit = entry.habit;
    final attempt = entry.attempt;
    final color = categoryInk(habit.category);
    final done = attempt.hasReachedGoal;
    final remaining = (attempt.target - attempt.progress).clamp(
      0,
      attempt.target,
    );
    return HealthyMotionCard(
      key: ValueKey('active-habit-${habit.id}'),
      child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 17),
      decoration: BoxDecoration(
        color: categoryBg(habit.category),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: HealthyAdaptive.border, width: 1.5),
        boxShadow: HealthyVisualEffects.allowDecorativeShadows
            ? [BoxShadow(color: color.withValues(alpha: 0.08), blurRadius: 15, offset: const Offset(0, 6))]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HealthyAdaptive.isCosmos
                  ? CosmosOrbitingIcon(
                      icon: categoryIcon(habit.category), size: 19)
                  : Icon(categoryIcon(habit.category), color: color, size: 17),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  habit.category.toUpperCase(),
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: HealthyAdaptive.yellow,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '+${habit.xp} XP',
                  style: TextStyle(
                    color: HealthyAdaptive.isCosmos
                        ? CosmosPalette.text : const Color(0xFF9B7415),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            habit.title,
            style: TextStyle(
              color: navy,
              fontSize: 22,
              height: 1.18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            habit.subtitle,
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 15),
          _generalProgress(
            attempt.progress,
            attempt.target,
            color,
            habit.category,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '${attempt.progress} de ${attempt.target} sesiones',
                style: TextStyle(
                  color: navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  done ? '¡Meta alcanzada!' : 'Faltan $remaining sesiones',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            height: 51,
            child: ElevatedButton.icon(
              onPressed: done ? null : () => _abrirRegistroHabito(entry),
              icon: Icon(
                done ? Icons.check_circle_rounded : Icons.add_rounded,
                size: 21,
              ),
              label: Text(
                done ? 'Hábito completado' : 'Registrar sesión',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFDDE9E4),
                disabledForegroundColor: greenDark,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(17),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            children: [
              TextButton.icon(
                key: ValueKey('share-habit-${habit.id}'),
                onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) =>
                    HabitosEnParejaScreen(initialHabitId: habit.id))),
                icon: const Icon(Icons.people_alt_outlined, size: 17),
                label: const Text('En pareja'),
              ),
              TextButton.icon(
                onPressed: saving ? null : () => _confirmCancelHabit(entry),
                icon: const Icon(Icons.cancel_outlined, size: 17),
                label: const Text('Abandonar hábito'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFAD5151),
                ),
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _generalProgress(
    int progress,
    int target,
    Color color,
    String category,
  ) {
    final safeTarget = target.clamp(1, 10);
    return Column(
      children: [
        Row(
          children: List.generate(safeTarget, (index) {
            final completed = index < progress;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: index == safeTarget - 1 ? 0 : 6,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 39,
                  decoration: BoxDecoration(
                    color:
                        completed
                            ? color.withValues(alpha: 0.18)
                            : Colors.white.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color:
                          completed
                              ? color.withValues(alpha: 0.35)
                              : Colors.white,
                    ),
                  ),
                  child: Icon(
                    completed ? categoryIcon(category) : Icons.circle_outlined,
                    color: completed ? color : const Color(0xFFB8C8C3),
                    size: 19,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: HealthyAdaptive.isCosmos
              ? CosmosEnergyBar(
                  value: target > 0 ? progress / target : 0,
                  height: 7,
                )
              : LinearProgressIndicator(
                  value: target > 0 ? (progress / target).clamp(0.0, 1.0) : 0,
                  minHeight: 7,
                  backgroundColor: HealthyAdaptive.surface,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
        ),
      ],
    );
  }

  Widget _recommendationCard(Habit habit) {
    final unlocked = _isUnlocked(habit);
    final hasSlot = active.length < habitSlots;
    final canAdd = unlocked && hasSlot && !saving;
    final color = categoryInk(habit.category);
    final buttonText = !unlocked ? 'Bloqueado'
        : !hasSlot ? 'Sin espacio'
        : saving ? 'Guardando' : 'Agregar';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: categoryBg(habit.category),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(categoryIcon(habit.category), color: color, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(habit.title, maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: navy, fontSize: 14,
                      fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text('${habit.category} · ${habit.difficulty}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: muted, fontSize: 11)),
                const SizedBox(height: 5),
                Text('${habit.target} sesiones',
                  style: TextStyle(color: navy, fontSize: 12,
                      fontWeight: FontWeight.w700)),
                if (!canAdd && !saving) ...[
                  const SizedBox(height: 4),
                  Text(!unlocked
                      ? 'Consulta los requisitos de desbloqueo'
                      : 'Libera un espacio para agregarlo',
                      style: TextStyle(color: muted, fontSize: 10)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: ValueKey('add-habit-${habit.id}'),
            onPressed: canAdd ? () => _confirmAddHabit(habit) : null,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 38),
              textStyle: const TextStyle(fontSize: 11,
                  fontWeight: FontWeight.w800),
            ),
            child: Text(buttonText),
          ),
        ],
      ),
    );
  }

  Widget _empty(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Icon(Icons.spa_outlined, color: green, size: 30),
          const SizedBox(height: 9),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 12, height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _encouragement() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HealthyAdaptive.mint,
        borderRadius: BorderRadius.circular(19),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.spa_outlined, color: greenDark, size: 25),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'No necesitas hacerlo todo hoy. '
              'Empieza con un hábito, repítelo y hazlo tuyo.',
              style: TextStyle(color: muted, fontSize: 12, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
