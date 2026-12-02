import 'package:flutter/material.dart';
import 'habit_default_tool_policy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../tema/healthy_theme.dart';
import '../../tema/healthy_coin.dart';
import '../../tema/healthy_visual_mode.dart';
import 'modelo/habit.dart';

/// Ficha de activación: una única confirmación. No escribe en Firebase.
/// El llamador debe validar el preview y ejecutar HabitActionService.
class HabitAddSheet extends StatefulWidget {
  const HabitAddSheet({super.key, required this.habit, required this.cost});

  final Habit habit;
  final int cost;

  static Future<Map<String, dynamic>?> open(
      BuildContext context, Habit habit, int cost) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: HealthyAdaptive.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (_) => HabitAddSheet(habit: habit, cost: cost),
    );
  }

  @override
  State<HabitAddSheet> createState() => _HabitAddSheetState();
}

class _HabitAddSheetState extends State<HabitAddSheet> {
  static const _noticeKey = 'hh_habit_rewards_explanation_hidden_v1';
  bool _showNotice = false;
  bool _hideNextTime = false;
  bool _expandedDetails = false;

  @override
  void initState() {
    super.initState();
    _loadNotice();
  }

  Future<void> _loadNotice() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    // La explicación permanece accesible, pero no tapa la confirmación.
    if (prefs.getBool(_noticeKey) == true && mounted) {
      setState(() => _showNotice = false);
    }
  }

  Future<void> _dismissNotice() async {
    if (_hideNextTime) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_noticeKey, true);
    }
    if (mounted) setState(() => _showNotice = false);
  }

  void _confirm() {
    // El usuario no elige la herramienta de otro hábito.
    final config = HabitDefaultToolPolicy.forId(widget.habit.id);
    Navigator.of(context).pop(config);
  }

  @override
  Widget build(BuildContext context) {
    final habit = widget.habit;
    final reduceMotion = !HealthyVisualEffects.enabled(context);
    final difficult = const ['difícil', 'dificil']
        .contains(habit.difficulty.trim().toLowerCase());
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .86,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: HealthyAdaptive.mint,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(Icons.spa_rounded,
                            color: HealthyAdaptive.accent, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(habit.title,
                            style: TextStyle(fontSize: 21,
                              color: HealthyAdaptive.text,
                              fontWeight: FontWeight.w800)),
                          Text('${habit.category} · ${habit.difficulty}',
                            style: TextStyle(fontSize: 12,
                              color: HealthyAdaptive.muted)),
                        ],
                      )),
                      IconButton(
                        tooltip: 'Información de recompensas',
                        onPressed: () => setState(() => _showNotice = true),
                        icon: const Icon(Icons.info_outline_rounded),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      _fact(Icons.flag_outlined, '${habit.target} sesiones'),
                      _fact(Icons.event_repeat_outlined,
                          habit.frequencyType == 'daily' ? 'Diario' : 'Semanal'),
                      _fact(Icons.calendar_month_outlined,
                          '${habit.durationPeriods} periodos'),
                    ]),
                    if (widget.cost > 0) ...[
                      const SizedBox(height: 14),
                      Row(children: [
                          const HealthyCoinIcon(size: 20),
                          const SizedBox(width: 7),
                          Flexible(child: Text(
                            'Costo de activación: ${widget.cost} Habit Coins',
                            style: TextStyle(
                              color: HealthyAdaptive.text,
                              fontWeight: FontWeight.w700,
                            ),
                          )),
                        ]),
                    ],
                    if (difficult) ...[
                      const SizedBox(height: 8),
                      _noticeLine(Icons.photo_camera_outlined,
                          'Cada registro requiere una fotografía privada. '
                          'El reconocimiento visual no prueba por sí solo '
                          'que la actividad se haya realizado.'),
                      const SizedBox(height: 6),
                      _noticeLine(Icons.warning_amber_rounded,
                          'Abandonarlo puede costar hasta 25 Habit Coins.'),
                    ],
                    const SizedBox(height: 6),
                    TextButton.icon(
                      key: const ValueKey('habit-add-reward-info'),
                      onPressed: () => setState(() =>
                          _showNotice = !_showNotice),
                      icon: Icon(_showNotice
                          ? Icons.expand_less_rounded
                          : Icons.info_outline_rounded),
                      label: Text(_showNotice
                          ? 'Ocultar explicación de recompensas'
                          : 'Cómo funcionan las recompensas'),
                    ),
                    AnimatedSize(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 360),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: !_showNotice
                          ? const SizedBox(width: double.infinity)
                          : Container(
                              key: const ValueKey('habit-rewards-envelope'),
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                color: HealthyAdaptive.mint,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Icon(Icons.mark_email_read_outlined,
                                        color: HealthyAdaptive.accent),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text('Antes de comenzar…',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: HealthyAdaptive.text))),
                                  ]),
                                  const SizedBox(height: 7),
                                  Text(
                                    'Cada registro aporta al progreso, pero '
                                    'no garantiza completar el hábito ni '
                                    'recibir su recompensa final. '
                                    'Las recompensas dependen de las reglas '
                                    'del hábito y de la evidencia.',
                                    style: TextStyle(fontSize: 12,
                                      color: HealthyAdaptive.text),
                                  ),
                                  Material(
                                    color: HealthyAdaptive.mint,
                                    child: CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      dense: true,
                                      controlAffinity: ListTileControlAffinity.leading,
                                      title: const Text('No volver a mostrar '
                                          'esta explicación',
                                          style: TextStyle(fontSize: 12)),
                                      value: _hideNextTime,
                                      onChanged: (value) => setState(
                                          () => _hideNextTime = value ?? false),
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: _dismissNotice,
                                      child: const Text('Entendido'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    Text('Herramienta asignada al hábito',
                        style: TextStyle(color: HealthyAdaptive.text,
                            fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: HealthyAdaptive.mint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 11),
                      child: Row(children: [
                        Icon(Icons.check_circle_rounded,
                          color: HealthyAdaptive.accent),
                        const SizedBox(width: 9),
                        Expanded(child: Text(
                          'Herramienta fija: '
                          '${HabitDefaultToolPolicy.label(habit.id)}',
                          style: TextStyle(color: HealthyAdaptive.text,
                              fontWeight: FontWeight.w700))),
                      ]),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Asignada automáticamente según el hábito. '
                        'No se pueden intercambiar herramientas.',
                        style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () => setState(
                          () => _expandedDetails = !_expandedDetails),
                      icon: Icon(_expandedDetails
                          ? Icons.expand_less : Icons.expand_more),
                      label: Text(_expandedDetails
                          ? 'Ocultar detalles' : 'Ver detalles del hábito'),
                    ),
                    AnimatedSize(
                      duration: reduceMotion ? Duration.zero
                          : const Duration(milliseconds: 220),
                      child: !_expandedDetails
                          ? const SizedBox(width: double.infinity)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(habit.subtitle,
                                    style: TextStyle(
                                        color: HealthyAdaptive.muted)),
                                const SizedBox(height: 8),
                                Text('Recompensa indicada en catálogo: '
                                    '${habit.xp} XP',
                                    style: TextStyle(
                                        color: HealthyAdaptive.muted)),
                                const SizedBox(height: 6),
                                Text('La meta de la herramienta equivale '
                                    'a una sesión, no a completar el hábito.',
                                    style: TextStyle(fontSize: 12,
                                        color: HealthyAdaptive.muted)),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: Row(children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton.icon(
                    key: const ValueKey('confirm-official-habit'),
                    onPressed: _confirm,
                    icon: const Icon(Icons.add_task_rounded, size: 18),
                    label: const Text('Agregar hábito'),
                  )),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fact(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: HealthyAdaptive.accent),
        const SizedBox(width: 5),
        Text(text, style: TextStyle(
            color: HealthyAdaptive.text, fontSize: 12)),
      ]),
    );
  }

  Widget _noticeLine(IconData icon, String text) {
    return Row(children: [
      Icon(icon, size: 18, color: HealthyAdaptive.accent),
      const SizedBox(width: 8),
      Expanded(child: Text(text,
          style: TextStyle(color: HealthyAdaptive.text,
              fontWeight: FontWeight.w600, fontSize: 12))),
    ]);
  }
}
