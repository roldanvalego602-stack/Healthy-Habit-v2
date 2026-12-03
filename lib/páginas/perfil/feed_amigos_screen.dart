import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../tema/healthy_theme.dart';
import '../../tema/healthy_context_help_card.dart';
import '../../tema/healthy_visual_mode.dart';
import '../../servicios/healthy_haptics.dart';
import '../chatbot/nutrichat.dart';
import '../notifications_screen.dart';
import 'amigos_servicio.dart';
import 'buscar_amigos_screen.dart';
import 'perfil_muestra.dart';
import 'reaction_picker_dialog.dart';

/// Filtra únicamente sucesos firmados por la transacción oficial.
class FriendFeedEventPolicy {
  const FriendFeedEventPolicy._();

  static bool isVisible(String friendId, Map<String, dynamic> data) {
    if (data['actorUid'] != friendId ||
        data['createdAt'] is! Timestamp) {
      return false;
    }
    switch (data['kind']) {
      case 'level_up':
        final level = data['level'];
        return level is int && level >= 2 && level <= 1000;
      case 'habit_completed':
        return (data['habitId']?.toString() ?? '').isNotEmpty;
      case 'achievement_unlocked':
        return const {
          'primera_meta', 'triple_victoria', 'cinco_logros',
          'nivel_3', 'nivel_5', 'racha_3', 'racha_7', 'racha_30',
        }.contains(data['achievementId']);
      default:
        return false;
    }
  }
}

/// Cronología de eventos confirmados por el servidor, nunca estados de perfil
/// presentados como noticias. Solo lectura; no concede premios ni XP.
class FeedAmigosScreen extends StatefulWidget {
  const FeedAmigosScreen({super.key});

  @override
  State<FeedAmigosScreen> createState() => _FeedAmigosScreenState();
}

class _FeedAmigosScreenState extends State<FeedAmigosScreen> {
  Future<List<_FriendEvent>>? _loading;
  String? _loadedFor;
  FirebaseFirestore get _db => FirebaseFirestore.instanceFor(
    app: Firebase.app(), databaseId: 'default');

  Future<List<_FriendEvent>> _read(String uid) async {
    // No usar la primera emisión del stream: puede ser caché obsoleta y
    // mostrar un feed vacío aunque haya amistades aceptadas en el servidor.
    final friendSnapshot = await _db.collection('users').doc(uid)
        .collection('friends').get(const GetOptions(source: Source.server));
    final ids = friendSnapshot.docs.map((d) => d.id)
        .where((id) => id.isNotEmpty && id != uid).take(30).toList();
    if (ids.isEmpty) return const [];

    // Un perfil de amistad no disponible no invalida los eventos legítimos.
    Map<String, Map<String, dynamic>> profiles = {};
    try {
      profiles = await AmigosServicio.perfiles(ids);
    } on FirebaseException catch (error) {
      debugPrint('Feed: perfiles públicos no disponibles: ${error.code}');
    }

    final events = <_FriendEvent>[];
    var denied = 0;
    var successful = 0;
    var failed = 0;
    // Consultas independientes en paralelo: una amistad lenta no bloquea
    // la lectura de todas las demás y no se pierden eventos válidos.
    await Future.wait(ids.map((id) async {
      try {
        final timeline = await _db.collection('public_profiles').doc(id)
            .collection('activity_events')
            .orderBy('createdAt', descending: true)
            .limit(15).get(const GetOptions(source: Source.server));
        successful++;
        final profile = profiles[id] ?? const <String, dynamic>{};
        for (final event in timeline.docs) {
          final data = event.data();
          if (!FriendFeedEventPolicy.isVisible(id, data)) continue;
          events.add(_FriendEvent(
            eventId: event.id, uid: id, data: data,
            name: (profile['name'] ?? 'Tu amigo').toString(),
            photo: (profile['photoUrl'] ?? '').toString(),
            date: (data['createdAt'] as Timestamp).toDate(),
          ));
        }
      } on FirebaseException catch (error) {
        // Las amistades antiguas unilateralmente creadas no superan la regla
        // recíproca de Firestore; no se deben mostrar datos no autorizados.
        debugPrint('Feed: evento de amigo no disponible (${error.code}).');
        failed++;
        if (error.code == 'permission-denied') denied++;
      }
    }));
    if (successful == 0 && failed > 0 && denied == 0) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
        message: 'No se pudieron consultar las actividades de tus amigos.',
      );
    }
    if (successful == 0 && denied > 0) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'No se autorizó la lectura de eventos. '
            'Comprueba que las amistades sean recíprocas.',
      );
    }
    events.sort((a, b) => b.date.compareTo(a.date));
    return events.take(70).toList();
  }

  void _refresh(String uid) => setState(() {
    _loadedFor = uid;
    _loading = _read(uid);
  });

  @override
  Widget build(BuildContext context) {
    final uid = AmigosServicio.uidActual;
    if (uid != null && (_loading == null || _loadedFor != uid)) {
      _loadedFor = uid;
      _loading = _read(uid);
    }
    return Scaffold(
      backgroundColor: HealthyAdaptive.background,
      appBar: AppBar(
        title: const Text('Actividad de amigos'),
        actions: [
          IconButton(
            tooltip: 'Actualizar actividad',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: uid == null ? null : () => _refresh(uid),
          ),
        ],
      ),
      body: uid == null
          ? const Center(child: Text('Inicia sesión para ver a tus amigos.'))
          : FutureBuilder<List<_FriendEvent>>(
              future: _loading,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _message(
                    'No se pudo leer la actividad',
                    snapshot.error is FirebaseException &&
                        (snapshot.error as FirebaseException).code == 'permission-denied'
                        ? 'No fue posible leer eventos con las reglas actuales. '
                          'Verifica que ambas cuentas tengan aceptada la amistad.'
                        : 'No se pudo consultar el servidor. '
                          'Comprueba la conexión y vuelve a intentar.',
                    action: () => _refresh(uid),
                    label: 'Reintentar',
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final events = snapshot.data!;
                if (events.isEmpty) {
                  return _message(
                    'Todavía no hay actividad para mostrar',
                    'Las publicaciones aparecen cuando tus amigos '
                    'alcanzan un nivel o desbloquean un logro confirmado '
                    'por el servidor. Los hábitos privados no se publican '
                    'automáticamente.',
                    action: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const BuscarAmigosScreen())),
                    label: 'Buscar amigos',
                    showHelp: true,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    await HealthyHaptics.selection();
                    _refresh(uid);
                    final pending = _loading;
                    if (pending != null) {
                      try {
                        await pending;
                      } catch (_) {
                        // FutureBuilder mostrará el error con opción de reintentar.
                      }
                    }
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                    itemCount: events.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(height: 13),
                    itemBuilder: (_, index) {
                      if (index == 0) return _feedIntro(events.length);
                      final event = events[index - 1];
                      return TweenAnimationBuilder<double>(
                        key: ValueKey('feed-animated-${event.eventId}'),
                        tween: Tween(begin: 0, end: 1),
                        duration: HealthyVisualEffects.duration(
                          context, Duration(milliseconds:
                            290 + index.clamp(0, 6).toInt() * 45)),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) =>
                            Transform.translate(
                              offset: Offset(0, 16 * (1 - value)),
                              child: Opacity(opacity: value, child: child),
                            ),
                        child: _eventTile(uid, event),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }

  Widget _feedIntro(int total) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF103B4F), Color(0xFF236C62)]),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.groups_rounded, color: Color(0xFFB5F6DB)),
                SizedBox(width: 8),
                Expanded(child: Text('Tu comunidad se mueve',
                  style: TextStyle(color: Colors.white,
                    fontWeight: FontWeight.w900, fontSize: 19))),
              ]),
              const SizedBox(height: 8),
              Text('$total acontecimientos confirmados de tus amigos.',
                style: const TextStyle(color: Color(0xFFDCF3E9),
                  fontSize: 12)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NotificationsScreen(),
                  ),
                ),
                icon: const Icon(Icons.favorite_border_rounded),
                label: const Text('Mis respuestas y reacciones'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFADDCCC))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HealthyContextHelpCard(
          title: '¿Cómo motivar a tus amigos?',
          message: 'Pide a Mr. Healthy ideas de apoyo y celebración.',
          actionLabel: 'Consultar al asistente',
          onOpen: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const NutriChatPage()),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Icon(Icons.verified_rounded, color: colors.primary, size: 18),
          const SizedBox(width: 6),
          Expanded(child: Text('Actividad verificada por Healthy Habit',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12))),
        ]),
      ],
    );
  }

  static const _achievementTitles = <String, String>{
    'primera_meta': 'Meta cumplida',
    'triple_victoria': 'Triple victoria',
    'cinco_logros': 'Cinco objetivos',
    'nivel_3': 'En crecimiento',
    'nivel_5': 'Cultivador experto',
    'racha_3': 'Tres días de constancia',
    'racha_7': 'Semana imparable',
    'racha_30': 'Constancia legendaria',
  };

  Widget _eventTile(String me, _FriendEvent event) {
    final level = event.data['kind'] == 'level_up';
    final achievement = event.data['kind'] == 'achievement_unlocked';
    final title = level
        ? '${event.name} alcanzó el nivel ${event.data['level']}'
        : achievement
            ? '${event.name} consiguió un nuevo logro'
            : '${event.name} completó un hábito';
    final subtitle = achievement
        ? _achievementTitles[event.data['achievementId']] ?? 'Meta conseguida'
        : level
            ? 'Un paso más en su recorrido'
            : 'Actividad confirmada por Healthy Habit';
    final date = event.date.toLocal();
    final localDate = '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} · '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    final colors = Theme.of(context).colorScheme;
    final accent = level
        ? const Color(0xFF368DC0)
        : achievement ? const Color(0xFFD9A448)
            : const Color(0xFF2A9676);
    final category = level ? 'NUEVO NIVEL'
        : achievement ? 'LOGRO DESBLOQUEADO' : 'HÁBITO COMPLETADO';
    return Card(
      margin: EdgeInsets.zero,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 5,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                accent, accent.withValues(alpha: .25)])),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: colors.primaryContainer,
                    backgroundImage: event.photo.startsWith('https://')
                        ? NetworkImage(event.photo) : null,
                    child: event.photo.startsWith('https://')
                        ? null : const Icon(Icons.person_outline_rounded),
                  ),
                  const SizedBox(width: 11),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(event.name, maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.onSurface,
                          fontWeight: FontWeight.w900, fontSize: 15)),
                      const SizedBox(height: 3),
                      Text(localDate, style: TextStyle(fontSize: 11,
                        color: colors.onSurfaceVariant)),
                    ],
                  )),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .13),
                      borderRadius: BorderRadius.circular(12)),
                    child: Icon(level ? Icons.trending_up_rounded :
                      achievement ? Icons.emoji_events_rounded :
                      Icons.verified_rounded, color: accent),
                  ),
                ]),
                const SizedBox(height: 14),
                Text(category, style: TextStyle(color: accent,
                  fontSize: 10, fontWeight: FontWeight.w900,
                  letterSpacing: 1.1)),
                const SizedBox(height: 5),
                Text(title, style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w900,
                  color: colors.onSurface)),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(
                  fontSize: 12, color: colors.onSurfaceVariant)),
                const Divider(height: 24),
                Row(children: [
                  Expanded(child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.celebration_outlined, size: 18),
                    label: const Text('Felicitar'),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => ReactionPickerDialog(
                        fromUid: me,
                        toUid: event.uid,
                        friendName: event.name,
                        eventId: event.eventId,
                        onSent: (emoji) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(
                              'Tu reacción $emoji se envió correctamente.')));
                        },
                      ),
                    ),
                  )),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Ver perfil de ${event.name}',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PublicProfileScreen(
                          userId: event.uid,
                          name: event.name,
                          username: '',
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.person_search_rounded),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _message(String title, String description,
      {required VoidCallback action, required String label,
        bool showHelp = false}) {
    return Center(child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.dynamic_feed_outlined, size: 48),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(description, textAlign: TextAlign.center),
        const SizedBox(height: 14),
        FilledButton(onPressed: action, child: Text(label)),
        if (showHelp) ...[
          const SizedBox(height: 16),
          HealthyContextHelpCard(
            title: 'Mientras llega la actividad…',
            message: 'Mr. Healthy puede ayudarte a compartir '
                'motivación con tus amigos.',
            onOpen: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const NutriChatPage()),
            ),
          ),
        ],
      ]),
    ));
  }
}

class _FriendEvent {
  const _FriendEvent({
    required this.eventId, required this.uid, required this.data,
    required this.name, required this.photo, required this.date,
  });
  final String eventId, uid, name, photo;
  final Map<String, dynamic> data;
  final DateTime date;
}
