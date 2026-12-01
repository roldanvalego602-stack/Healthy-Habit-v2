import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../tema/healthy_theme.dart';
import '../perfil/amigos_servicio.dart';
import 'catalogo.dart';
import 'habitos_pareja_servicio.dart';
import 'registrar_habito_screen.dart';

/// Invitaciones y participación voluntaria en hábitos con un amigo.
/// El avance se registra en la cuenta de cada persona, no se comparte XP.
class HabitosEnParejaScreen extends StatefulWidget {
  const HabitosEnParejaScreen({super.key, this.initialHabitId});
  final String? initialHabitId;
  @override
  State<HabitosEnParejaScreen> createState() => _HabitosEnParejaScreenState();
}

class _HabitosEnParejaScreenState extends State<HabitosEnParejaScreen> {
  final _service = const HabitosParejaServicio();
  String? _sending;
  String? _busy;
  String? get _uid => AmigosServicio.uidActual;

  void _message(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _invite() async {
    final me = _uid;
    if (me == null || _sending != null) return;
    final friends = await AmigosServicio.amigos(me).first;
    if (!mounted) return;
    if (friends.docs.isEmpty) {
      _message('Primero agrega un amigo y acepta su solicitud.');
      return;
    }
    final ids = friends.docs.map((e) => e.id).toList();
    final profiles = await AmigosServicio.perfiles(ids);
    if (!mounted) return;
    final pairs = ids.where(profiles.containsKey).toList();
    if (pairs.isEmpty) {
      _message('Los perfiles públicos de tus amigos no están disponibles.');
      return;
    }
    String recipient = pairs.first;
    String habitId = habitCatalog.any((e) =>
        e['id'] == widget.initialHabitId)
        ? widget.initialHabitId!
        : habitCatalog.first['id'] as String;

    final confirmed = await showDialog<bool>(context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Invitar a realizar un hábito'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                key: const ValueKey('pair-recipient'),
                initialValue: recipient,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Amigo'),
                items: [
                  for (final id in pairs)
                    DropdownMenuItem(value: id, child: Text(
                      (profiles[id]?['name'] ?? 'Usuario').toString(),
                      overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (value) {
                  if (value != null) update(() => recipient = value);
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                key: const ValueKey('pair-habit'),
                initialValue: habitId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Hábito oficial'),
                items: [
                  for (final item in habitCatalog)
                    DropdownMenuItem(
                      value: item['id'] as String,
                      child: Text(item['title'] as String,
                        overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (value) {
                  if (value != null) update(() => habitId = value);
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Tu amigo podrá aceptar o rechazar. Cada uno '
                'debe activar y registrar su hábito por separado. '
                'Compartir no concede recompensas adicionales.',
                style: TextStyle(fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, true),
              child: const Text('Enviar invitación')),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _sending = recipient);
    try {
      await _service.invitar(recipient, habitId);
      _message('Invitación enviada. Tu amigo debe aceptarla.');
    } catch (error) {
      _message('No se pudo enviar: $error');
    } finally {
      if (mounted) setState(() => _sending = null);
    }
  }

  Future<void> _act(
      String id, String habitId, String action) async {
    if (_busy != null) return;
    setState(() => _busy = id);
    try {
      if (action == 'accept') {
        await _service.responder(id, aceptar: true);
      } else if (action == 'reject') {
        await _service.responder(id, aceptar: false);
      } else if (action == 'cancel') {
        await _service.cancelar(id);
      } else if (action == 'finish') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Terminar hábito en pareja'),
            content: const Text(
              'Dejarán de realizar este hábito juntos. '
              'Los hábitos y registros personales se conservan.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Terminar')),
            ],
          ),
        );
        if (confirmed != true) return;
        await _service.terminar(id);
      } else if (action == 'activate') {
        final ok = await showDialog<bool>(context: context,
          builder: (context) => AlertDialog(
            title: const Text('Activar hábito personal'),
            content: const Text(
              'Se aplicarán los cupos, desbloqueos y costos normales '
              'del catálogo. No recibirás XP por activarlo. '
              '¿Quieres continuar?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(context, true),
                child: const Text('Activar')),
            ],
          ),
        );
        if (ok != true) return;
        await _service.activarHabito(id);
      }
      _message(action == 'activate'
          ? 'Hábito activado en tu cuenta. Ya puedes registrar sesiones.'
          : 'Solicitud actualizada.');
    } catch (error) {
      _message('No se pudo completar: $error');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// Sólo lee perfiles públicos; nunca consulta intentos privados ajenos.
  /// Hasta implementar un resumen compartido firmado por el servidor,
  /// no se atribuyen registros a la otra persona.
  Widget _participantPortraits(Map<String, dynamic> invite) {
    final sender = invite['senderUid']?.toString() ?? '';
    final recipient = invite['recipientUid']?.toString() ?? '';
    if (sender.isEmpty || recipient.isEmpty) return const SizedBox.shrink();
    return FutureBuilder<Map<String, Map<String, dynamic>>>(
      future: AmigosServicio.perfiles([sender, recipient]),
      builder: (context, snapshot) {
        final profiles = snapshot.data ?? const <String, Map<String, dynamic>>{};
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            for (final uid in [sender, recipient]) ...[
              CircleAvatar(
                radius: 20,
                backgroundImage:
                    (profiles[uid]?['photoUrl']?.toString().isNotEmpty == true)
                        ? NetworkImage(profiles[uid]!['photoUrl'].toString())
                        : null,
                child: profiles[uid]?['photoUrl']?.toString().isNotEmpty == true
                    ? null
                    : const Icon(Icons.person_rounded, size: 21),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(child: Text('Participan dos amigos',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: HealthyAdaptive.text))),
          ]),
          const SizedBox(height: 5),
          Text('Los registros individuales todavía no se sincronizan '
              'entre participantes; no se atribuyen avances ni bonos sin '
              'confirmación del servidor.',
              style: TextStyle(fontSize: 11, color: HealthyAdaptive.muted)),
        ]);
      },
    );
  }

  /// Panel de registro propio: nunca lee registros privados del compañero.
  /// El estado conjunto requiere una constancia autorizada del servidor.
  Widget _sharedRegistrationPanel(Map<String, dynamic> invite) {
    final me = _uid;
    final habitId = invite['habitId']?.toString() ?? '';
    if (me == null || habitId.isEmpty) return const SizedBox.shrink();
    final habit = findHabitById(habitId);
    if (habit == null) return const SizedBox.shrink();
    final current = FirebaseFirestore.instanceFor(
        app: Firebase.app(), databaseId: 'default',
    ).collection('users').doc(me)
        .collection('user_habits').doc(habitId);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: current.snapshots(),
      builder: (context, habitSnapshot) {
        final data = habitSnapshot.data?.data();
        final attemptId = (data?['latestAttemptId'] ??
            data?['lastAttemptId'])?.toString();
        final active = data?['latestStatus'] == 'inProgress' &&
            attemptId != null && attemptId.isNotEmpty;
        return Card(
          color: HealthyAdaptive.surface,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Registro de los dos participantes',
                  style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 10),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _pairSide(
                    title: 'Tú',
                    description: active
                        ? 'Tu hábito está activo'
                        : 'Activa tu hábito para registrar',
                    icon: Icons.person_rounded,
                    highlight: true,
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: _pairSide(
                    title: 'Tu compañero',
                    description: 'Registro privado, aún sin estado compartido',
                    icon: Icons.person_outline_rounded,
                    highlight: false,
                  )),
                ]),
                const SizedBox(height: 10),
                if (habitSnapshot.hasError)
                  const Text('No se pudo consultar tu hábito. Revisa tu conexión.'),
                if (active)
                  StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: current.collection('attempts')
                        .doc(attemptId).snapshots(),
                    builder: (context, attemptSnapshot) {
                      final attempt = attemptSnapshot.data?.data();
                      final progress = attempt?['progress'];
                      final target = attempt?['target'];
                      final count = progress is num ? progress.toInt() : 0;
                      final goal = target is num ? target.toInt() : 0;
                      final valid = attempt?['status'] == 'inProgress' &&
                          goal > 0 && count >= 0;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (valid) ...[
                            Text('Tu progreso individual: $count / $goal'),
                            const SizedBox(height: 5),
                            LinearProgressIndicator(
                              value: (count / goal).clamp(0.0, 1.0).toDouble(),
                            ),
                            const SizedBox(height: 10),
                          ],
                          FilledButton.icon(
                            onPressed: valid && _busy == null
                                ? () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => RegistrarHabitoScreen(
                                        habitId: habitId,
                                        attemptId: attemptId,
                                        habitTitle: habit['title'] as String,
                                        category: habit['category'] as String,
                                        currentProgress: count,
                                        goal: goal,
                                      ),
                                    ),
                                  )
                                : null,
                            icon: const Icon(Icons.edit_note_rounded),
                            label: const Text('Registrar mi hábito'),
                          ),
                        ],
                      );
                    },
                  ),
                const SizedBox(height: 8),
                Text(
                  'La actividad conjunta solo podrá marcarse completada '
                  'cuando el servidor confirme un registro de cada '
                  'participante en el mismo periodo. Por ahora no se '
                  'muestra una finalización conjunta sin esa comprobación.',
                  style: TextStyle(fontSize: 11, color: HealthyAdaptive.muted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _pairSide({
    required String title,
    required String description,
    required IconData icon,
    required bool highlight,
  }) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: highlight
          ? HealthyAdaptive.background
          : HealthyAdaptive.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: HealthyAdaptive.muted.withValues(alpha: 0.25)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: HealthyAdaptive.accent),
      const SizedBox(height: 5),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(description, style: const TextStyle(fontSize: 12)),
    ]),
  );

  Widget _invitations(
      QuerySnapshot<Map<String, dynamic>> snapshot, String side) {
    final items = snapshot.docs.where((doc) =>
      doc.data()['status'] == 'pendiente' ||
      doc.data()['status'] == 'aceptada').toList()
      ..sort((a, b) {
        final ta = a.data()['createdAt'];
        final tb = b.data()['createdAt'];
        if (ta is Timestamp && tb is Timestamp) {
          return tb.compareTo(ta);
        }
        return 0;
      });
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(side == 'received'
          ? 'No hay invitaciones recibidas.'
          : 'No hay invitaciones enviadas.'),
      );
    }
    return Column(children: [
      for (final item in items)
        Card(
          key: ValueKey('pair-invitation-${item.id}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((item.data()['habitTitle'] ?? 'Hábito').toString(),
                  style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text(item.data()['status'] == 'aceptada'
                  ? 'Invitación aceptada. Ambos pueden activar el hábito.'
                  : side == 'received'
                    ? 'Un amigo quiere realizar este hábito contigo.'
                    : 'Esperando la respuesta de tu amigo.'),
                if (item.data()['status'] == 'aceptada') ...[
                  const SizedBox(height: 10),
                  _participantPortraits(item.data()),
                  const SizedBox(height: 10),
                  _sharedRegistrationPanel(item.data()),
                ],
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  if (side == 'received' &&
                      item.data()['status'] == 'pendiente') ...[
                    OutlinedButton(
                      onPressed: _busy == null ? () => _act(item.id,
                        '', 'reject') : null,
                      child: const Text('Rechazar')),
                    FilledButton(
                      onPressed: _busy == null ? () => _act(item.id,
                        '', 'accept') : null,
                      child: const Text('Aceptar')),
                  ],
                  if (side == 'sent' &&
                      item.data()['status'] == 'pendiente')
                    OutlinedButton(
                      onPressed: _busy == null ? () => _act(item.id,
                        '', 'cancel') : null,
                      child: const Text('Cancelar invitación')),
                  if (item.data()['status'] == 'aceptada')
                    FilledButton.tonalIcon(
                      onPressed: _busy == null ? () => _act(
                        item.id,
                        '',
                        'activate',
                      ) : null,
                      icon: const Icon(Icons.add_task_rounded),
                      label: const Text('Activar mi hábito'),
                    ),
                  if (item.data()['status'] == 'aceptada')
                    TextButton(
                      onPressed: _busy == null ? () =>
                        _act(item.id, '', 'finish') : null,
                      child: const Text('Terminar pareja'),
                    ),
                ]),
              ]),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (_uid == null) {
      return const Scaffold(
        body: Center(child: Text('Inicia sesión para ver hábitos en pareja.')),
      );
    }
    return Scaffold(
      backgroundColor: HealthyAdaptive.background,
      appBar: AppBar(title: const Text('Hábitos en pareja')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _sending == null ? () {
          _invite().catchError((Object error) {
            _message('No se pudieron consultar tus amigos: $error');
          });
        } : null,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(_sending == null ? 'Invitar amigo' : 'Enviando...'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          Text('Realicen un mismo hábito, cada uno a su ritmo.',
            style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('Las invitaciones son voluntarias. Los registros, '
            'las fotografías, las notas y el XP permanecen separados.',
            style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          Text('Recibidas', style: Theme.of(context).textTheme.titleLarge),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _service.recibidas(),
            builder: (context, snap) {
              if (snap.hasError) {
                return const Text(
                  'No se pudieron consultar las invitaciones. '
                  'Verifica las reglas de Firestore.');
              }
              if (!snap.hasData) {
                return const LinearProgressIndicator();
              }
              return _invitations(snap.data!, 'received');
            },
          ),
          const SizedBox(height: 14),
          Text('Enviadas', style: Theme.of(context).textTheme.titleLarge),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _service.enviadas(),
            builder: (context, snap) {
              if (snap.hasError) {
                return const Text(
                  'No se pudieron consultar las invitaciones enviadas.');
              }
              if (!snap.hasData) {
                return const LinearProgressIndicator();
              }
              return _invitations(snap.data!, 'sent');
            },
          ),
        ],
      ),
    );
  }
}
