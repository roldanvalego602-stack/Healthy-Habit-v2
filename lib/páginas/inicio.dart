import 'dart:async';
import 'perfil/profile_avatar.dart';
import '../tema/healthy_profile_presentation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../tema/healthy_theme.dart';
import '../tema/cosmos_theme_sync.dart';
import '../tema/cosmos_theme.dart';
import '../tema/healthy_magic_guide.dart';
import '../guia/guide_target.dart';
import '../servicios/healthy_retro_sound_service.dart';
import '../servicios/healthy_voice_guide.dart';
import '../tema/healthy_coin.dart';
import '../tema/healthy_motion.dart';
import '../tema/healthy_visual_mode.dart';
import '../tema/healthy_celebration.dart';
import 'package:healthy_habit/páginas/ranking_screen.dart';

import 'habitos/habits_screen.dart';
import 'habitos/registrar_habito_screen.dart';
import 'habitos/healthy_vision_demo_screen.dart';
import 'tienda/store_screen.dart';
import 'tienda/healthy_mascot_live.dart';
import 'niveles/camino_niveles_screen.dart';
import 'niveles/levels_system.dart';
import 'perfil/profile_screen.dart';
import 'catalogo/catalogo_screen.dart';
import 'chatbot/nutrichat.dart';
import 'notifications_screen.dart';
import 'perfil/social_notification_bell.dart';
import 'logros/logros_screen.dart';
import 'logros/logros_service.dart';
import 'logros/logro_insignia.dart';
import 'estadisticas/progreso_screen.dart';
import 'estadisticas/daily_streak_screen.dart';
import '../servicios/daily_streak_display.dart';
import '../servicios/streak_notice_policy.dart';
import '../servicios/healthy_reminders_service.dart';
import '../servicios/beta_habit_gateway.dart';
import 'healthy_interests_onboarding.dart';
import 'home_section_preferences.dart';
import '../tema/healthy_streak_art.dart';

// Firebase se inicializa realmente en lib/main.dart.
void main() => runApp(const HabitTrackerApp());

class HabitTrackerApp extends StatelessWidget {
  const HabitTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      builder: (context, child) => CosmosThemeSync(
        child: CosmosAppScene(child: child ?? const SizedBox.shrink()),
      ),
      debugShowCheckedModeBanner: false,
      title: 'Healthy Habit',
      theme: HealthyThemes.light(),
      darkTheme: HealthyThemes.dark(),
      themeMode: HealthyThemeController.instance.mode,
      home: const HomeScreen2(),
    );
  }
}

class AppColors {
  static Color get primaryGreen => HealthyAdaptive.accent;
  static Color get darkGreenCard => HealthyAdaptive.isDark ? const Color(0xFF19453A) : const Color(0xFF143834);
  static Color get textDark => HealthyAdaptive.text;
  static Color get textGrey => HealthyAdaptive.muted;
  static Color get yellowCard => HealthyAdaptive.yellow;
  static Color get blueWaterCard => HealthyAdaptive.water;
  static Color get purpleCard => HealthyAdaptive.lavender;
  static Color get mintCard => HealthyAdaptive.mint;
  static Color get page => HealthyAdaptive.background;
}

int _number(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? fallback;
}

class HomeScreen2 extends StatefulWidget {
  const HomeScreen2({super.key});

  @override
  State<HomeScreen2> createState() => _HomeScreen2State();
}

class _HomeScreen2State extends State<HomeScreen2>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _claimingStreak = false;
  String? _streakMessage;
  String? _hiddenStreakDay;
  bool? _betaAutorizado;
  String? _betaAccesoError;

  Future<void> _consultarAccesoBeta() async {
    if (!BetaHabitGateway.enabled) { return; }
    try {
      final permitido = await const BetaInvitationClient().autorizado();
      if (mounted) { setState(() {
        _betaAutorizado = permitido;
        _betaAccesoError = null;
      }); }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) { setState(() {
        _betaAutorizado = null;
        _betaAccesoError = error.code == 'not-found'
            ? 'La verificación de invitaciones beta aún no está publicada.'
            : 'No se pudo comprobar el acceso beta: ${error.message ?? error.code}';
      }); }
    } catch (_) {
      if (mounted) { setState(() {
        _betaAutorizado = null;
        _betaAccesoError = 'No se pudo consultar tu acceso beta. Revisa la conexión.';
      }); }
    }
  }

  Future<void> _mostrarInvitacionBeta() async {
    // El diálogo posee y libera su controlador. No desechar el TextField
    // desde Home mientras Navigator aún termina su transición de salida.
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _BetaInvitationDialog(),
    );
    if (!mounted || accepted != true) return;
    await _consultarAccesoBeta();
    if (!mounted) return;
    HealthyNotice.show(context, 'Acceso beta verificado.');
  }

  late final FirebaseFirestore _db;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _reactionSubscription;
  bool _reactionStreamInitialized = false;
  bool _showingDailyStreak = false;
  bool _onboardingChecked = false;
  late final DateTime _reactionListenerStartedAt = DateTime.now();

  /// Mensaje informativo al abrir por primera vez en el día. No concede
  /// recompensas ni depende de notificaciones push.
  Future<void> _showDailyStreakMessage(
    String uid, Map<String, dynamic> profile,
  ) async {
    if (_showingDailyStreak || !mounted) return;
    final status = StreakNoticePolicy.status(profile);
    if (status == StreakNoticeStatus.unknown) return;
    final today = StreakNoticePolicy.todayKey(profile);
    if (today == null) return;
    final lastDay = (profile['serverLastStreakDay'] ??
        profile['lastStreakDate'] ?? '').toString();
    final key = status == StreakNoticeStatus.lost
        ? 'hh_streak_lost_${uid}_$lastDay'
        : status == StreakNoticeStatus.inactive
            ? 'hh_streak_new_user_$uid'
            : 'hh_streak_welcome_${uid}_$today';
    _showingDailyStreak = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(key) == true || !mounted ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        return;
      }
      // Se marca una sola vez antes de emitir el mensaje.
      await prefs.setBool(key, true);
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != uid) return;
      final art = HealthyStreakArt.fromProfile(profile);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
        content: Row(children: [
          HealthyStreakMascot(state: art, size: 58),
          const SizedBox(width: 10),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(StreakNoticePolicy.title(status),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(StreakNoticePolicy.message(status)),
            ],
          )),
        ]),
        action: SnackBarAction(
          label: 'Ver',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const DailyStreakScreen(),
            ),
          ),
        ),
      ));
    } catch (error) {
      debugPrint('Mensaje de racha: $error');
    } finally {
      _showingDailyStreak = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(HealthyRemindersService.instance.refreshForCurrentUser());
    }
  }

  // Sólo avisa por documentos NUEVOS después de establecer el listener.
  // Las reacciones antiguas siguen disponibles en Notificaciones.
  void _watchLiveReactions() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    _reactionSubscription = _db.collection('interactions')
        .where('toUid', isEqualTo: uid)
        .snapshots().listen((snapshot) {
      if (!_reactionStreamInitialized) {
        _reactionStreamInitialized = true;
        return;
      }
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != uid) return;
      final newReactions = snapshot.docChanges.where((change) {
        if (change.type != DocumentChangeType.added ||
            change.doc.metadata.hasPendingWrites) {
          return false;
        }
        final item = change.doc.data();
        final timestamp = item?['createdAt'];
        return item != null && item['tipo'] == 'reaccion' &&
            item['leido'] == false &&
            timestamp is Timestamp &&
            timestamp.toDate().isAfter(_reactionListenerStartedAt);
      }).toList();
      if (newReactions.isEmpty) return;
      final reaction = newReactions.last.doc.data()!;
      final emoji = reaction['emoji']?.toString() ?? '👏';
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(newReactions.length == 1
            ? 'Recibiste una reacción $emoji de un amigo'
            : 'Recibiste ${newReactions.length} reacciones nuevas'),
        action: SnackBarAction(
          label: 'Ver',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const NotificationsScreen(),
            ),
          ),
        ),
      ));
    }, onError: (Object error) {
      debugPrint('Avisos sociales: no se pudo escuchar Firestore: $error');
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reactionSubscription?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _db = FirebaseFirestore.instanceFor(
      app: Firebase.app(),
      databaseId: 'default',
    );
    _watchLiveReactions();
    if (BetaHabitGateway.enabled) unawaited(_consultarAccesoBeta());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _onboardingChecked) return;
      _onboardingChecked = true;
      await HealthyInterestsOnboarding.showIfNeeded(context);
    });
  }

  Future<void> _claimBetaStreak(String day) async {
    if (_claimingStreak || !BetaHabitGateway.enabled) return;
    setState(() {
      _claimingStreak = true;
      _streakMessage = null;
    });
    try {
      final result = await FirebaseFunctions.instanceFor(
        app: Firebase.app(), region: 'us-central1',
      ).httpsCallable('claimDailyStreakRewardBeta')
          .call<Map<String, dynamic>>({'day': day});
      if (!mounted) return;
      final amount = _number(result.data['coinsAwarded']);
      HealthyNotice.show(context, result.data['alreadyClaimed'] == true
          ? 'Esta recompensa ya estaba reclamada.'
          : '¡Racha recompensada! +$amount Habit Coins.');
      unawaited(HealthyVoiceGuide.instance.speak(
        result.data['alreadyClaimed'] == true
            ? 'Tu recompensa diaria ya estaba reclamada.'
            : 'Recompensa de racha confirmada. $amount Habit Coins.',
      ));
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _streakMessage =
          error.message ?? 'No se pudo verificar el premio.');
    } catch (_) {
      if (mounted) setState(() => _streakMessage =
          'Sin conexión con el servidor. No se otorgaron monedas.');
    } finally {
      if (mounted) setState(() => _claimingStreak = false);
    }
  }

  Widget _floatingStreakReward() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || !BetaHabitGateway.enabled) {
      return const SizedBox.shrink();
    }
    final userRef = _db.collection('users').doc(uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: userRef.snapshots(),
      builder: (context, profile) {
        if (!profile.hasData || profile.data!.metadata.isFromCache) {
          return const SizedBox.shrink();
        }
        final data = profile.data!.data();
        final day = data?['serverLastStreakDay'];
        if (day is! String || _hiddenStreakDay == day ||
            (day.length != 10 ||
             !RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}').hasMatch(day))) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: userRef.collection('daily_streak_days').doc(day).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData || snapshot.data!.metadata.isFromCache) {
              return const SizedBox.shrink();
            }
            final reward = snapshot.data!.data();
            if (reward == null || reward['claimed'] != false ||
                reward['verifiedAt'] == null || reward['day'] != day) {
              return const SizedBox.shrink();
            }
            final amount = _number(reward['rewardCoins']);
            final streak = _number(reward['streak']);
            if (amount < 1 || streak < 1) return const SizedBox.shrink();
            return Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(20),
              color: HealthyAdaptive.surface,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const Icon(Icons.local_fire_department_rounded,
                        color: Color(0xFFE88D22), size: 28),
                      const SizedBox(width: 7),
                      Expanded(child: Text('¡Racha de $streak días!',
                        style: const TextStyle(fontWeight: FontWeight.w900))),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Reclamar después',
                        onPressed: () => setState(
                          () => _hiddenStreakDay = day),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text('Recompensa verificada: +$amount Habit Coins',
                      style: const TextStyle(fontSize: 12)),
                    if (_streakMessage != null)
                      Text(_streakMessage!,
                        style: TextStyle(fontSize: 11,
                          color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 6),
                    FilledButton.icon(
                      key: const ValueKey('beta-streak-claim-floating'),
                      onPressed: _claimingStreak
                          ? null : () => _claimBetaStreak(day),
                      icon: const Icon(Icons.redeem_rounded, size: 18),
                      label: Text(_claimingStreak ? 'Verificando…' : 'Recoger premio'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // NAVEGACIÓN PRINCIPAL
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      _home(),
      const HabitsScreen(),
      const StoreScreen(),
      const CatalogoScreen(),
      const ProfileScreen(),
    ];

    const labels = ['Inicio', 'Hábitos', 'Tienda', 'Catálogo', 'Perfil'];

    const icons = [
      Icons.home_outlined,
      Icons.track_changes_outlined,
      Icons.storefront_outlined,
      Icons.menu_book_outlined,
      Icons.person_outline_rounded,
    ];
    const selectedIcons = [
      Icons.home_rounded,
      Icons.track_changes_rounded,
      Icons.storefront_rounded,
      Icons.menu_book_rounded,
      Icons.person_rounded,
    ];

    return Scaffold(
      backgroundColor: AppColors.page,
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HealthyMagicGuideButton(
            section: const ['inicio', 'habitos', 'tienda', 'catalogo', 'perfil']
                [_selectedIndex]),
          const SizedBox(width: 8),
          ValueListenableBuilder<bool>(
            valueListenable: HealthyVoiceGuide.instance.enabled,
            builder: (context, enabled, _) => enabled
                ? FloatingActionButton.small(
                    heroTag: 'healthy-reader',
                    tooltip: 'Leer pantalla de Healthy Habit',
                    onPressed: () => HealthyVoiceGuide.instance.readSection(
                      const ['inicio', 'habitos', 'tienda', 'catalogo', 'perfil']
                          [_selectedIndex]),
                    child: const Icon(Icons.record_voice_over_rounded),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.miniStartFloat,
      body: Stack(children: [
        const Positioned.fill(
          child: HealthyAmbientBackdrop(density: .55)),
        SafeArea(child: Column(children: [
        if (BetaHabitGateway.enabled &&
            (_betaAutorizado == false || _betaAccesoError != null))
          MaterialBanner(
            content: Text(_betaAccesoError ??
                'Tu cuenta necesita una invitación para utilizar '
                'hábitos, tienda y recompensas de la beta.'),
            leading: const Icon(Icons.lock_outline),
            actions: [
              TextButton(
                onPressed: _consultarAccesoBeta,
                child: const Text('Revisar'),
              ),
              TextButton(
                onPressed: _mostrarInvitacionBeta,
                child: const Text('Ingresar código'),
              ),
            ],
          ),
        Expanded(child: HealthyPageSwitch(
          index: _selectedIndex, child: screens[_selectedIndex],
        )),
      ])),
      if (BetaHabitGateway.enabled)
        Positioned(
          right: 12, bottom: 16,
          width: MediaQuery.sizeOf(context).width < 360 ? 220 : 265,
          child: _floatingStreakReward(),
        ),
      ]),
      bottomNavigationBar: KeyedSubtree(
        key: HealthyGuideTargets.mainNavigation,
        child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: HealthyAdaptive.surface,
            border: Border(top: BorderSide(color: HealthyAdaptive.border)),
          ),
          child: Row(
            children: List.generate(
              5,
              (i) => Expanded(
                child: Semantics(
                selected: _selectedIndex == i,
                button: true,
                label: labels[i],
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (_selectedIndex != i) {
                      HealthyRetroSoundService.play('tap');
                      setState(() => _selectedIndex = i);
                      unawaited(HealthyVoiceGuide.instance.readSection(
                        const ['inicio', 'habitos', 'tienda', 'catalogo', 'perfil'][i],
                      ));
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 230),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: HealthyAdaptive.isCosmos &&
                                    i == _selectedIndex
                                ? const LinearGradient(colors: [
                                    Color(0x884266C5), Color(0x775D368E),
                                  ])
                                : null,
                            border: HealthyAdaptive.isCosmos &&
                                    i == _selectedIndex
                                ? Border.all(
                                    color: CosmosPalette.cyan.withValues(
                                      alpha: .55))
                                : null,
                          ),
                          child: AnimatedSwitcher(
                            duration: HealthyVisualEffects.duration(
                              context, const Duration(milliseconds: 190)),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(
                                  scale: Tween<double>(
                                    begin: .86, end: 1).animate(animation),
                                  child: FadeTransition(
                                    opacity: animation, child: child)),
                            child: Icon(
                              i == _selectedIndex
                                  ? selectedIcons[i] : icons[i],
                              key: ValueKey('nav-icon-$i-${_selectedIndex == i}'),
                              color: i == _selectedIndex
                                  ? AppColors.primaryGreen
                                  : AppColors.textGrey,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                i == _selectedIndex
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                            color:
                                i == _selectedIndex
                                    ? AppColors.primaryGreen
                                    : AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
      ),
    );
  }

  // --------------------------------------------------
  // DATOS DE INICIO
  // --------------------------------------------------

  Widget _home() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('No se encontró sesión de usuario.'));
    }

    final userRef = _db.collection('users').doc(user.uid);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: userRef.snapshots(includeMetadataChanges: true),
      builder: (context, profile) {
        if (profile.hasError) {
          return const Center(child: Text('No se pudo cargar tu perfil.'));
        }

        if (!profile.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = profile.data?.data() ?? <String, dynamic>{};
        if (!profile.data!.metadata.isFromCache) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_showDailyStreakMessage(user.uid, data));
          });
        }

        final name = (data['name'] ?? user.displayName ?? 'Usuario').toString();

        final photo = HealthyProfilePresentation.photoUrl(data) ??
            (HealthyProfilePresentation.avatarPreset(data) == 'foto'
                ? user.photoURL : null);
        final avatarPreset = HealthyProfilePresentation.avatarPreset(data);

        final xp =
            _number(
              data['xp'] ?? data['currentXp'],
            ).clamp(0, 1000000000).toInt();

        // CAMBIO IMPORTANTE:
        // El nivel visible depende solamente de XP.
        final level = LevelSystem.fromXp(xp).number;

        final streak = DailyStreakDisplay.current(data);

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: userRef.collection('user_habits')
              .snapshots(includeMetadataChanges: true),
          builder: (context, habits) {
            if (habits.hasError) {
              return const Center(
                child: Text('No se pudieron cargar tus hábitos.'),
              );
            }

            if (!habits.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            return _HomeContent(
              key: ValueKey(user.uid),
              name: name,
              photoUrl: photo,
              avatarPreset: avatarPreset,
              xp: xp,
              level: level,
              fromCache: profile.data!.metadata.isFromCache ||
                  habits.data!.metadata.isFromCache,
              streak: streak,
              streakArtState: HealthyStreakArt.fromProfile(data),
              habits: habits.data!.docs,
              userRef: userRef,
              coins: _number(data['habitCoins']),
              onHabits: () {
                setState(() {
                  _selectedIndex = 1;
                });
              },
              onProfile: () {
                setState(() {
                  _selectedIndex = 4;
                });
              },
              onStore: () {
                setState(() {
                  _selectedIndex = 2;
                });
              },
            );
          },
        );
      },
    );
  }
}

// ====================================================
// CONTENIDO DE LA PÁGINA DE INICIO
// ====================================================

class _HomeContent extends StatelessWidget {
  // Seguimiento compartido entre reconstrucciones de la tarjeta Inicio.
  // La primera instantánea establece el historial; solo nuevos IDs suenan.
  static String? _logrosAudioUid;
  static Set<String>? _logrosAudioConocidos;

  const _HomeContent({
    super.key,
    required this.name,
    required this.photoUrl,
    required this.avatarPreset,
    required this.xp,
    required this.level,
    required this.fromCache,
    required this.streak,
    required this.streakArtState,
    required this.habits,
    required this.onHabits,
    required this.userRef,
    required this.coins,
    required this.onProfile,
    required this.onStore,
  });

  final String name;
  final String? photoUrl;
  final String avatarPreset;

  final int xp;
  final int level;
  final bool fromCache;
  final int streak;
  final HealthyStreakArtState streakArtState;
  final int coins;

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> habits;

  final VoidCallback onHabits;
  final VoidCallback onProfile;
  final VoidCallback onStore;

  final DocumentReference<Map<String, dynamic>> userRef;

  @override
  Widget build(BuildContext context) {
    final active =
        habits.where((h) => h.data()['latestStatus'] == 'inProgress').toList();

    final completed =
        habits.where((h) => h.data()['latestStatus'] == 'completed').length;

    final mission = active.isEmpty ? null : active.first;

    final total =
        habits.where((h) {
          final status = h.data()['latestStatus'];

          return status == 'inProgress' || status == 'completed';
        }).length;

    return HomeSectionPreferences(
      userId: userRef.id,
      builder: (context, visible, configure) => SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HealthyCachedDataNotice(fromCache: fromCache),
          if (fromCache) const SizedBox(height: 11),
          // ENCABEZADO
          KeyedSubtree(
            key: HealthyGuideTargets.homeHeader,
            child: Row(
            children: [
              Image.asset(
                'assets/logo/logo.png',
                width: 38,
                height: 38,
                errorBuilder:
                    (_, __, ___) =>
                        Icon(Icons.eco, color: AppColors.primaryGreen),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Healthy Habit',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              SocialNotificationBell(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 7),
              IconButton(
                key: const ValueKey('home-customize-button'),
                tooltip: 'Personalizar Inicio',
                onPressed: configure,
                icon: const Icon(Icons.tune_rounded),
              ),
              Tooltip(
                message: 'Abrir mi perfil',
                child: InkWell(
                  onTap: onProfile,
                  borderRadius: BorderRadius.circular(30),
                  child: HealthyProfileAvatar(
                    photoUrl: photoUrl,
                    preset: avatarPreset,
                    size: 44,
                  ),
                ),
              ),
            ],
          ),
          ),

          const SizedBox(height: 18),

          Text(
            '¡Hola, $name!',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
            ),
          ),

          Text(
            'Continúa con tus hábitos de hoy.',
            style: TextStyle(color: AppColors.textGrey),
          ),

          const SizedBox(height: 14),

          // HABIT COINS
          if (visible.contains('coins')) KeyedSubtree(
            key: HealthyGuideTargets.homeCoins,
            child: Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const HealthyCoinIcon(size: 23),
              label: Text('$coins Habit Coins · Ir a tienda'),
              onPressed: onStore,
            ),
          ),
          ),

          const SizedBox(height: 14),

          // NIVEL CALCULADO DESDE XP
          if (visible.contains('level')) RepaintBoundary(
            key: HealthyGuideTargets.homeLevel,
            child: _levelCard(),
          ),

          const SizedBox(height: 12),

          // CAMINO DE NIVELES
          if (visible.contains('level_path')) SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CaminoNivelesScreen(xp: xp),
                  ),
                );
              },
              icon: const Icon(Icons.route_rounded),
              label: const Text('Ver mi camino de niveles'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkGreenCard,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ESTADÍSTICAS RÁPIDAS
          if (visible.contains('stats')) Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('open-daily-streak'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const DailyStreakScreen(),
                    ),
                  ),
                  child: _stat(
                    Icons.local_fire_department,
                    '$streak días',
                    'Racha actual',
                    AppColors.yellowCard,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(
                  Icons.check_circle_outline,
                  '$completed / $total',
                  'Hábitos completados',
                  HealthyAdaptive.surfaceAlt,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ESTADÍSTICAS Y PROGRESO
          if (visible.contains('progress')) SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProgresoScreen()),
                );
              },
              icon: const Icon(Icons.insights_rounded),
              label: const Text('Ver mis estadísticas y progreso'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryGreen,
                side: BorderSide(color: AppColors.primaryGreen),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // RANKING GLOBAL
          if (visible.contains('ranking')) SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RankingScreen()),
                );
              },
              icon: const Icon(Icons.emoji_events_rounded),
              label: const Text('Ver ranking de usuarios'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkGreenCard,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Accesos rápidos a los tres pasos centrales del recorrido.
          if (visible.contains('shortcuts')) _demoJourney(context),

          const SizedBox(height: 24),

          // MISIÓN DEL DÍA
          if (visible.contains('mission')) Row(
            children: [
              Expanded(
                child: Text(
                  'Tu misión de hoy',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              TextButton(onPressed: onHabits, child: const Text('Ver hábitos')),
            ],
          ),

          const SizedBox(height: 10),

          if (visible.contains('mission')) _mission(context, mission),

          const SizedBox(height: 16),

          if (visible.contains('achievements')) _achievement(context),

          const SizedBox(height: 16),

          if (visible.contains('mascot')) _mascot(context),
        ],
      ),
    ),
    );
  }

  // --------------------------------------------------
  // TARJETA DE NIVEL Y XP
  // --------------------------------------------------

  Widget _levelCard() {
    final current = LevelSystem.fromXp(xp);
    final next = LevelSystem.nextLevel(xp);

    final progress = LevelSystem.progress(xp);
    final remaining = LevelSystem.remainingXp(xp);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: HealthyAdaptive.isCosmos
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF263F89), Color(0xFF4A2668), Color(0xFF10162E)],
              )
            : const LinearGradient(
                colors: [Color(0xFF0F3832), Color(0xFF1E4D44)],
              ),
        border: HealthyAdaptive.isCosmos
            ? Border.all(color: const Color(0xFF79DFF8).withValues(alpha: .65))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HealthyLevelMedallion(
                level: current, size: 70, current: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TU NIVEL ACTUAL',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'RANGO ${LevelSystem.prestigeName(current.number).toUpperCase()}',
                      style: const TextStyle(
                        color: Color(0xFFFFDF97),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      current.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 17),

          Text(
            '$xp XP acumulados',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 8),
          if (next != null) ...[
            Text(
              '${LevelSystem.xpEarnedThisLevel(xp)}'
              '/${LevelSystem.xpNeededThisLevel(xp)} XP del nivel',
              style: const TextStyle(color: Colors.white70,
                  fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: HealthyAdaptive.isCosmos
                ? CosmosEnergyBar(value: progress, height: 8)
                : LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen),
                  ),
          ),

          const SizedBox(height: 9),

          Text(
            next == null
                ? '¡Alcanzaste el último nivel disponible!'
                : 'Faltan $remaining XP para '
                    'nivel ${next.number}: ${next.name}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),

          if (next != null) ...[
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              children: [
                const Text('Próxima recompensa prevista:',
                  style: TextStyle(color: Color(0xFFFFE49A),
                    fontSize: 12, fontWeight: FontWeight.w700)),
                HealthyCoinAmount(amount: '${next.rewardCoins}',
                  size: 18, suffix: ' Habit Coins',
                  style: const TextStyle(color: Color(0xFFFFE49A),
                    fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------
  // HERRAMIENTAS DE DESARROLLO
  // --------------------------------------------------

  // --------------------------------------------------
  // TARJETAS DE ESTADÍSTICAS
  // --------------------------------------------------

  Widget _stat(IconData icon, String value, String caption, Color bg) {
    return HealthyMotionCard(
      enablePress: false,
      child: Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          caption == 'Racha actual'
              ? HealthyStreakMascot(state: streakArtState, size: 49)
              : Icon(icon, color: AppColors.primaryGreen),
          const SizedBox(height: 6),
          caption == 'Racha actual'
              ? HealthyStreakNumber(
                  days: int.tryParse(value.split(' ').first) ?? 0,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                )
              : Text(
                  value,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
          Text(
            caption,
            style: TextStyle(color: AppColors.textGrey, fontSize: 11),
          ),
        ],
      ),
      ),
    );
  }

  // --------------------------------------------------
  // RECORRIDO PRINCIPAL
  // --------------------------------------------------

  Widget _demoJourney(BuildContext context) {
    return Container(
      key: const Key('inicio-recorrido'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        border: Border.all(color: HealthyAdaptive.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tu recorrido saludable',
            style: TextStyle(color: AppColors.textDark,
              fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 5),
          Text('Registra una actividad y observa tus avances.',
            style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.add_task_rounded,
                  title: 'Registrar',
                  subtitle: 'Hábitos',
                  onTap: onHabits,
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: HealthyAdaptive.muted),
              const SizedBox(width: 7),
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.insights_rounded,
                  title: 'Progreso',
                  subtitle: 'Estadísticas',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProgresoScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: HealthyAdaptive.muted),
              const SizedBox(width: 7),
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.emoji_events_rounded,
                  title: 'Logros',
                  subtitle: 'Insignias',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LogrosScreen()),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _journeyAction(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: HealthyAdaptive.surfaceAlt,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 13),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 23, color: HealthyAdaptive.accent),
              const SizedBox(height: 6),
              Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textDark,
                  fontSize: 12, fontWeight: FontWeight.w800)),
              Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: HealthyAdaptive.muted, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // MISIÓN DEL DÍA
  // --------------------------------------------------

  Widget _mission(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>>? habit,
  ) {
    if (habit == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: HealthyAdaptive.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            Icon(
              Icons.flag_outlined,
              color: AppColors.primaryGreen,
              size: 40,
            ),
            const SizedBox(height: 10),
            const Text(
              'Todavía no tienes hábitos activos.',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onHabits,
              child: const Text('Explorar hábitos'),
            ),
          ],
        ),
      );
    }

    final data = habit.data();

    final title = (data['title'] ?? data['name'] ?? 'Hábito').toString();

    final category = (data['category'] ?? 'Bienestar').toString();

    // Los intentos anteriores a la sincronización de campos «latest»
    // solamente tienen lastAttemptId. Mantener ambos evita perder el botón.
    final attemptId =
        (data['latestAttemptId'] ?? data['lastAttemptId'] ?? '').toString();

    final progress = _number(data['latestProgress']);

    final target = _number(data['latestTarget'] ?? data['target'], 1)
        .clamp(1, 100000).toInt();

    final fraction = (progress / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: AppColors.blueWaterCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.toUpperCase(),
            style: TextStyle(
              color: AppColors.primaryGreen,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            title,
            style: TextStyle(
              color: AppColors.textDark,
              fontWeight: FontWeight.w900,
              fontSize: 21,
            ),
          ),

          const SizedBox(height: 14),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: Colors.white,
              valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen),
            ),
          ),

          const SizedBox(height: 9),

          Text(
            '$progress de $target sesiones',
            style: TextStyle(color: AppColors.textGrey),
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  attemptId.isEmpty
                      ? onHabits
                      : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => RegistrarHabitoScreen(
                                  habitId: habit.id,
                                  attemptId: attemptId,
                                  habitTitle: title,
                                  category: category,
                                  currentProgress: progress,
                                  goal: target,
                                ),
                          ),
                        );
                      },
              icon: const Icon(Icons.add_rounded),
              label: Text(
                attemptId.isEmpty ? 'Ver hábitos' : 'Registrar sesión',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // LOGROS
  // --------------------------------------------------

  Widget _achievement(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: userRef.collection('achievements').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No se pudieron consultar los logros.'),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final ids = snapshot.data!.docs.map((d) => d.id).toSet();

        // Solo celebrar nuevos documentos confirmados por Firestore.
        // No reproducir el historial completo al abrir Inicio.
        final uidAudio = FirebaseAuth.instance.currentUser?.uid;
        if (_logrosAudioUid != uidAudio) {
          _logrosAudioUid = uidAudio;
          _logrosAudioConocidos = null;
        }
        final confirmados = snapshot.data!.docs
            .where((d) => !d.metadata.hasPendingWrites)
            .map((d) => d.id).toSet();
        if (_logrosAudioConocidos != null && uidAudio != null) {
          final nuevos = confirmados.difference(_logrosAudioConocidos!);
          if (nuevos.isNotEmpty) {
            final primero = nuevos.first;
            unawaited(HealthyRetroSoundService.playConfirmed(
              const ['achievement'],
              eventId: 'logro:$uidAudio:$primero',
            ));
          }
        }
        _logrosAudioConocidos = confirmados;

        final perfil = <String, dynamic>{
          'xp': xp,
          'level': level,
          'currentStreak': streak,
        };

        final completados =
            habits.where((h) => h.data()['latestStatus'] == 'completed').length;

        final siguiente = LogrosService.siguiente(
          perfil,
          habits.length,
          completados,
          ids,
        );

        final progreso =
            siguiente == null
                ? 0
                : LogrosService.progreso(
                  siguiente,
                  perfil,
                  habits.length,
                  completados,
                  ids,
                );

        return Material(
          color: AppColors.purpleCard,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const LogrosScreen()));
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // La portada utiliza la misma insignia que Logros;
                  // su icono y rareza siguen el objetivo actual del usuario.
                  siguiente == null
                      ? const SizedBox.square(
                          dimension: 54,
                          child: Center(
                            child: Icon(Icons.emoji_events_rounded,
                                color: Colors.deepOrange, size: 32),
                          ),
                        )
                      : LogroInsignia(
                          key: ValueKey('inicio-insignia-${siguiente.id}'),
                          rareza: siguiente.rareza,
                          icono: siguiente.icono,
                          desbloqueado: false,
                          size: 54,
                        ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          siguiente == null
                              ? 'COLECCIÓN COMPLETA'
                              : 'PRÓXIMO LOGRO',
                          style: const TextStyle(
                            color: Colors.deepPurple,
                            fontWeight: FontWeight.w900,
                            fontSize: 10,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          siguiente?.nombre ?? '¡Todos los logros conseguidos!',
                          style: TextStyle(
                            color: AppColors.textDark,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          siguiente == null
                              ? 'Consulta tu colección de medallas.'
                              : '${siguiente.descripcion} · '
                                  '${progreso.clamp(0, siguiente.meta)} '
                                  '/ ${siguiente.meta}',
                          style: TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 11,
                          ),
                        ),

                        const SizedBox(height: 6),

                        const Text(
                          'Ver todos los logros',
                          style: TextStyle(
                            color: Colors.deepPurple,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textGrey,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // MASCOTA Y NUTRICHAT
  // --------------------------------------------------

  Widget _mascot(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.mintCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MR. HEALTHY',
                  style: TextStyle(
                    color: AppColors.primaryGreen,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  'Cada pequeño paso cuenta.',
                  style: TextStyle(color: AppColors.textDark),
                ),

                // Fragmento de lore: la pista conduce a la tienda sin
                // revelar la respuesta ni regalar artículos.
                TextButton.icon(
                  key: const Key('inicio-pista-titan'),
                  onPressed: onStore,
                  icon: const Icon(Icons.terrain_rounded, size: 16),
                  label: const Text('Una fuerza duerme tras siete latidos...'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 0),
                    textStyle: const TextStyle(fontSize: 11)),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NutriChatPage()),
                    );
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Chatear'),
                ),
                TextButton.icon(
                    key: const ValueKey('healthy-vision-demo-entry'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HealthyVisionDemoScreen())),
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Probar reconocimiento de imágenes'),
                  ),
              ],
            ),
          ),

          const HealthyMascotLive(size: 72),
        ],
      ),
    );
  }
}


/// Diálogo autocontenido: evita actualizar Home mientras la ruta se desmonta.
/// El controlador de texto vive exactamente lo mismo que el campo.
class _BetaInvitationDialog extends StatefulWidget {
  const _BetaInvitationDialog();

  @override
  State<_BetaInvitationDialog> createState() => _BetaInvitationDialogState();
}

class _BetaInvitationDialogState extends State<_BetaInvitationDialog> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    final code = _controller.text.trim();
    if (!RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(code)) {
      setState(() => _error = 'Introduce los 32 caracteres de tu invitación.');
      return;
    }
    setState(() { _sending = true; _error = null; });
    var completed = false;
    try {
      await const BetaInvitationClient().inscribir(code);
      if (!mounted) return;
      completed = true;
      Navigator.of(context).pop(true);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.code == 'not-found'
            ? 'El servicio de invitación no está disponible.'
            : (error.message ?? 'No se pudo validar la invitación.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          'No se pudo confirmar el acceso. Comprueba tu conexión.');
    } finally {
      if (mounted && !completed) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_sending,
    child: AlertDialog(
      title: const Text('Acceso a la beta'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Introduce el código privado de Healthy Habit. '
                'Hay un máximo de 20 plazas.'),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLength: 32,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              keyboardType: TextInputType.visiblePassword,
              decoration: const InputDecoration(
                labelText: 'Código de invitación',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: _sending
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Activar'),
        ),
      ],
    ),
  );
}
).hasMatch(day)) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: userRef.collection('daily_streak_days').doc(day).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData || snapshot.data!.metadata.isFromCache) {
              return const SizedBox.shrink();
            }
            final reward = snapshot.data!.data();
            if (reward == null || reward['claimed'] != false ||
                reward['verifiedAt'] == null ||
                reward['day'] != day) {
              return const SizedBox.shrink();
            }
            final amount = _number(reward['rewardCoins']);
            final streak = _number(reward['streak']);
            if (amount < 1 || streak < 1) {
              return const SizedBox.shrink();
            }
            return Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(20),
              color: HealthyAdaptive.surface,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const Icon(Icons.local_fire_department_rounded,
                        color: Color(0xFFE88D22), size: 28),
                      const SizedBox(width: 7),
                      Expanded(child: Text('¡Racha de $streak días!',
                        style: const TextStyle(fontWeight: FontWeight.w900))),
                    ]),
                    const SizedBox(height: 4),
                    Text('Recompensa verificada: +$amount Habit Coins',
                      style: const TextStyle(fontSize: 12)),
                    if (_streakMessage != null)
                      Text(_streakMessage!,
                        style: TextStyle(fontSize: 11,
                          color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 6),
                    FilledButton.icon(
                      key: const ValueKey('beta-streak-claim-floating'),
                      onPressed: _claimingStreak
                          ? null : () => _claimBetaStreak(day),
                      icon: const Icon(Icons.redeem_rounded, size: 18),
                      label: Text(_claimingStreak ? 'Verificando…' : 'Recoger premio'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // NAVEGACIÓN PRINCIPAL
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      _home(),
      const HabitsScreen(),
      const StoreScreen(),
      const CatalogoScreen(),
      const ProfileScreen(),
    ];

    const labels = ['Inicio', 'Hábitos', 'Tienda', 'Catálogo', 'Perfil'];

    const icons = [
      Icons.home_outlined,
      Icons.track_changes_outlined,
      Icons.storefront_outlined,
      Icons.menu_book_outlined,
      Icons.person_outline_rounded,
    ];
    const selectedIcons = [
      Icons.home_rounded,
      Icons.track_changes_rounded,
      Icons.storefront_rounded,
      Icons.menu_book_rounded,
      Icons.person_rounded,
    ];

    return Scaffold(
      backgroundColor: AppColors.page,
      floatingActionButton: HealthyMagicGuideButton(
        section: const ['inicio', 'habitos', 'tienda', 'catalogo', 'perfil'][_selectedIndex]),
      floatingActionButtonLocation: FloatingActionButtonLocation.miniStartFloat,
      body: Stack(children: [
        const Positioned.fill(
          child: HealthyAmbientBackdrop(density: .55)),
        SafeArea(child: Column(children: [
        if (BetaHabitGateway.enabled &&
            (_betaAutorizado == false || _betaAccesoError != null))
          MaterialBanner(
            content: Text(_betaAccesoError ??
                'Tu cuenta necesita una invitación para utilizar '
                'hábitos, tienda y recompensas de la beta.'),
            leading: const Icon(Icons.lock_outline),
            actions: [
              TextButton(
                onPressed: _consultarAccesoBeta,
                child: const Text('Revisar'),
              ),
              TextButton(
                onPressed: _mostrarInvitacionBeta,
                child: const Text('Ingresar código'),
              ),
            ],
          ),
        Expanded(child: HealthyPageSwitch(
          index: _selectedIndex, child: screens[_selectedIndex],
        )),
      ])),
      ]),
      bottomNavigationBar: KeyedSubtree(
        key: HealthyGuideTargets.mainNavigation,
        child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: HealthyAdaptive.surface,
            border: Border(top: BorderSide(color: HealthyAdaptive.border)),
          ),
          child: Row(
            children: List.generate(
              5,
              (i) => Expanded(
                child: Semantics(
                selected: _selectedIndex == i,
                button: true,
                label: labels[i],
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (_selectedIndex != i) {
                      HealthyRetroSoundService.play('tap');
                      setState(() => _selectedIndex = i);
                      unawaited(HealthyVoiceGuide.instance.speak(
                        'Sección ${labels[i]}',
                      ));
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 230),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: HealthyAdaptive.isCosmos &&
                                    i == _selectedIndex
                                ? const LinearGradient(colors: [
                                    Color(0x884266C5), Color(0x775D368E),
                                  ])
                                : null,
                            border: HealthyAdaptive.isCosmos &&
                                    i == _selectedIndex
                                ? Border.all(
                                    color: CosmosPalette.cyan.withValues(
                                      alpha: .55))
                                : null,
                          ),
                          child: AnimatedSwitcher(
                            duration: HealthyVisualEffects.duration(
                              context, const Duration(milliseconds: 190)),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(
                                  scale: Tween<double>(
                                    begin: .86, end: 1).animate(animation),
                                  child: FadeTransition(
                                    opacity: animation, child: child)),
                            child: Icon(
                              i == _selectedIndex
                                  ? selectedIcons[i] : icons[i],
                              key: ValueKey('nav-icon-$i-${_selectedIndex == i}'),
                              color: i == _selectedIndex
                                  ? AppColors.primaryGreen
                                  : AppColors.textGrey,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                i == _selectedIndex
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                            color:
                                i == _selectedIndex
                                    ? AppColors.primaryGreen
                                    : AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
      ),
    );
  }

  // --------------------------------------------------
  // DATOS DE INICIO
  // --------------------------------------------------

  Widget _home() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('No se encontró sesión de usuario.'));
    }

    final userRef = _db.collection('users').doc(user.uid);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: userRef.snapshots(includeMetadataChanges: true),
      builder: (context, profile) {
        if (profile.hasError) {
          return const Center(child: Text('No se pudo cargar tu perfil.'));
        }

        if (!profile.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = profile.data?.data() ?? <String, dynamic>{};
        if (!profile.data!.metadata.isFromCache) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_showDailyStreakMessage(user.uid, data));
          });
        }

        final name = (data['name'] ?? user.displayName ?? 'Usuario').toString();

        final photo = HealthyProfilePresentation.photoUrl(data) ??
            (HealthyProfilePresentation.avatarPreset(data) == 'foto'
                ? user.photoURL : null);
        final avatarPreset = HealthyProfilePresentation.avatarPreset(data);

        final xp =
            _number(
              data['xp'] ?? data['currentXp'],
            ).clamp(0, 1000000000).toInt();

        // CAMBIO IMPORTANTE:
        // El nivel visible depende solamente de XP.
        final level = LevelSystem.fromXp(xp).number;

        final streak = DailyStreakDisplay.current(data);

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: userRef.collection('user_habits')
              .snapshots(includeMetadataChanges: true),
          builder: (context, habits) {
            if (habits.hasError) {
              return const Center(
                child: Text('No se pudieron cargar tus hábitos.'),
              );
            }

            if (!habits.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            return _HomeContent(
              key: ValueKey(user.uid),
              name: name,
              photoUrl: photo,
              avatarPreset: avatarPreset,
              xp: xp,
              level: level,
              fromCache: profile.data!.metadata.isFromCache ||
                  habits.data!.metadata.isFromCache,
              streak: streak,
              streakArtState: HealthyStreakArt.fromProfile(data),
              habits: habits.data!.docs,
              userRef: userRef,
              coins: _number(data['habitCoins']),
              onHabits: () {
                setState(() {
                  _selectedIndex = 1;
                });
              },
              onProfile: () {
                setState(() {
                  _selectedIndex = 4;
                });
              },
              onStore: () {
                setState(() {
                  _selectedIndex = 2;
                });
              },
            );
          },
        );
      },
    );
  }
}

// ====================================================
// CONTENIDO DE LA PÁGINA DE INICIO
// ====================================================

class _HomeContent extends StatelessWidget {
  // Seguimiento compartido entre reconstrucciones de la tarjeta Inicio.
  // La primera instantánea establece el historial; solo nuevos IDs suenan.
  static String? _logrosAudioUid;
  static Set<String>? _logrosAudioConocidos;

  const _HomeContent({
    super.key,
    required this.name,
    required this.photoUrl,
    required this.avatarPreset,
    required this.xp,
    required this.level,
    required this.fromCache,
    required this.streak,
    required this.streakArtState,
    required this.habits,
    required this.onHabits,
    required this.userRef,
    required this.coins,
    required this.onProfile,
    required this.onStore,
  });

  final String name;
  final String? photoUrl;
  final String avatarPreset;

  final int xp;
  final int level;
  final bool fromCache;
  final int streak;
  final HealthyStreakArtState streakArtState;
  final int coins;

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> habits;

  final VoidCallback onHabits;
  final VoidCallback onProfile;
  final VoidCallback onStore;

  final DocumentReference<Map<String, dynamic>> userRef;

  @override
  Widget build(BuildContext context) {
    final active =
        habits.where((h) => h.data()['latestStatus'] == 'inProgress').toList();

    final completed =
        habits.where((h) => h.data()['latestStatus'] == 'completed').length;

    final mission = active.isEmpty ? null : active.first;

    final total =
        habits.where((h) {
          final status = h.data()['latestStatus'];

          return status == 'inProgress' || status == 'completed';
        }).length;

    return HomeSectionPreferences(
      userId: userRef.id,
      builder: (context, visible, configure) => SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HealthyCachedDataNotice(fromCache: fromCache),
          if (fromCache) const SizedBox(height: 11),
          // ENCABEZADO
          KeyedSubtree(
            key: HealthyGuideTargets.homeHeader,
            child: Row(
            children: [
              Image.asset(
                'assets/logo/logo.png',
                width: 38,
                height: 38,
                errorBuilder:
                    (_, __, ___) =>
                        Icon(Icons.eco, color: AppColors.primaryGreen),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Healthy Habit',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              SocialNotificationBell(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 7),
              IconButton(
                key: const ValueKey('home-customize-button'),
                tooltip: 'Personalizar Inicio',
                onPressed: configure,
                icon: const Icon(Icons.tune_rounded),
              ),
              Tooltip(
                message: 'Abrir mi perfil',
                child: InkWell(
                  onTap: onProfile,
                  borderRadius: BorderRadius.circular(30),
                  child: HealthyProfileAvatar(
                    photoUrl: photoUrl,
                    preset: avatarPreset,
                    size: 44,
                  ),
                ),
              ),
            ],
          ),
          ),

          const SizedBox(height: 18),

          Text(
            '¡Hola, $name!',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
            ),
          ),

          Text(
            'Continúa con tus hábitos de hoy.',
            style: TextStyle(color: AppColors.textGrey),
          ),

          const SizedBox(height: 14),

          // HABIT COINS
          if (visible.contains('coins')) KeyedSubtree(
            key: HealthyGuideTargets.homeCoins,
            child: Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const HealthyCoinIcon(size: 23),
              label: Text('$coins Habit Coins · Ir a tienda'),
              onPressed: onStore,
            ),
          ),
          ),

          const SizedBox(height: 14),

          // NIVEL CALCULADO DESDE XP
          if (visible.contains('level')) RepaintBoundary(
            key: HealthyGuideTargets.homeLevel,
            child: _levelCard(),
          ),

          const SizedBox(height: 12),

          // CAMINO DE NIVELES
          if (visible.contains('level_path')) SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CaminoNivelesScreen(xp: xp),
                  ),
                );
              },
              icon: const Icon(Icons.route_rounded),
              label: const Text('Ver mi camino de niveles'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkGreenCard,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ESTADÍSTICAS RÁPIDAS
          if (visible.contains('stats')) Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('open-daily-streak'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const DailyStreakScreen(),
                    ),
                  ),
                  child: _stat(
                    Icons.local_fire_department,
                    '$streak días',
                    'Racha actual',
                    AppColors.yellowCard,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(
                  Icons.check_circle_outline,
                  '$completed / $total',
                  'Hábitos completados',
                  HealthyAdaptive.surfaceAlt,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ESTADÍSTICAS Y PROGRESO
          if (visible.contains('progress')) SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProgresoScreen()),
                );
              },
              icon: const Icon(Icons.insights_rounded),
              label: const Text('Ver mis estadísticas y progreso'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryGreen,
                side: BorderSide(color: AppColors.primaryGreen),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // RANKING GLOBAL
          if (visible.contains('ranking')) SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RankingScreen()),
                );
              },
              icon: const Icon(Icons.emoji_events_rounded),
              label: const Text('Ver ranking de usuarios'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkGreenCard,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Accesos rápidos a los tres pasos centrales del recorrido.
          if (visible.contains('shortcuts')) _demoJourney(context),

          const SizedBox(height: 24),

          // MISIÓN DEL DÍA
          if (visible.contains('mission')) Row(
            children: [
              Expanded(
                child: Text(
                  'Tu misión de hoy',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              TextButton(onPressed: onHabits, child: const Text('Ver hábitos')),
            ],
          ),

          const SizedBox(height: 10),

          if (visible.contains('mission')) _mission(context, mission),

          const SizedBox(height: 16),

          if (visible.contains('achievements')) _achievement(context),

          const SizedBox(height: 16),

          if (visible.contains('mascot')) _mascot(context),
        ],
      ),
    ),
    );
  }

  // --------------------------------------------------
  // TARJETA DE NIVEL Y XP
  // --------------------------------------------------

  Widget _levelCard() {
    final current = LevelSystem.fromXp(xp);
    final next = LevelSystem.nextLevel(xp);

    final progress = LevelSystem.progress(xp);
    final remaining = LevelSystem.remainingXp(xp);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: HealthyAdaptive.isCosmos
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF263F89), Color(0xFF4A2668), Color(0xFF10162E)],
              )
            : const LinearGradient(
                colors: [Color(0xFF0F3832), Color(0xFF1E4D44)],
              ),
        border: HealthyAdaptive.isCosmos
            ? Border.all(color: const Color(0xFF79DFF8).withValues(alpha: .65))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HealthyLevelMedallion(
                level: current, size: 70, current: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TU NIVEL ACTUAL',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'RANGO ${LevelSystem.prestigeName(current.number).toUpperCase()}',
                      style: const TextStyle(
                        color: Color(0xFFFFDF97),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      current.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 17),

          Text(
            '$xp XP acumulados',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 8),
          if (next != null) ...[
            Text(
              '${LevelSystem.xpEarnedThisLevel(xp)}'
              '/${LevelSystem.xpNeededThisLevel(xp)} XP del nivel',
              style: const TextStyle(color: Colors.white70,
                  fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: HealthyAdaptive.isCosmos
                ? CosmosEnergyBar(value: progress, height: 8)
                : LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen),
                  ),
          ),

          const SizedBox(height: 9),

          Text(
            next == null
                ? '¡Alcanzaste el último nivel disponible!'
                : 'Faltan $remaining XP para '
                    'nivel ${next.number}: ${next.name}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),

          if (next != null) ...[
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              children: [
                const Text('Próxima recompensa prevista:',
                  style: TextStyle(color: Color(0xFFFFE49A),
                    fontSize: 12, fontWeight: FontWeight.w700)),
                HealthyCoinAmount(amount: '${next.rewardCoins}',
                  size: 18, suffix: ' Habit Coins',
                  style: const TextStyle(color: Color(0xFFFFE49A),
                    fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------
  // HERRAMIENTAS DE DESARROLLO
  // --------------------------------------------------

  // --------------------------------------------------
  // TARJETAS DE ESTADÍSTICAS
  // --------------------------------------------------

  Widget _stat(IconData icon, String value, String caption, Color bg) {
    return HealthyMotionCard(
      enablePress: false,
      child: Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          caption == 'Racha actual'
              ? HealthyStreakMascot(state: streakArtState, size: 49)
              : Icon(icon, color: AppColors.primaryGreen),
          const SizedBox(height: 6),
          caption == 'Racha actual'
              ? HealthyStreakNumber(
                  days: int.tryParse(value.split(' ').first) ?? 0,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                )
              : Text(
                  value,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
          Text(
            caption,
            style: TextStyle(color: AppColors.textGrey, fontSize: 11),
          ),
        ],
      ),
      ),
    );
  }

  // --------------------------------------------------
  // RECORRIDO PRINCIPAL
  // --------------------------------------------------

  Widget _demoJourney(BuildContext context) {
    return Container(
      key: const Key('inicio-recorrido'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        border: Border.all(color: HealthyAdaptive.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tu recorrido saludable',
            style: TextStyle(color: AppColors.textDark,
              fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 5),
          Text('Registra una actividad y observa tus avances.',
            style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.add_task_rounded,
                  title: 'Registrar',
                  subtitle: 'Hábitos',
                  onTap: onHabits,
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: HealthyAdaptive.muted),
              const SizedBox(width: 7),
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.insights_rounded,
                  title: 'Progreso',
                  subtitle: 'Estadísticas',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProgresoScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: HealthyAdaptive.muted),
              const SizedBox(width: 7),
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.emoji_events_rounded,
                  title: 'Logros',
                  subtitle: 'Insignias',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LogrosScreen()),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _journeyAction(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: HealthyAdaptive.surfaceAlt,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 13),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 23, color: HealthyAdaptive.accent),
              const SizedBox(height: 6),
              Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textDark,
                  fontSize: 12, fontWeight: FontWeight.w800)),
              Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: HealthyAdaptive.muted, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // MISIÓN DEL DÍA
  // --------------------------------------------------

  Widget _mission(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>>? habit,
  ) {
    if (habit == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: HealthyAdaptive.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            Icon(
              Icons.flag_outlined,
              color: AppColors.primaryGreen,
              size: 40,
            ),
            const SizedBox(height: 10),
            const Text(
              'Todavía no tienes hábitos activos.',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onHabits,
              child: const Text('Explorar hábitos'),
            ),
          ],
        ),
      );
    }

    final data = habit.data();

    final title = (data['title'] ?? data['name'] ?? 'Hábito').toString();

    final category = (data['category'] ?? 'Bienestar').toString();

    // Los intentos anteriores a la sincronización de campos «latest»
    // solamente tienen lastAttemptId. Mantener ambos evita perder el botón.
    final attemptId =
        (data['latestAttemptId'] ?? data['lastAttemptId'] ?? '').toString();

    final progress = _number(data['latestProgress']);

    final target = _number(data['latestTarget'] ?? data['target'], 1)
        .clamp(1, 100000).toInt();

    final fraction = (progress / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: AppColors.blueWaterCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.toUpperCase(),
            style: TextStyle(
              color: AppColors.primaryGreen,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            title,
            style: TextStyle(
              color: AppColors.textDark,
              fontWeight: FontWeight.w900,
              fontSize: 21,
            ),
          ),

          const SizedBox(height: 14),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: Colors.white,
              valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen),
            ),
          ),

          const SizedBox(height: 9),

          Text(
            '$progress de $target sesiones',
            style: TextStyle(color: AppColors.textGrey),
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  attemptId.isEmpty
                      ? onHabits
                      : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => RegistrarHabitoScreen(
                                  habitId: habit.id,
                                  attemptId: attemptId,
                                  habitTitle: title,
                                  category: category,
                                  currentProgress: progress,
                                  goal: target,
                                ),
                          ),
                        );
                      },
              icon: const Icon(Icons.add_rounded),
              label: Text(
                attemptId.isEmpty ? 'Ver hábitos' : 'Registrar sesión',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // LOGROS
  // --------------------------------------------------

  Widget _achievement(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: userRef.collection('achievements').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No se pudieron consultar los logros.'),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final ids = snapshot.data!.docs.map((d) => d.id).toSet();

        // Solo celebrar nuevos documentos confirmados por Firestore.
        // No reproducir el historial completo al abrir Inicio.
        final uidAudio = FirebaseAuth.instance.currentUser?.uid;
        if (_logrosAudioUid != uidAudio) {
          _logrosAudioUid = uidAudio;
          _logrosAudioConocidos = null;
        }
        final confirmados = snapshot.data!.docs
            .where((d) => !d.metadata.hasPendingWrites)
            .map((d) => d.id).toSet();
        if (_logrosAudioConocidos != null && uidAudio != null) {
          final nuevos = confirmados.difference(_logrosAudioConocidos!);
          if (nuevos.isNotEmpty) {
            final primero = nuevos.first;
            unawaited(HealthyRetroSoundService.playConfirmed(
              const ['achievement'],
              eventId: 'logro:$uidAudio:$primero',
            ));
          }
        }
        _logrosAudioConocidos = confirmados;

        final perfil = <String, dynamic>{
          'xp': xp,
          'level': level,
          'currentStreak': streak,
        };

        final completados =
            habits.where((h) => h.data()['latestStatus'] == 'completed').length;

        final siguiente = LogrosService.siguiente(
          perfil,
          habits.length,
          completados,
          ids,
        );

        final progreso =
            siguiente == null
                ? 0
                : LogrosService.progreso(
                  siguiente,
                  perfil,
                  habits.length,
                  completados,
                  ids,
                );

        return Material(
          color: AppColors.purpleCard,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const LogrosScreen()));
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // La portada utiliza la misma insignia que Logros;
                  // su icono y rareza siguen el objetivo actual del usuario.
                  siguiente == null
                      ? const SizedBox.square(
                          dimension: 54,
                          child: Center(
                            child: Icon(Icons.emoji_events_rounded,
                                color: Colors.deepOrange, size: 32),
                          ),
                        )
                      : LogroInsignia(
                          key: ValueKey('inicio-insignia-${siguiente.id}'),
                          rareza: siguiente.rareza,
                          icono: siguiente.icono,
                          desbloqueado: false,
                          size: 54,
                        ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          siguiente == null
                              ? 'COLECCIÓN COMPLETA'
                              : 'PRÓXIMO LOGRO',
                          style: const TextStyle(
                            color: Colors.deepPurple,
                            fontWeight: FontWeight.w900,
                            fontSize: 10,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          siguiente?.nombre ?? '¡Todos los logros conseguidos!',
                          style: TextStyle(
                            color: AppColors.textDark,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          siguiente == null
                              ? 'Consulta tu colección de medallas.'
                              : '${siguiente.descripcion} · '
                                  '${progreso.clamp(0, siguiente.meta)} '
                                  '/ ${siguiente.meta}',
                          style: TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 11,
                          ),
                        ),

                        const SizedBox(height: 6),

                        const Text(
                          'Ver todos los logros',
                          style: TextStyle(
                            color: Colors.deepPurple,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textGrey,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // MASCOTA Y NUTRICHAT
  // --------------------------------------------------

  Widget _mascot(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.mintCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MR. HEALTHY',
                  style: TextStyle(
                    color: AppColors.primaryGreen,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  'Cada pequeño paso cuenta.',
                  style: TextStyle(color: AppColors.textDark),
                ),

                // Fragmento de lore: la pista conduce a la tienda sin
                // revelar la respuesta ni regalar artículos.
                TextButton.icon(
                  key: const Key('inicio-pista-titan'),
                  onPressed: onStore,
                  icon: const Icon(Icons.terrain_rounded, size: 16),
                  label: const Text('Una fuerza duerme tras siete latidos...'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 0),
                    textStyle: const TextStyle(fontSize: 11)),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NutriChatPage()),
                    );
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Chatear'),
                ),
                TextButton.icon(
                    key: const ValueKey('healthy-vision-demo-entry'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HealthyVisionDemoScreen())),
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Probar reconocimiento de imágenes'),
                  ),
              ],
            ),
          ),

          const HealthyMascotLive(size: 72),
        ],
      ),
    );
  }
}


/// Diálogo autocontenido: evita actualizar Home mientras la ruta se desmonta.
/// El controlador de texto vive exactamente lo mismo que el campo.
class _BetaInvitationDialog extends StatefulWidget {
  const _BetaInvitationDialog();

  @override
  State<_BetaInvitationDialog> createState() => _BetaInvitationDialogState();
}

class _BetaInvitationDialogState extends State<_BetaInvitationDialog> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    final code = _controller.text.trim();
    if (!RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(code)) {
      setState(() => _error = 'Introduce los 32 caracteres de tu invitación.');
      return;
    }
    setState(() { _sending = true; _error = null; });
    var completed = false;
    try {
      await const BetaInvitationClient().inscribir(code);
      if (!mounted) return;
      completed = true;
      Navigator.of(context).pop(true);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.code == 'not-found'
            ? 'El servicio de invitación no está disponible.'
            : (error.message ?? 'No se pudo validar la invitación.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          'No se pudo confirmar el acceso. Comprueba tu conexión.');
    } finally {
      if (mounted && !completed) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_sending,
    child: AlertDialog(
      title: const Text('Acceso a la beta'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Introduce el código privado de Healthy Habit. '
                'Hay un máximo de 20 plazas.'),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLength: 32,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              keyboardType: TextInputType.visiblePassword,
              decoration: const InputDecoration(
                labelText: 'Código de invitación',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: _sending
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Activar'),
        ),
      ],
    ),
  );
}
).hasMatch(day)) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: userRef.collection('daily_streak_days').doc(day).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData || snapshot.data!.metadata.isFromCache) {
              return const SizedBox.shrink();
            }
            final reward = snapshot.data!.data();
            if (reward == null || reward['claimed'] != false ||
                reward['verifiedAt'] == null || reward['day'] != day) {
              return const SizedBox.shrink();
            }
            final amount = _number(reward['rewardCoins']);
            final streak = _number(reward['streak']);
            if (amount < 1 || streak < 1) return const SizedBox.shrink();
            return Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(20),
              color: HealthyAdaptive.surface,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const Icon(Icons.local_fire_department_rounded,
                        color: Color(0xFFE88D22), size: 28),
                      const SizedBox(width: 7),
                      Expanded(child: Text('¡Racha de $streak días!',
                        style: const TextStyle(fontWeight: FontWeight.w900))),
                    ]),
                    const SizedBox(height: 4),
                    Text('Recompensa verificada: +$amount Habit Coins',
                      style: const TextStyle(fontSize: 12)),
                    if (_streakMessage != null)
                      Text(_streakMessage!,
                        style: TextStyle(fontSize: 11,
                          color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 6),
                    FilledButton.icon(
                      key: const ValueKey('beta-streak-claim-floating'),
                      onPressed: _claimingStreak
                          ? null : () => _claimBetaStreak(day),
                      icon: const Icon(Icons.redeem_rounded, size: 18),
                      label: Text(_claimingStreak ? 'Verificando…' : 'Recoger premio'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // NAVEGACIÓN PRINCIPAL
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      _home(),
      const HabitsScreen(),
      const StoreScreen(),
      const CatalogoScreen(),
      const ProfileScreen(),
    ];

    const labels = ['Inicio', 'Hábitos', 'Tienda', 'Catálogo', 'Perfil'];

    const icons = [
      Icons.home_outlined,
      Icons.track_changes_outlined,
      Icons.storefront_outlined,
      Icons.menu_book_outlined,
      Icons.person_outline_rounded,
    ];
    const selectedIcons = [
      Icons.home_rounded,
      Icons.track_changes_rounded,
      Icons.storefront_rounded,
      Icons.menu_book_rounded,
      Icons.person_rounded,
    ];

    return Scaffold(
      backgroundColor: AppColors.page,
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HealthyMagicGuideButton(
            section: const ['inicio', 'habitos', 'tienda', 'catalogo', 'perfil']
                [_selectedIndex]),
          const SizedBox(width: 8),
          ValueListenableBuilder<bool>(
            valueListenable: HealthyVoiceGuide.instance.enabled,
            builder: (context, enabled, _) => enabled
                ? FloatingActionButton.small(
                    heroTag: 'healthy-reader',
                    tooltip: 'Leer pantalla de Healthy Habit',
                    onPressed: () => HealthyVoiceGuide.instance.readSection(
                      const ['inicio', 'habitos', 'tienda', 'catalogo', 'perfil']
                          [_selectedIndex]),
                    child: const Icon(Icons.record_voice_over_rounded),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.miniStartFloat,
      body: Stack(children: [
        const Positioned.fill(
          child: HealthyAmbientBackdrop(density: .55)),
        SafeArea(child: Column(children: [
        if (BetaHabitGateway.enabled &&
            (_betaAutorizado == false || _betaAccesoError != null))
          MaterialBanner(
            content: Text(_betaAccesoError ??
                'Tu cuenta necesita una invitación para utilizar '
                'hábitos, tienda y recompensas de la beta.'),
            leading: const Icon(Icons.lock_outline),
            actions: [
              TextButton(
                onPressed: _consultarAccesoBeta,
                child: const Text('Revisar'),
              ),
              TextButton(
                onPressed: _mostrarInvitacionBeta,
                child: const Text('Ingresar código'),
              ),
            ],
          ),
        Expanded(child: HealthyPageSwitch(
          index: _selectedIndex, child: screens[_selectedIndex],
        )),
      ])),
      if (_selectedIndex == 0 && BetaHabitGateway.enabled)
        Positioned(
          right: 12, bottom: 16,
          width: MediaQuery.sizeOf(context).width < 360 ? 220 : 265,
          child: _floatingStreakReward(),
        ),
      ]),
      bottomNavigationBar: KeyedSubtree(
        key: HealthyGuideTargets.mainNavigation,
        child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: HealthyAdaptive.surface,
            border: Border(top: BorderSide(color: HealthyAdaptive.border)),
          ),
          child: Row(
            children: List.generate(
              5,
              (i) => Expanded(
                child: Semantics(
                selected: _selectedIndex == i,
                button: true,
                label: labels[i],
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (_selectedIndex != i) {
                      HealthyRetroSoundService.play('tap');
                      setState(() => _selectedIndex = i);
                      unawaited(HealthyVoiceGuide.instance.readSection(
                        const ['inicio', 'habitos', 'tienda', 'catalogo', 'perfil'][i],
                      ));
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 230),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: HealthyAdaptive.isCosmos &&
                                    i == _selectedIndex
                                ? const LinearGradient(colors: [
                                    Color(0x884266C5), Color(0x775D368E),
                                  ])
                                : null,
                            border: HealthyAdaptive.isCosmos &&
                                    i == _selectedIndex
                                ? Border.all(
                                    color: CosmosPalette.cyan.withValues(
                                      alpha: .55))
                                : null,
                          ),
                          child: AnimatedSwitcher(
                            duration: HealthyVisualEffects.duration(
                              context, const Duration(milliseconds: 190)),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(
                                  scale: Tween<double>(
                                    begin: .86, end: 1).animate(animation),
                                  child: FadeTransition(
                                    opacity: animation, child: child)),
                            child: Icon(
                              i == _selectedIndex
                                  ? selectedIcons[i] : icons[i],
                              key: ValueKey('nav-icon-$i-${_selectedIndex == i}'),
                              color: i == _selectedIndex
                                  ? AppColors.primaryGreen
                                  : AppColors.textGrey,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                i == _selectedIndex
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                            color:
                                i == _selectedIndex
                                    ? AppColors.primaryGreen
                                    : AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
      ),
    );
  }

  // --------------------------------------------------
  // DATOS DE INICIO
  // --------------------------------------------------

  Widget _home() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('No se encontró sesión de usuario.'));
    }

    final userRef = _db.collection('users').doc(user.uid);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: userRef.snapshots(includeMetadataChanges: true),
      builder: (context, profile) {
        if (profile.hasError) {
          return const Center(child: Text('No se pudo cargar tu perfil.'));
        }

        if (!profile.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = profile.data?.data() ?? <String, dynamic>{};
        if (!profile.data!.metadata.isFromCache) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_showDailyStreakMessage(user.uid, data));
          });
        }

        final name = (data['name'] ?? user.displayName ?? 'Usuario').toString();

        final photo = HealthyProfilePresentation.photoUrl(data) ??
            (HealthyProfilePresentation.avatarPreset(data) == 'foto'
                ? user.photoURL : null);
        final avatarPreset = HealthyProfilePresentation.avatarPreset(data);

        final xp =
            _number(
              data['xp'] ?? data['currentXp'],
            ).clamp(0, 1000000000).toInt();

        // CAMBIO IMPORTANTE:
        // El nivel visible depende solamente de XP.
        final level = LevelSystem.fromXp(xp).number;

        final streak = DailyStreakDisplay.current(data);

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: userRef.collection('user_habits')
              .snapshots(includeMetadataChanges: true),
          builder: (context, habits) {
            if (habits.hasError) {
              return const Center(
                child: Text('No se pudieron cargar tus hábitos.'),
              );
            }

            if (!habits.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            return _HomeContent(
              key: ValueKey(user.uid),
              name: name,
              photoUrl: photo,
              avatarPreset: avatarPreset,
              xp: xp,
              level: level,
              fromCache: profile.data!.metadata.isFromCache ||
                  habits.data!.metadata.isFromCache,
              streak: streak,
              streakArtState: HealthyStreakArt.fromProfile(data),
              habits: habits.data!.docs,
              userRef: userRef,
              coins: _number(data['habitCoins']),
              onHabits: () {
                setState(() {
                  _selectedIndex = 1;
                });
              },
              onProfile: () {
                setState(() {
                  _selectedIndex = 4;
                });
              },
              onStore: () {
                setState(() {
                  _selectedIndex = 2;
                });
              },
            );
          },
        );
      },
    );
  }
}

// ====================================================
// CONTENIDO DE LA PÁGINA DE INICIO
// ====================================================

class _HomeContent extends StatelessWidget {
  // Seguimiento compartido entre reconstrucciones de la tarjeta Inicio.
  // La primera instantánea establece el historial; solo nuevos IDs suenan.
  static String? _logrosAudioUid;
  static Set<String>? _logrosAudioConocidos;

  const _HomeContent({
    super.key,
    required this.name,
    required this.photoUrl,
    required this.avatarPreset,
    required this.xp,
    required this.level,
    required this.fromCache,
    required this.streak,
    required this.streakArtState,
    required this.habits,
    required this.onHabits,
    required this.userRef,
    required this.coins,
    required this.onProfile,
    required this.onStore,
  });

  final String name;
  final String? photoUrl;
  final String avatarPreset;

  final int xp;
  final int level;
  final bool fromCache;
  final int streak;
  final HealthyStreakArtState streakArtState;
  final int coins;

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> habits;

  final VoidCallback onHabits;
  final VoidCallback onProfile;
  final VoidCallback onStore;

  final DocumentReference<Map<String, dynamic>> userRef;

  @override
  Widget build(BuildContext context) {
    final active =
        habits.where((h) => h.data()['latestStatus'] == 'inProgress').toList();

    final completed =
        habits.where((h) => h.data()['latestStatus'] == 'completed').length;

    final mission = active.isEmpty ? null : active.first;

    final total =
        habits.where((h) {
          final status = h.data()['latestStatus'];

          return status == 'inProgress' || status == 'completed';
        }).length;

    return HomeSectionPreferences(
      userId: userRef.id,
      builder: (context, visible, configure) => SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HealthyCachedDataNotice(fromCache: fromCache),
          if (fromCache) const SizedBox(height: 11),
          // ENCABEZADO
          KeyedSubtree(
            key: HealthyGuideTargets.homeHeader,
            child: Row(
            children: [
              Image.asset(
                'assets/logo/logo.png',
                width: 38,
                height: 38,
                errorBuilder:
                    (_, __, ___) =>
                        Icon(Icons.eco, color: AppColors.primaryGreen),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Healthy Habit',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              SocialNotificationBell(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 7),
              IconButton(
                key: const ValueKey('home-customize-button'),
                tooltip: 'Personalizar Inicio',
                onPressed: configure,
                icon: const Icon(Icons.tune_rounded),
              ),
              Tooltip(
                message: 'Abrir mi perfil',
                child: InkWell(
                  onTap: onProfile,
                  borderRadius: BorderRadius.circular(30),
                  child: HealthyProfileAvatar(
                    photoUrl: photoUrl,
                    preset: avatarPreset,
                    size: 44,
                  ),
                ),
              ),
            ],
          ),
          ),

          const SizedBox(height: 18),

          Text(
            '¡Hola, $name!',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
            ),
          ),

          Text(
            'Continúa con tus hábitos de hoy.',
            style: TextStyle(color: AppColors.textGrey),
          ),

          const SizedBox(height: 14),

          // HABIT COINS
          if (visible.contains('coins')) KeyedSubtree(
            key: HealthyGuideTargets.homeCoins,
            child: Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const HealthyCoinIcon(size: 23),
              label: Text('$coins Habit Coins · Ir a tienda'),
              onPressed: onStore,
            ),
          ),
          ),

          const SizedBox(height: 14),

          // NIVEL CALCULADO DESDE XP
          if (visible.contains('level')) RepaintBoundary(
            key: HealthyGuideTargets.homeLevel,
            child: _levelCard(),
          ),

          const SizedBox(height: 12),

          // CAMINO DE NIVELES
          if (visible.contains('level_path')) SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CaminoNivelesScreen(xp: xp),
                  ),
                );
              },
              icon: const Icon(Icons.route_rounded),
              label: const Text('Ver mi camino de niveles'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkGreenCard,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ESTADÍSTICAS RÁPIDAS
          if (visible.contains('stats')) Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('open-daily-streak'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const DailyStreakScreen(),
                    ),
                  ),
                  child: _stat(
                    Icons.local_fire_department,
                    '$streak días',
                    'Racha actual',
                    AppColors.yellowCard,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(
                  Icons.check_circle_outline,
                  '$completed / $total',
                  'Hábitos completados',
                  HealthyAdaptive.surfaceAlt,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ESTADÍSTICAS Y PROGRESO
          if (visible.contains('progress')) SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProgresoScreen()),
                );
              },
              icon: const Icon(Icons.insights_rounded),
              label: const Text('Ver mis estadísticas y progreso'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryGreen,
                side: BorderSide(color: AppColors.primaryGreen),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // RANKING GLOBAL
          if (visible.contains('ranking')) SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RankingScreen()),
                );
              },
              icon: const Icon(Icons.emoji_events_rounded),
              label: const Text('Ver ranking de usuarios'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkGreenCard,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Accesos rápidos a los tres pasos centrales del recorrido.
          if (visible.contains('shortcuts')) _demoJourney(context),

          const SizedBox(height: 24),

          // MISIÓN DEL DÍA
          if (visible.contains('mission')) Row(
            children: [
              Expanded(
                child: Text(
                  'Tu misión de hoy',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              TextButton(onPressed: onHabits, child: const Text('Ver hábitos')),
            ],
          ),

          const SizedBox(height: 10),

          if (visible.contains('mission')) _mission(context, mission),

          const SizedBox(height: 16),

          if (visible.contains('achievements')) _achievement(context),

          const SizedBox(height: 16),

          if (visible.contains('mascot')) _mascot(context),
        ],
      ),
    ),
    );
  }

  // --------------------------------------------------
  // TARJETA DE NIVEL Y XP
  // --------------------------------------------------

  Widget _levelCard() {
    final current = LevelSystem.fromXp(xp);
    final next = LevelSystem.nextLevel(xp);

    final progress = LevelSystem.progress(xp);
    final remaining = LevelSystem.remainingXp(xp);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: HealthyAdaptive.isCosmos
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF263F89), Color(0xFF4A2668), Color(0xFF10162E)],
              )
            : const LinearGradient(
                colors: [Color(0xFF0F3832), Color(0xFF1E4D44)],
              ),
        border: HealthyAdaptive.isCosmos
            ? Border.all(color: const Color(0xFF79DFF8).withValues(alpha: .65))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HealthyLevelMedallion(
                level: current, size: 70, current: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TU NIVEL ACTUAL',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'RANGO ${LevelSystem.prestigeName(current.number).toUpperCase()}',
                      style: const TextStyle(
                        color: Color(0xFFFFDF97),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      current.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 17),

          Text(
            '$xp XP acumulados',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 8),
          if (next != null) ...[
            Text(
              '${LevelSystem.xpEarnedThisLevel(xp)}'
              '/${LevelSystem.xpNeededThisLevel(xp)} XP del nivel',
              style: const TextStyle(color: Colors.white70,
                  fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: HealthyAdaptive.isCosmos
                ? CosmosEnergyBar(value: progress, height: 8)
                : LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen),
                  ),
          ),

          const SizedBox(height: 9),

          Text(
            next == null
                ? '¡Alcanzaste el último nivel disponible!'
                : 'Faltan $remaining XP para '
                    'nivel ${next.number}: ${next.name}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),

          if (next != null) ...[
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              children: [
                const Text('Próxima recompensa prevista:',
                  style: TextStyle(color: Color(0xFFFFE49A),
                    fontSize: 12, fontWeight: FontWeight.w700)),
                HealthyCoinAmount(amount: '${next.rewardCoins}',
                  size: 18, suffix: ' Habit Coins',
                  style: const TextStyle(color: Color(0xFFFFE49A),
                    fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------
  // HERRAMIENTAS DE DESARROLLO
  // --------------------------------------------------

  // --------------------------------------------------
  // TARJETAS DE ESTADÍSTICAS
  // --------------------------------------------------

  Widget _stat(IconData icon, String value, String caption, Color bg) {
    return HealthyMotionCard(
      enablePress: false,
      child: Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          caption == 'Racha actual'
              ? HealthyStreakMascot(state: streakArtState, size: 49)
              : Icon(icon, color: AppColors.primaryGreen),
          const SizedBox(height: 6),
          caption == 'Racha actual'
              ? HealthyStreakNumber(
                  days: int.tryParse(value.split(' ').first) ?? 0,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                )
              : Text(
                  value,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
          Text(
            caption,
            style: TextStyle(color: AppColors.textGrey, fontSize: 11),
          ),
        ],
      ),
      ),
    );
  }

  // --------------------------------------------------
  // RECORRIDO PRINCIPAL
  // --------------------------------------------------

  Widget _demoJourney(BuildContext context) {
    return Container(
      key: const Key('inicio-recorrido'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        border: Border.all(color: HealthyAdaptive.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tu recorrido saludable',
            style: TextStyle(color: AppColors.textDark,
              fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 5),
          Text('Registra una actividad y observa tus avances.',
            style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.add_task_rounded,
                  title: 'Registrar',
                  subtitle: 'Hábitos',
                  onTap: onHabits,
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: HealthyAdaptive.muted),
              const SizedBox(width: 7),
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.insights_rounded,
                  title: 'Progreso',
                  subtitle: 'Estadísticas',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProgresoScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: HealthyAdaptive.muted),
              const SizedBox(width: 7),
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.emoji_events_rounded,
                  title: 'Logros',
                  subtitle: 'Insignias',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LogrosScreen()),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _journeyAction(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: HealthyAdaptive.surfaceAlt,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 13),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 23, color: HealthyAdaptive.accent),
              const SizedBox(height: 6),
              Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textDark,
                  fontSize: 12, fontWeight: FontWeight.w800)),
              Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: HealthyAdaptive.muted, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // MISIÓN DEL DÍA
  // --------------------------------------------------

  Widget _mission(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>>? habit,
  ) {
    if (habit == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: HealthyAdaptive.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            Icon(
              Icons.flag_outlined,
              color: AppColors.primaryGreen,
              size: 40,
            ),
            const SizedBox(height: 10),
            const Text(
              'Todavía no tienes hábitos activos.',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onHabits,
              child: const Text('Explorar hábitos'),
            ),
          ],
        ),
      );
    }

    final data = habit.data();

    final title = (data['title'] ?? data['name'] ?? 'Hábito').toString();

    final category = (data['category'] ?? 'Bienestar').toString();

    // Los intentos anteriores a la sincronización de campos «latest»
    // solamente tienen lastAttemptId. Mantener ambos evita perder el botón.
    final attemptId =
        (data['latestAttemptId'] ?? data['lastAttemptId'] ?? '').toString();

    final progress = _number(data['latestProgress']);

    final target = _number(data['latestTarget'] ?? data['target'], 1)
        .clamp(1, 100000).toInt();

    final fraction = (progress / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: AppColors.blueWaterCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.toUpperCase(),
            style: TextStyle(
              color: AppColors.primaryGreen,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            title,
            style: TextStyle(
              color: AppColors.textDark,
              fontWeight: FontWeight.w900,
              fontSize: 21,
            ),
          ),

          const SizedBox(height: 14),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: Colors.white,
              valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen),
            ),
          ),

          const SizedBox(height: 9),

          Text(
            '$progress de $target sesiones',
            style: TextStyle(color: AppColors.textGrey),
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  attemptId.isEmpty
                      ? onHabits
                      : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => RegistrarHabitoScreen(
                                  habitId: habit.id,
                                  attemptId: attemptId,
                                  habitTitle: title,
                                  category: category,
                                  currentProgress: progress,
                                  goal: target,
                                ),
                          ),
                        );
                      },
              icon: const Icon(Icons.add_rounded),
              label: Text(
                attemptId.isEmpty ? 'Ver hábitos' : 'Registrar sesión',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // LOGROS
  // --------------------------------------------------

  Widget _achievement(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: userRef.collection('achievements').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No se pudieron consultar los logros.'),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final ids = snapshot.data!.docs.map((d) => d.id).toSet();

        // Solo celebrar nuevos documentos confirmados por Firestore.
        // No reproducir el historial completo al abrir Inicio.
        final uidAudio = FirebaseAuth.instance.currentUser?.uid;
        if (_logrosAudioUid != uidAudio) {
          _logrosAudioUid = uidAudio;
          _logrosAudioConocidos = null;
        }
        final confirmados = snapshot.data!.docs
            .where((d) => !d.metadata.hasPendingWrites)
            .map((d) => d.id).toSet();
        if (_logrosAudioConocidos != null && uidAudio != null) {
          final nuevos = confirmados.difference(_logrosAudioConocidos!);
          if (nuevos.isNotEmpty) {
            final primero = nuevos.first;
            unawaited(HealthyRetroSoundService.playConfirmed(
              const ['achievement'],
              eventId: 'logro:$uidAudio:$primero',
            ));
          }
        }
        _logrosAudioConocidos = confirmados;

        final perfil = <String, dynamic>{
          'xp': xp,
          'level': level,
          'currentStreak': streak,
        };

        final completados =
            habits.where((h) => h.data()['latestStatus'] == 'completed').length;

        final siguiente = LogrosService.siguiente(
          perfil,
          habits.length,
          completados,
          ids,
        );

        final progreso =
            siguiente == null
                ? 0
                : LogrosService.progreso(
                  siguiente,
                  perfil,
                  habits.length,
                  completados,
                  ids,
                );

        return Material(
          color: AppColors.purpleCard,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const LogrosScreen()));
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // La portada utiliza la misma insignia que Logros;
                  // su icono y rareza siguen el objetivo actual del usuario.
                  siguiente == null
                      ? const SizedBox.square(
                          dimension: 54,
                          child: Center(
                            child: Icon(Icons.emoji_events_rounded,
                                color: Colors.deepOrange, size: 32),
                          ),
                        )
                      : LogroInsignia(
                          key: ValueKey('inicio-insignia-${siguiente.id}'),
                          rareza: siguiente.rareza,
                          icono: siguiente.icono,
                          desbloqueado: false,
                          size: 54,
                        ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          siguiente == null
                              ? 'COLECCIÓN COMPLETA'
                              : 'PRÓXIMO LOGRO',
                          style: const TextStyle(
                            color: Colors.deepPurple,
                            fontWeight: FontWeight.w900,
                            fontSize: 10,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          siguiente?.nombre ?? '¡Todos los logros conseguidos!',
                          style: TextStyle(
                            color: AppColors.textDark,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          siguiente == null
                              ? 'Consulta tu colección de medallas.'
                              : '${siguiente.descripcion} · '
                                  '${progreso.clamp(0, siguiente.meta)} '
                                  '/ ${siguiente.meta}',
                          style: TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 11,
                          ),
                        ),

                        const SizedBox(height: 6),

                        const Text(
                          'Ver todos los logros',
                          style: TextStyle(
                            color: Colors.deepPurple,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textGrey,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // MASCOTA Y NUTRICHAT
  // --------------------------------------------------

  Widget _mascot(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.mintCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MR. HEALTHY',
                  style: TextStyle(
                    color: AppColors.primaryGreen,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  'Cada pequeño paso cuenta.',
                  style: TextStyle(color: AppColors.textDark),
                ),

                // Fragmento de lore: la pista conduce a la tienda sin
                // revelar la respuesta ni regalar artículos.
                TextButton.icon(
                  key: const Key('inicio-pista-titan'),
                  onPressed: onStore,
                  icon: const Icon(Icons.terrain_rounded, size: 16),
                  label: const Text('Una fuerza duerme tras siete latidos...'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 0),
                    textStyle: const TextStyle(fontSize: 11)),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NutriChatPage()),
                    );
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Chatear'),
                ),
                TextButton.icon(
                    key: const ValueKey('healthy-vision-demo-entry'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HealthyVisionDemoScreen())),
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Probar reconocimiento de imágenes'),
                  ),
              ],
            ),
          ),

          const HealthyMascotLive(size: 72),
        ],
      ),
    );
  }
}


/// Diálogo autocontenido: evita actualizar Home mientras la ruta se desmonta.
/// El controlador de texto vive exactamente lo mismo que el campo.
class _BetaInvitationDialog extends StatefulWidget {
  const _BetaInvitationDialog();

  @override
  State<_BetaInvitationDialog> createState() => _BetaInvitationDialogState();
}

class _BetaInvitationDialogState extends State<_BetaInvitationDialog> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    final code = _controller.text.trim();
    if (!RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(code)) {
      setState(() => _error = 'Introduce los 32 caracteres de tu invitación.');
      return;
    }
    setState(() { _sending = true; _error = null; });
    var completed = false;
    try {
      await const BetaInvitationClient().inscribir(code);
      if (!mounted) return;
      completed = true;
      Navigator.of(context).pop(true);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.code == 'not-found'
            ? 'El servicio de invitación no está disponible.'
            : (error.message ?? 'No se pudo validar la invitación.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          'No se pudo confirmar el acceso. Comprueba tu conexión.');
    } finally {
      if (mounted && !completed) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_sending,
    child: AlertDialog(
      title: const Text('Acceso a la beta'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Introduce el código privado de Healthy Habit. '
                'Hay un máximo de 20 plazas.'),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLength: 32,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              keyboardType: TextInputType.visiblePassword,
              decoration: const InputDecoration(
                labelText: 'Código de invitación',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: _sending
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Activar'),
        ),
      ],
    ),
  );
}
).hasMatch(day)) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: userRef.collection('daily_streak_days').doc(day).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData || snapshot.data!.metadata.isFromCache) {
              return const SizedBox.shrink();
            }
            final reward = snapshot.data!.data();
            if (reward == null || reward['claimed'] != false ||
                reward['verifiedAt'] == null ||
                reward['day'] != day) {
              return const SizedBox.shrink();
            }
            final amount = _number(reward['rewardCoins']);
            final streak = _number(reward['streak']);
            if (amount < 1 || streak < 1) {
              return const SizedBox.shrink();
            }
            return Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(20),
              color: HealthyAdaptive.surface,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const Icon(Icons.local_fire_department_rounded,
                        color: Color(0xFFE88D22), size: 28),
                      const SizedBox(width: 7),
                      Expanded(child: Text('¡Racha de $streak días!',
                        style: const TextStyle(fontWeight: FontWeight.w900))),
                    ]),
                    const SizedBox(height: 4),
                    Text('Recompensa verificada: +$amount Habit Coins',
                      style: const TextStyle(fontSize: 12)),
                    if (_streakMessage != null)
                      Text(_streakMessage!,
                        style: TextStyle(fontSize: 11,
                          color: Theme.of(context).colorScheme.error)),
                    const SizedBox(height: 6),
                    FilledButton.icon(
                      key: const ValueKey('beta-streak-claim-floating'),
                      onPressed: _claimingStreak
                          ? null : () => _claimBetaStreak(day),
                      icon: const Icon(Icons.redeem_rounded, size: 18),
                      label: Text(_claimingStreak ? 'Verificando…' : 'Recoger premio'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // NAVEGACIÓN PRINCIPAL
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      _home(),
      const HabitsScreen(),
      const StoreScreen(),
      const CatalogoScreen(),
      const ProfileScreen(),
    ];

    const labels = ['Inicio', 'Hábitos', 'Tienda', 'Catálogo', 'Perfil'];

    const icons = [
      Icons.home_outlined,
      Icons.track_changes_outlined,
      Icons.storefront_outlined,
      Icons.menu_book_outlined,
      Icons.person_outline_rounded,
    ];
    const selectedIcons = [
      Icons.home_rounded,
      Icons.track_changes_rounded,
      Icons.storefront_rounded,
      Icons.menu_book_rounded,
      Icons.person_rounded,
    ];

    return Scaffold(
      backgroundColor: AppColors.page,
      floatingActionButton: HealthyMagicGuideButton(
        section: const ['inicio', 'habitos', 'tienda', 'catalogo', 'perfil'][_selectedIndex]),
      floatingActionButtonLocation: FloatingActionButtonLocation.miniStartFloat,
      body: Stack(children: [
        const Positioned.fill(
          child: HealthyAmbientBackdrop(density: .55)),
        SafeArea(child: Column(children: [
        if (BetaHabitGateway.enabled &&
            (_betaAutorizado == false || _betaAccesoError != null))
          MaterialBanner(
            content: Text(_betaAccesoError ??
                'Tu cuenta necesita una invitación para utilizar '
                'hábitos, tienda y recompensas de la beta.'),
            leading: const Icon(Icons.lock_outline),
            actions: [
              TextButton(
                onPressed: _consultarAccesoBeta,
                child: const Text('Revisar'),
              ),
              TextButton(
                onPressed: _mostrarInvitacionBeta,
                child: const Text('Ingresar código'),
              ),
            ],
          ),
        Expanded(child: HealthyPageSwitch(
          index: _selectedIndex, child: screens[_selectedIndex],
        )),
      ])),
      ]),
      bottomNavigationBar: KeyedSubtree(
        key: HealthyGuideTargets.mainNavigation,
        child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: HealthyAdaptive.surface,
            border: Border(top: BorderSide(color: HealthyAdaptive.border)),
          ),
          child: Row(
            children: List.generate(
              5,
              (i) => Expanded(
                child: Semantics(
                selected: _selectedIndex == i,
                button: true,
                label: labels[i],
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (_selectedIndex != i) {
                      HealthyRetroSoundService.play('tap');
                      setState(() => _selectedIndex = i);
                      unawaited(HealthyVoiceGuide.instance.speak(
                        'Sección ${labels[i]}',
                      ));
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 230),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: HealthyAdaptive.isCosmos &&
                                    i == _selectedIndex
                                ? const LinearGradient(colors: [
                                    Color(0x884266C5), Color(0x775D368E),
                                  ])
                                : null,
                            border: HealthyAdaptive.isCosmos &&
                                    i == _selectedIndex
                                ? Border.all(
                                    color: CosmosPalette.cyan.withValues(
                                      alpha: .55))
                                : null,
                          ),
                          child: AnimatedSwitcher(
                            duration: HealthyVisualEffects.duration(
                              context, const Duration(milliseconds: 190)),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(
                                  scale: Tween<double>(
                                    begin: .86, end: 1).animate(animation),
                                  child: FadeTransition(
                                    opacity: animation, child: child)),
                            child: Icon(
                              i == _selectedIndex
                                  ? selectedIcons[i] : icons[i],
                              key: ValueKey('nav-icon-$i-${_selectedIndex == i}'),
                              color: i == _selectedIndex
                                  ? AppColors.primaryGreen
                                  : AppColors.textGrey,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                i == _selectedIndex
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                            color:
                                i == _selectedIndex
                                    ? AppColors.primaryGreen
                                    : AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
      ),
    );
  }

  // --------------------------------------------------
  // DATOS DE INICIO
  // --------------------------------------------------

  Widget _home() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('No se encontró sesión de usuario.'));
    }

    final userRef = _db.collection('users').doc(user.uid);

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: userRef.snapshots(includeMetadataChanges: true),
      builder: (context, profile) {
        if (profile.hasError) {
          return const Center(child: Text('No se pudo cargar tu perfil.'));
        }

        if (!profile.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = profile.data?.data() ?? <String, dynamic>{};
        if (!profile.data!.metadata.isFromCache) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_showDailyStreakMessage(user.uid, data));
          });
        }

        final name = (data['name'] ?? user.displayName ?? 'Usuario').toString();

        final photo = HealthyProfilePresentation.photoUrl(data) ??
            (HealthyProfilePresentation.avatarPreset(data) == 'foto'
                ? user.photoURL : null);
        final avatarPreset = HealthyProfilePresentation.avatarPreset(data);

        final xp =
            _number(
              data['xp'] ?? data['currentXp'],
            ).clamp(0, 1000000000).toInt();

        // CAMBIO IMPORTANTE:
        // El nivel visible depende solamente de XP.
        final level = LevelSystem.fromXp(xp).number;

        final streak = DailyStreakDisplay.current(data);

        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: userRef.collection('user_habits')
              .snapshots(includeMetadataChanges: true),
          builder: (context, habits) {
            if (habits.hasError) {
              return const Center(
                child: Text('No se pudieron cargar tus hábitos.'),
              );
            }

            if (!habits.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            return _HomeContent(
              key: ValueKey(user.uid),
              name: name,
              photoUrl: photo,
              avatarPreset: avatarPreset,
              xp: xp,
              level: level,
              fromCache: profile.data!.metadata.isFromCache ||
                  habits.data!.metadata.isFromCache,
              streak: streak,
              streakArtState: HealthyStreakArt.fromProfile(data),
              habits: habits.data!.docs,
              userRef: userRef,
              coins: _number(data['habitCoins']),
              onHabits: () {
                setState(() {
                  _selectedIndex = 1;
                });
              },
              onProfile: () {
                setState(() {
                  _selectedIndex = 4;
                });
              },
              onStore: () {
                setState(() {
                  _selectedIndex = 2;
                });
              },
            );
          },
        );
      },
    );
  }
}

// ====================================================
// CONTENIDO DE LA PÁGINA DE INICIO
// ====================================================

class _HomeContent extends StatelessWidget {
  // Seguimiento compartido entre reconstrucciones de la tarjeta Inicio.
  // La primera instantánea establece el historial; solo nuevos IDs suenan.
  static String? _logrosAudioUid;
  static Set<String>? _logrosAudioConocidos;

  const _HomeContent({
    super.key,
    required this.name,
    required this.photoUrl,
    required this.avatarPreset,
    required this.xp,
    required this.level,
    required this.fromCache,
    required this.streak,
    required this.streakArtState,
    required this.habits,
    required this.onHabits,
    required this.userRef,
    required this.coins,
    required this.onProfile,
    required this.onStore,
  });

  final String name;
  final String? photoUrl;
  final String avatarPreset;

  final int xp;
  final int level;
  final bool fromCache;
  final int streak;
  final HealthyStreakArtState streakArtState;
  final int coins;

  final List<QueryDocumentSnapshot<Map<String, dynamic>>> habits;

  final VoidCallback onHabits;
  final VoidCallback onProfile;
  final VoidCallback onStore;

  final DocumentReference<Map<String, dynamic>> userRef;

  @override
  Widget build(BuildContext context) {
    final active =
        habits.where((h) => h.data()['latestStatus'] == 'inProgress').toList();

    final completed =
        habits.where((h) => h.data()['latestStatus'] == 'completed').length;

    final mission = active.isEmpty ? null : active.first;

    final total =
        habits.where((h) {
          final status = h.data()['latestStatus'];

          return status == 'inProgress' || status == 'completed';
        }).length;

    return HomeSectionPreferences(
      userId: userRef.id,
      builder: (context, visible, configure) => SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HealthyCachedDataNotice(fromCache: fromCache),
          if (fromCache) const SizedBox(height: 11),
          // ENCABEZADO
          KeyedSubtree(
            key: HealthyGuideTargets.homeHeader,
            child: Row(
            children: [
              Image.asset(
                'assets/logo/logo.png',
                width: 38,
                height: 38,
                errorBuilder:
                    (_, __, ___) =>
                        Icon(Icons.eco, color: AppColors.primaryGreen),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Healthy Habit',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              SocialNotificationBell(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(width: 7),
              IconButton(
                key: const ValueKey('home-customize-button'),
                tooltip: 'Personalizar Inicio',
                onPressed: configure,
                icon: const Icon(Icons.tune_rounded),
              ),
              Tooltip(
                message: 'Abrir mi perfil',
                child: InkWell(
                  onTap: onProfile,
                  borderRadius: BorderRadius.circular(30),
                  child: HealthyProfileAvatar(
                    photoUrl: photoUrl,
                    preset: avatarPreset,
                    size: 44,
                  ),
                ),
              ),
            ],
          ),
          ),

          const SizedBox(height: 18),

          Text(
            '¡Hola, $name!',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
            ),
          ),

          Text(
            'Continúa con tus hábitos de hoy.',
            style: TextStyle(color: AppColors.textGrey),
          ),

          const SizedBox(height: 14),

          // HABIT COINS
          if (visible.contains('coins')) KeyedSubtree(
            key: HealthyGuideTargets.homeCoins,
            child: Align(
            alignment: Alignment.centerLeft,
            child: ActionChip(
              avatar: const HealthyCoinIcon(size: 23),
              label: Text('$coins Habit Coins · Ir a tienda'),
              onPressed: onStore,
            ),
          ),
          ),

          const SizedBox(height: 14),

          // NIVEL CALCULADO DESDE XP
          if (visible.contains('level')) RepaintBoundary(
            key: HealthyGuideTargets.homeLevel,
            child: _levelCard(),
          ),

          const SizedBox(height: 12),

          // CAMINO DE NIVELES
          if (visible.contains('level_path')) SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CaminoNivelesScreen(xp: xp),
                  ),
                );
              },
              icon: const Icon(Icons.route_rounded),
              label: const Text('Ver mi camino de niveles'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkGreenCard,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ESTADÍSTICAS RÁPIDAS
          if (visible.contains('stats')) Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('open-daily-streak'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const DailyStreakScreen(),
                    ),
                  ),
                  child: _stat(
                    Icons.local_fire_department,
                    '$streak días',
                    'Racha actual',
                    AppColors.yellowCard,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _stat(
                  Icons.check_circle_outline,
                  '$completed / $total',
                  'Hábitos completados',
                  HealthyAdaptive.surfaceAlt,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ESTADÍSTICAS Y PROGRESO
          if (visible.contains('progress')) SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProgresoScreen()),
                );
              },
              icon: const Icon(Icons.insights_rounded),
              label: const Text('Ver mis estadísticas y progreso'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryGreen,
                side: BorderSide(color: AppColors.primaryGreen),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // RANKING GLOBAL
          if (visible.contains('ranking')) SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RankingScreen()),
                );
              },
              icon: const Icon(Icons.emoji_events_rounded),
              label: const Text('Ver ranking de usuarios'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.darkGreenCard,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),

          const SizedBox(height: 18),

          // Accesos rápidos a los tres pasos centrales del recorrido.
          if (visible.contains('shortcuts')) _demoJourney(context),

          const SizedBox(height: 24),

          // MISIÓN DEL DÍA
          if (visible.contains('mission')) Row(
            children: [
              Expanded(
                child: Text(
                  'Tu misión de hoy',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              TextButton(onPressed: onHabits, child: const Text('Ver hábitos')),
            ],
          ),

          const SizedBox(height: 10),

          if (visible.contains('mission')) _mission(context, mission),

          const SizedBox(height: 16),

          if (visible.contains('achievements')) _achievement(context),

          const SizedBox(height: 16),

          if (visible.contains('mascot')) _mascot(context),
        ],
      ),
    ),
    );
  }

  // --------------------------------------------------
  // TARJETA DE NIVEL Y XP
  // --------------------------------------------------

  Widget _levelCard() {
    final current = LevelSystem.fromXp(xp);
    final next = LevelSystem.nextLevel(xp);

    final progress = LevelSystem.progress(xp);
    final remaining = LevelSystem.remainingXp(xp);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: HealthyAdaptive.isCosmos
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF263F89), Color(0xFF4A2668), Color(0xFF10162E)],
              )
            : const LinearGradient(
                colors: [Color(0xFF0F3832), Color(0xFF1E4D44)],
              ),
        border: HealthyAdaptive.isCosmos
            ? Border.all(color: const Color(0xFF79DFF8).withValues(alpha: .65))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HealthyLevelMedallion(
                level: current, size: 70, current: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TU NIVEL ACTUAL',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'RANGO ${LevelSystem.prestigeName(current.number).toUpperCase()}',
                      style: const TextStyle(
                        color: Color(0xFFFFDF97),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      current.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 17),

          Text(
            '$xp XP acumulados',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 8),
          if (next != null) ...[
            Text(
              '${LevelSystem.xpEarnedThisLevel(xp)}'
              '/${LevelSystem.xpNeededThisLevel(xp)} XP del nivel',
              style: const TextStyle(color: Colors.white70,
                  fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: HealthyAdaptive.isCosmos
                ? CosmosEnergyBar(value: progress, height: 8)
                : LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white24,
                    valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen),
                  ),
          ),

          const SizedBox(height: 9),

          Text(
            next == null
                ? '¡Alcanzaste el último nivel disponible!'
                : 'Faltan $remaining XP para '
                    'nivel ${next.number}: ${next.name}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),

          if (next != null) ...[
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              children: [
                const Text('Próxima recompensa prevista:',
                  style: TextStyle(color: Color(0xFFFFE49A),
                    fontSize: 12, fontWeight: FontWeight.w700)),
                HealthyCoinAmount(amount: '${next.rewardCoins}',
                  size: 18, suffix: ' Habit Coins',
                  style: const TextStyle(color: Color(0xFFFFE49A),
                    fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // --------------------------------------------------
  // HERRAMIENTAS DE DESARROLLO
  // --------------------------------------------------

  // --------------------------------------------------
  // TARJETAS DE ESTADÍSTICAS
  // --------------------------------------------------

  Widget _stat(IconData icon, String value, String caption, Color bg) {
    return HealthyMotionCard(
      enablePress: false,
      child: Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          caption == 'Racha actual'
              ? HealthyStreakMascot(state: streakArtState, size: 49)
              : Icon(icon, color: AppColors.primaryGreen),
          const SizedBox(height: 6),
          caption == 'Racha actual'
              ? HealthyStreakNumber(
                  days: int.tryParse(value.split(' ').first) ?? 0,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                )
              : Text(
                  value,
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
          Text(
            caption,
            style: TextStyle(color: AppColors.textGrey, fontSize: 11),
          ),
        ],
      ),
      ),
    );
  }

  // --------------------------------------------------
  // RECORRIDO PRINCIPAL
  // --------------------------------------------------

  Widget _demoJourney(BuildContext context) {
    return Container(
      key: const Key('inicio-recorrido'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        border: Border.all(color: HealthyAdaptive.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tu recorrido saludable',
            style: TextStyle(color: AppColors.textDark,
              fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 5),
          Text('Registra una actividad y observa tus avances.',
            style: TextStyle(color: AppColors.textGrey, fontSize: 12)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.add_task_rounded,
                  title: 'Registrar',
                  subtitle: 'Hábitos',
                  onTap: onHabits,
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: HealthyAdaptive.muted),
              const SizedBox(width: 7),
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.insights_rounded,
                  title: 'Progreso',
                  subtitle: 'Estadísticas',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProgresoScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_ios_rounded,
                size: 12, color: HealthyAdaptive.muted),
              const SizedBox(width: 7),
              Expanded(
                child: _journeyAction(
                  context,
                  icon: Icons.emoji_events_rounded,
                  title: 'Logros',
                  subtitle: 'Insignias',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LogrosScreen()),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _journeyAction(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: HealthyAdaptive.surfaceAlt,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 13),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 23, color: HealthyAdaptive.accent),
              const SizedBox(height: 6),
              Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textDark,
                  fontSize: 12, fontWeight: FontWeight.w800)),
              Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: HealthyAdaptive.muted, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // MISIÓN DEL DÍA
  // --------------------------------------------------

  Widget _mission(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>>? habit,
  ) {
    if (habit == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: HealthyAdaptive.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            Icon(
              Icons.flag_outlined,
              color: AppColors.primaryGreen,
              size: 40,
            ),
            const SizedBox(height: 10),
            const Text(
              'Todavía no tienes hábitos activos.',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: onHabits,
              child: const Text('Explorar hábitos'),
            ),
          ],
        ),
      );
    }

    final data = habit.data();

    final title = (data['title'] ?? data['name'] ?? 'Hábito').toString();

    final category = (data['category'] ?? 'Bienestar').toString();

    // Los intentos anteriores a la sincronización de campos «latest»
    // solamente tienen lastAttemptId. Mantener ambos evita perder el botón.
    final attemptId =
        (data['latestAttemptId'] ?? data['lastAttemptId'] ?? '').toString();

    final progress = _number(data['latestProgress']);

    final target = _number(data['latestTarget'] ?? data['target'], 1)
        .clamp(1, 100000).toInt();

    final fraction = (progress / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: AppColors.blueWaterCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category.toUpperCase(),
            style: TextStyle(
              color: AppColors.primaryGreen,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            title,
            style: TextStyle(
              color: AppColors.textDark,
              fontWeight: FontWeight.w900,
              fontSize: 21,
            ),
          ),

          const SizedBox(height: 14),

          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: Colors.white,
              valueColor: AlwaysStoppedAnimation(AppColors.primaryGreen),
            ),
          ),

          const SizedBox(height: 9),

          Text(
            '$progress de $target sesiones',
            style: TextStyle(color: AppColors.textGrey),
          ),

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  attemptId.isEmpty
                      ? onHabits
                      : () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => RegistrarHabitoScreen(
                                  habitId: habit.id,
                                  attemptId: attemptId,
                                  habitTitle: title,
                                  category: category,
                                  currentProgress: progress,
                                  goal: target,
                                ),
                          ),
                        );
                      },
              icon: const Icon(Icons.add_rounded),
              label: Text(
                attemptId.isEmpty ? 'Ver hábitos' : 'Registrar sesión',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // LOGROS
  // --------------------------------------------------

  Widget _achievement(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: userRef.collection('achievements').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No se pudieron consultar los logros.'),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final ids = snapshot.data!.docs.map((d) => d.id).toSet();

        // Solo celebrar nuevos documentos confirmados por Firestore.
        // No reproducir el historial completo al abrir Inicio.
        final uidAudio = FirebaseAuth.instance.currentUser?.uid;
        if (_logrosAudioUid != uidAudio) {
          _logrosAudioUid = uidAudio;
          _logrosAudioConocidos = null;
        }
        final confirmados = snapshot.data!.docs
            .where((d) => !d.metadata.hasPendingWrites)
            .map((d) => d.id).toSet();
        if (_logrosAudioConocidos != null && uidAudio != null) {
          final nuevos = confirmados.difference(_logrosAudioConocidos!);
          if (nuevos.isNotEmpty) {
            final primero = nuevos.first;
            unawaited(HealthyRetroSoundService.playConfirmed(
              const ['achievement'],
              eventId: 'logro:$uidAudio:$primero',
            ));
          }
        }
        _logrosAudioConocidos = confirmados;

        final perfil = <String, dynamic>{
          'xp': xp,
          'level': level,
          'currentStreak': streak,
        };

        final completados =
            habits.where((h) => h.data()['latestStatus'] == 'completed').length;

        final siguiente = LogrosService.siguiente(
          perfil,
          habits.length,
          completados,
          ids,
        );

        final progreso =
            siguiente == null
                ? 0
                : LogrosService.progreso(
                  siguiente,
                  perfil,
                  habits.length,
                  completados,
                  ids,
                );

        return Material(
          color: AppColors.purpleCard,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const LogrosScreen()));
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // La portada utiliza la misma insignia que Logros;
                  // su icono y rareza siguen el objetivo actual del usuario.
                  siguiente == null
                      ? const SizedBox.square(
                          dimension: 54,
                          child: Center(
                            child: Icon(Icons.emoji_events_rounded,
                                color: Colors.deepOrange, size: 32),
                          ),
                        )
                      : LogroInsignia(
                          key: ValueKey('inicio-insignia-${siguiente.id}'),
                          rareza: siguiente.rareza,
                          icono: siguiente.icono,
                          desbloqueado: false,
                          size: 54,
                        ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          siguiente == null
                              ? 'COLECCIÓN COMPLETA'
                              : 'PRÓXIMO LOGRO',
                          style: const TextStyle(
                            color: Colors.deepPurple,
                            fontWeight: FontWeight.w900,
                            fontSize: 10,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          siguiente?.nombre ?? '¡Todos los logros conseguidos!',
                          style: TextStyle(
                            color: AppColors.textDark,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          siguiente == null
                              ? 'Consulta tu colección de medallas.'
                              : '${siguiente.descripcion} · '
                                  '${progreso.clamp(0, siguiente.meta)} '
                                  '/ ${siguiente.meta}',
                          style: TextStyle(
                            color: AppColors.textGrey,
                            fontSize: 11,
                          ),
                        ),

                        const SizedBox(height: 6),

                        const Text(
                          'Ver todos los logros',
                          style: TextStyle(
                            color: Colors.deepPurple,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textGrey,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // MASCOTA Y NUTRICHAT
  // --------------------------------------------------

  Widget _mascot(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.mintCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MR. HEALTHY',
                  style: TextStyle(
                    color: AppColors.primaryGreen,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  'Cada pequeño paso cuenta.',
                  style: TextStyle(color: AppColors.textDark),
                ),

                // Fragmento de lore: la pista conduce a la tienda sin
                // revelar la respuesta ni regalar artículos.
                TextButton.icon(
                  key: const Key('inicio-pista-titan'),
                  onPressed: onStore,
                  icon: const Icon(Icons.terrain_rounded, size: 16),
                  label: const Text('Una fuerza duerme tras siete latidos...'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 0),
                    textStyle: const TextStyle(fontSize: 11)),
                ),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const NutriChatPage()),
                    );
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Chatear'),
                ),
                TextButton.icon(
                    key: const ValueKey('healthy-vision-demo-entry'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const HealthyVisionDemoScreen())),
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Probar reconocimiento de imágenes'),
                  ),
              ],
            ),
          ),

          const HealthyMascotLive(size: 72),
        ],
      ),
    );
  }
}


/// Diálogo autocontenido: evita actualizar Home mientras la ruta se desmonta.
/// El controlador de texto vive exactamente lo mismo que el campo.
class _BetaInvitationDialog extends StatefulWidget {
  const _BetaInvitationDialog();

  @override
  State<_BetaInvitationDialog> createState() => _BetaInvitationDialogState();
}

class _BetaInvitationDialogState extends State<_BetaInvitationDialog> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    final code = _controller.text.trim();
    if (!RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(code)) {
      setState(() => _error = 'Introduce los 32 caracteres de tu invitación.');
      return;
    }
    setState(() { _sending = true; _error = null; });
    var completed = false;
    try {
      await const BetaInvitationClient().inscribir(code);
      if (!mounted) return;
      completed = true;
      Navigator.of(context).pop(true);
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.code == 'not-found'
            ? 'El servicio de invitación no está disponible.'
            : (error.message ?? 'No se pudo validar la invitación.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          'No se pudo confirmar el acceso. Comprueba tu conexión.');
    } finally {
      if (mounted && !completed) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_sending,
    child: AlertDialog(
      title: const Text('Acceso a la beta'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Introduce el código privado de Healthy Habit. '
                'Hay un máximo de 20 plazas.'),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              maxLength: 32,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              keyboardType: TextInputType.visiblePassword,
              decoration: const InputDecoration(
                labelText: 'Código de invitación',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: _sending
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Activar'),
        ),
      ],
    ),
  );
}
