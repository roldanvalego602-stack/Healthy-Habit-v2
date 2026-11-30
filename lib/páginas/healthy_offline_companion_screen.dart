import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tema/healthy_theme.dart';
import '../tema/healthy_motion.dart';
import 'niveles/levels_system.dart';
import 'mente/mental_sudoku_screen.dart';
import 'mente/mental_word_search_screen.dart';

/// Experiencia independiente y segura para web, escritorio e iOS.
/// No inicializa Firebase, no escribe en el servidor y no concede XP/monedas.
/// Los cinco hábitos son un diario LOCAL, no intentos oficiales.
class HealthyOfflineCompanionApp extends StatelessWidget {
  const HealthyOfflineCompanionApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Healthy Habit · modo local',
    debugShowCheckedModeBanner: false,
    theme: HealthyThemes.light(),
    darkTheme: HealthyThemes.dark(),
    themeMode: HealthyThemeController.instance.mode,
    home: const HealthyOfflineCompanionScreen(),
  );
}

class HealthyOfflineCompanionScreen extends StatefulWidget {
  const HealthyOfflineCompanionScreen({super.key});

  @override
  State<HealthyOfflineCompanionScreen> createState() =>
      _HealthyOfflineCompanionScreenState();
}

class _HealthyOfflineCompanionScreenState
    extends State<HealthyOfflineCompanionScreen> {
  static const _goals = <(String, IconData)>[
    ('Tomar agua', Icons.water_drop_rounded),
    ('Comer una fruta o verdura', Icons.eco_rounded),
    ('Caminar diez minutos', Icons.directions_walk_rounded),
    ('Tomar una pausa activa', Icons.self_improvement_rounded),
    ('Preparar una comida consciente', Icons.restaurant_rounded),
  ];

  final Set<int> _checked = {};
  bool _loading = true;

  String get _dayKey {
    final d = DateTime.now();
    final day = '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
    return 'hh_local_only_daily_v1_$day';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final saved = await SharedPreferencesAsync().getStringList(_dayKey);
      if (!mounted) return;
      setState(() {
        _checked
          ..clear()
          ..addAll((saved ?? const <String>[])
            .map(int.tryParse).whereType<int>()
            .where((index) => index >= 0 && index < _goals.length));
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggle(int index) async {
    final previous = Set<int>.from(_checked);
    setState(() {
      if (!_checked.add(index)) _checked.remove(index);
    });
    try {
      await SharedPreferencesAsync().setStringList(
        _dayKey, _checked.map((index) => '$index').toList()..sort());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checked..clear()..addAll(previous);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(
          'El dispositivo no pudo guardar este cambio local.')));
    }
  }

  void _open(Widget page) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      appBar: AppBar(title: const Text('Healthy Habit · modo local'),
        actions: [
          Tooltip(message: 'Sin Firebase ni recompensas',
            child: Padding(
              padding: const EdgeInsets.only(right: 15),
              child: Icon(Icons.offline_bolt_rounded,
                color: color.primary),
            )),
        ]),
      body: Stack(children: [
        const Positioned.fill(
          child: HealthyAmbientBackdrop(density: .5)),
        Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: EdgeInsets.symmetric(
              horizontal: width < 350 ? 12 : 20, vertical: 18),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(17),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.offline_bolt_rounded,
                          color: color.primary),
                        const SizedBox(width: 9),
                        const Expanded(child: Text('Puedes usar este espacio '
                          'sin conexión', style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 16))),
                      ]),
                      const SizedBox(height: 8),
                      Text('Modo independiente de exploración. Los cambios '
                        'se guardan solo en este dispositivo y NO se '
                        'sincronizan con tu cuenta, XP, rachas ni Habit Coins.',
                        style: TextStyle(color: color.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text('Mi día local', style: Theme.of(context)
                .textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900)),
              const SizedBox(height: 7),
              Text('Un pequeño plan sin conexión. '
                '${_checked.length} de ${_goals.length} realizados.'),
              const SizedBox(height: 10),
              Semantics(label: '${_checked.length} de ${_goals.length} '
                'actividades del plan local completadas',
                child: LinearProgressIndicator(
                  value: _checked.length / _goals.length,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                )),
              const SizedBox(height: 12),
              if (_loading) const Center(child: CircularProgressIndicator()),
              if (!_loading)
                for (var i = 0; i < _goals.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Card(child: CheckboxListTile(
                      key: ValueKey('companion-goal-$i'),
                      value: _checked.contains(i),
                      onChanged: (_) => _toggle(i),
                      secondary: Icon(_goals[i].$2, color: color.primary),
                      title: Text(_goals[i].$1),
                      subtitle: const Text('Solo diario local'),
                    )),
                  ),
              const SizedBox(height: 20),
              Text('Entrenamiento mental', style:
                Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Card(child: ListTile(
                key: const ValueKey('companion-sudoku'),
                leading: const Icon(Icons.grid_on_rounded),
                title: const Text('Sudoku diario'),
                subtitle: const Text('Progreso almacenado en el dispositivo'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _open(const MentalSudokuScreen()),
              )),
              Card(child: ListTile(
                key: const ValueKey('companion-word-search'),
                leading: const Icon(Icons.abc_rounded),
                title: const Text('Sopa de letras'),
                subtitle: const Text('Sin anuncios ni recompensas ficticias'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _open(const MentalWordSearchScreen()),
              )),
              const SizedBox(height: 19),
              Text('Camino de niveles (consulta)',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              const Text('Visualiza los niveles oficiales. '
                'Aquí se muestran sin desbloquear porque no se consulta '
                'tu XP real ni se acredita progreso.'),
              const SizedBox(height: 9),
              for (final level in LevelSystem.levels)
                ListTile(
                  key: ValueKey('companion-level-${level.number}'),
                  leading: HealthyLevelMedallion(
                    level: level, size: 45, unlocked: false),
                  title: Text('Nivel ${level.number} · ${level.name}'),
                  subtitle: Text('${level.requiredXp} XP requeridos · '
                    'Rango ${LevelSystem.prestigeName(level.number)}'),
                ),
              const SizedBox(height: 12),
              Text('Versión de exploración multiplataforma. '
                'El acceso oficial a hábitos y recompensas '
                'sigue reservado a los clientes beta autorizados.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12,
                  color: color.onSurfaceVariant)),
            ],
          ),
        )),
      ]),
    );
  }
}
