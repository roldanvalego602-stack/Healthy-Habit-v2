import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Destinos permitidos: nunca ejecuta compras, borra datos ni confirma hábitos.
class HealthyCommand {
  const HealthyCommand(this.id, this.title, this.hint, this.icon,
      this.terms);
  final String id;
  final String title;
  final String hint;
  final IconData icon;
  final String terms;
}

class HealthyCommandPalette extends StatefulWidget {
  const HealthyCommandPalette({super.key});

  static const commands = <HealthyCommand>[
    HealthyCommand('inicio', 'Inicio', 'Volver al panel principal',
      Icons.home_rounded, 'casa home nivel monedas'),
    HealthyCommand('habitos', 'Hábitos', 'Consultar y registrar mis hábitos',
      Icons.track_changes_rounded, 'agua comida registrar rutina'),
    HealthyCommand('tienda', 'Tienda', 'Ver las ofertas y recompensas',
      Icons.storefront_rounded, 'comprar habit coins ofertas'),
    HealthyCommand('catalogo', 'Catálogo', 'Buscar alimentos y ejercicios',
      Icons.menu_book_rounded, 'buscar comparar comida ejercicio'),
    HealthyCommand('perfil', 'Perfil', 'Mis ajustes y mi actividad',
      Icons.person_rounded, 'configuracion accesibilidad'),
    HealthyCommand('chatbot', 'Mr. Healthy', 'Preguntar al asistente',
      Icons.smart_toy_outlined, 'chat ayuda preguntar'),
    HealthyCommand('notificaciones', 'Notificaciones', 'Ver mis avisos',
      Icons.notifications_none_rounded, 'mensajes avisos'),
    HealthyCommand('racha', 'Mi racha', 'Consultar los días y recompensas',
      Icons.local_fire_department_rounded, 'racha premio recompensa'),
  ];

  static List<HealthyCommand> search(String query) {
    final text = query.toLowerCase().trim();
    if (text.isEmpty) return commands;
    return commands.where((command) =>
      ('${command.title} ${command.hint} ${command.terms}')
          .toLowerCase().contains(text)).toList(growable: false);
  }

  static Future<String?> open(BuildContext context) =>
      showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (_) => const HealthyCommandPalette(),
      );

  @override
  State<HealthyCommandPalette> createState() =>
      _HealthyCommandPaletteState();
}

class _HealthyCommandPaletteState extends State<HealthyCommandPalette> {
  static const _recentKey = 'healthy_command_recent_v1';
  String _search = '';
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final values = await SharedPreferencesAsync().getStringList(_recentKey);
    if (mounted) setState(() => _recent = values ?? []);
  }

  Future<void> _select(HealthyCommand command) async {
    // Cerrar antes de guardar, para que una falla de disco no bloquee navegación.
    Navigator.of(context).pop(command.id);
    try {
      final next = [command.id, ..._recent.where((id) => id != command.id)]
          .take(4).toList();
      await SharedPreferencesAsync().setStringList(_recentKey, next);
    } catch (_) {
      // El historial es una preferencia opcional.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filtered = HealthyCommandPalette.search(_search);
    final ordered = _search.trim().isNotEmpty ? filtered : [
      ..._recent.map((id) => filtered.where((item) => item.id == id))
          .expand((entries) => entries),
      ...filtered.where((item) => !_recent.contains(item.id)),
    ];
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: FractionallySizedBox(
        heightFactor: .77,
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: Row(children: [
              Icon(Icons.bolt_rounded),
              SizedBox(width: 9),
              Expanded(child: Text('Ir directo a…',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: TextField(
              key: const ValueKey('healthy-command-search'),
              autofocus: true,
              onChanged: (value) => setState(() => _search = value),
              decoration: InputDecoration(
                hintText: 'Escribe: racha, hábitos, comparar…',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: colors.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(17),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('No hay destinos con ese nombre.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                    itemCount: ordered.length,
                    itemBuilder: (context, i) {
                      final command = ordered[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: ListTile(
                          key: ValueKey('healthy-command-${command.id}'),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15)),
                          tileColor: colors.surfaceContainerLow,
                          leading: Icon(command.icon, color: colors.primary),
                          title: Text(command.title,
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(command.hint),
                          trailing: const Icon(Icons.arrow_outward_rounded),
                          onTap: () => _select(command),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}
