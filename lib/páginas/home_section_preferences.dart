import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias exclusivamente visuales, por usuario y por dispositivo.
/// No modifican ningún hábito, misión, notificación o permiso de Firebase.
class HomeSectionPreferences extends StatefulWidget {
  const HomeSectionPreferences({
    super.key,
    required this.userId,
    required this.builder,
  });

  final String userId;
  final Widget Function(
    BuildContext context,
    Set<String> visible,
    VoidCallback configure,
  ) builder;

  static const sections = <String, String>{
    'coins': 'Mis Habit Coins',
    'level': 'Mi nivel',
    'level_path': 'Acceso al camino de niveles',
    'stats': 'Estadísticas rápidas',
    'progress': 'Acceso al progreso',
    'ranking': 'Ranking',
    'shortcuts': 'Accesos rápidos',
    'mission': 'Misión del día',
    'achievements': 'Próximo logro',
    'mascot': 'Mr. Healthy y asistente',
  };

  static const defaultVisible = <String>{
    'coins', 'level', 'stats', 'mission', 'achievements',
  };

  // Perfiles del UFO. Solo ajustan tarjetas locales, nunca Firestore.
  static final ValueNotifier<String?> presetRequest = ValueNotifier(null);

  static Set<String> preset(String name) => switch (name) {
    'simple' => {'coins', 'mission', 'shortcuts'},
    'enfoque' => {'mission', 'stats', 'coins'},
    'explorar' => sections.keys.toSet(),
    _ => {...defaultVisible},
  };

  static void requestPreset(String name) {
    presetRequest.value = null;
    presetRequest.value = name;
  }


  @override
  State<HomeSectionPreferences> createState() => _HomeSectionPreferencesState();
}

class _HomeSectionPreferencesState extends State<HomeSectionPreferences> {
  Set<String> _visible = {...HomeSectionPreferences.defaultVisible};
  String get _key => 'hh_home_sections_v1_${widget.userId}';

  @override
  void initState() {
    super.initState();
    HomeSectionPreferences.presetRequest.addListener(_applyPreset);
    _load();
  }

  void _applyPreset() {
    final preset = HomeSectionPreferences.presetRequest.value;
    if (preset == null || !mounted) return;
    _save(HomeSectionPreferences.preset(preset));
  }

  @override
  void dispose() {
    HomeSectionPreferences.presetRequest.removeListener(_applyPreset);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HomeSectionPreferences oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _visible = {...HomeSectionPreferences.defaultVisible};
      _load();
    }
  }

  Future<void> _load() async {
    final expected = widget.userId;
    try {
      final saved = await SharedPreferencesAsync().getStringList(_key);
      if (!mounted || widget.userId != expected) return;
      setState(() {
        _visible = saved == null
            ? {...HomeSectionPreferences.defaultVisible}
            : saved.where(HomeSectionPreferences.sections.containsKey).toSet();
      });
    } catch (_) {
      // Se mantienen los valores por defecto sin romper Inicio.
    }
  }

  Future<void> _save(Set<String> selection) async {
    final before = {..._visible};
    setState(() => _visible = selection);
    try {
      await SharedPreferencesAsync().setStringList(
        _key, selection.toList()..sort());
    } catch (_) {
      if (!mounted) return;
      setState(() => _visible = before);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No se guardaron los ajustes de Inicio.'),
      ));
    }
  }

  Future<void> _configure() async {
    final chosen = {..._visible};
    final result = await showModalBottomSheet<Set<String>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: FractionallySizedBox(
            heightFactor: .76,
            child: Column(children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Text('Personalizar Inicio',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text('Elige qué tarjetas se muestran. '
                  'Las funciones permanecen accesibles desde sus secciones.',
                  textAlign: TextAlign.center),
              ),
              const SizedBox(height: 10),
              Expanded(child: ListView(
                children: [
                  for (final entry in HomeSectionPreferences.sections.entries)
                    SwitchListTile.adaptive(
                      key: ValueKey('home-section-toggle-${entry.key}'),
                      title: Text(entry.value),
                      value: chosen.contains(entry.key),
                      onChanged: (enabled) => update(() {
                        if (enabled) {
                          chosen.add(entry.key);
                        } else {
                          chosen.remove(entry.key);
                        }
                      }),
                    ),
                ],
              )),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  TextButton(
                    onPressed: () => update(() {
                      chosen
                        ..clear()
                        ..addAll(HomeSectionPreferences.defaultVisible);
                    }),
                    child: const Text('Restablecer'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.pop(sheetContext, {...chosen}),
                    child: const Text('Guardar'),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
    if (result != null && mounted) await _save(result);
  }

  @override
  Widget build(BuildContext context) {
    // Durante la lectura de preferencias mostrar el diseño básico; nunca
    // exponer datos de otra cuenta aunque el widget se reutilice.
    return widget.builder(context, _visible, _configure);
  }
}
