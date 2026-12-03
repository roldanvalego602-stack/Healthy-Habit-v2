import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'editar_perfil_screen.dart';
import 'informacion_app_screen.dart';
import '../sesion/sobre_nosotros_screen.dart';
import '../../tema/healthy_theme.dart';
import '../../tema/healthy_visual_mode.dart';
import '../../tema/healthy_celebration.dart';
import '../../servicios/healthy_reminders_service.dart';
import 'healthy_feedback_screen.dart';
import '../../servicios/healthy_retro_sound_service.dart';
import '../../servicios/healthy_voice_guide.dart';
import '../../servicios/healthy_haptics.dart';
import '../../tema/healthy_magic_guide.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const green = Color(0xFF198568);
  Color get navy => Theme.of(context).colorScheme.onSurface;
  Color get muted => Theme.of(context).colorScheme.onSurfaceVariant;
  Color get bg => Theme.of(context).scaffoldBackgroundColor;
  Color get panel => Theme.of(context).colorScheme.surface;
  Color get panelBorder => Theme.of(context).colorScheme.outlineVariant;
  static const categories = [
    'Alimentación',
    'Hidratación',
    'Energía',
    'Bienestar',
  ];
  static const defaults = <String, dynamic>{
    'analizarHistorialIA': false,
    'sonidosApp': true,
    'vibracionHaptica': true,
    'animacionesDivertidas': true,
    'mostrarRachaAmigos': true,
    'permitirReacciones': true,
    'permitirRecordatorios': false,
    'recordatorioHabito': true,
    'recordatorioRacha': true,
    'recordatorioDesafios': false,
    'recordatorioExploracion': true,
    'recordatorioAsistente': true,
    'recordatorioTienda': true,
    'recordatorioCatalogo': true,
    'descansoSemanal': true,
    'mostrarXp': true,
    'mostrarPuntos': true,
    'mostrarNivelPerfil': true,
    'mostrarRachasDiarias': true,
    'efectosRecompensa': true,
    'modoDiscreto': false,
    'objetivoPrincipal': 'Mejorar mi bienestar',
    'categoriasInteres': <String>[
      'Alimentación',
      'Hidratación',
      'Energía',
      'Bienestar',
    ],
    'dificultad': 'Moderado',
    'interesesConfigurados': false,
    'frecuencia': 'Diaria',
    'tema': 'Sistema',
    'estiloVisual': 'Healthy Original',
    'modoVisual': 'Normal',
    'tamanoTexto': 'Normal',
    'idioma': 'Español',
    'visibilidadLogros': 'Solo amigos',
    'desafiosDe': 'Todos',
    'horarioRecordatorio': '09:00',
  };

  late final FirebaseFirestore db;
  final auth = FirebaseAuth.instance;
  Map<String, dynamic> settings = Map.of(defaults);
  bool loading = true;
  bool saving = false;

  DocumentReference<Map<String, dynamic>>? get userRef {
    final user = auth.currentUser;
    return user == null ? null : db.collection('users').doc(user.uid);
  }

  @override
  void initState() {
    super.initState();
    db = FirebaseFirestore.instanceFor(
      app: Firebase.app(),
      databaseId: 'default',
    );
    _load();
  }

  Future<void> _load() async {
    try {
      final ref = userRef;
      if (ref == null) throw StateError('Debes iniciar sesión.');
      final snap = await ref.get();
      final stored = snap.data()?['settings'];
      if (!mounted) return;
      setState(() {
        settings = {
          ...defaults,
          if (stored is Map) ...Map<String, dynamic>.from(stored),
          // La selección local se aplica incluso sin conexión Firebase.
          'tema': HealthyThemeController.label(HealthyThemeController.instance.mode),
          'estiloVisual': HealthyThemeController.instance.style.label,
          'modoVisual': HealthyVisualController.label(HealthyVisualController.instance.mode),
        };
        loading = false;
      });
      HealthyRetroSoundService.setEnabled(settings['sonidosApp'] != false);
      // Recupera el ajuste real de la cuenta sin prometer que Android
      // disponga físicamente de un motor háptico habilitado.
      try {
        await HealthyHaptics.setEnabled(settings['vibracionHaptica'] != false);
      } catch (_) {
        // Si no puede guardarse localmente, el ajuste remoto sigue visible.
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        settings['tema'] = HealthyThemeController.label(HealthyThemeController.instance.mode);
        settings['estiloVisual'] = HealthyThemeController.instance.style.label;
        settings['modoVisual'] = HealthyVisualController.label(HealthyVisualController.instance.mode);
        loading = false;
      });
      _message('No se pudieron cargar tus preferencias: $e');
    }
  }

  Future<void> _save(String key, dynamic value) async {
    // La apariencia se aplica inmediatamente y se conserva en el dispositivo.
    // La copia en Firestore es opcional; no revierte la preferencia local.
    if (key == 'tema') {
      try {
        await HealthyThemeController.instance.select(
          HealthyThemeController.parse(value.toString()),
        );
      } catch (e) {
        _message('No se pudo guardar el tema en este dispositivo: $e');
        return;
      }
      if (mounted) setState(() => settings[key] = value);
      try {
        await userRef?.set({
          'settings': {'tema': value},
        }, SetOptions(merge: true));
      } catch (_) {
        // El tema sigue disponible sin conexión.
      }
      return;
    }
    if (key == 'estiloVisual') {
      try {
        await HealthyThemeController.instance.selectStyle(
          HealthyThemeController.parseStyle(value.toString()),
        );
      } catch (e) {
        _message('No se pudo guardar el estilo visual: $e');
        return;
      }
      if (mounted) setState(() => settings[key] = value);
      // Selección local: sin sincronización ni compra automática.
      return;
    }
    if (key == 'modoVisual') {
      try {
        await HealthyVisualController.instance.select(
          HealthyVisualController.parse(value.toString()),
        );
      } catch (e) {
        _message('No se pudo guardar el modo visual: $e');
        return;
      }
      if (mounted) setState(() => settings[key] = value);
      try {
        await userRef?.set({
          'settings': {'modoVisual': value},
        }, SetOptions(merge: true));
      } catch (_) {
        // La preferencia global sigue activa sin conexión.
      }
      return;
    }
    final before = settings[key];
    const reminderKeys = {
      'permitirRecordatorios',
      'horarioRecordatorio',
      'recordatorioHabito',
      'recordatorioRacha',
      'recordatorioDesafios',
      'recordatorioExploracion',
      'recordatorioAsistente',
      'recordatorioTienda',
      'recordatorioCatalogo',
      'descansoSemanal',
      'sonidosApp',
      'vibracionHaptica',
    };
    setState(() {
      settings[key] = value;
      saving = true;
    });
    DocumentReference<Map<String, dynamic>>? ref;
    var committed = false;
    try {
      ref = userRef;
      if (ref == null) throw StateError('Sesión cerrada');
      await ref.set({
        'settings': {
          key: value,
          if (key == 'categoriasInteres') 'interesesConfigurados': true,
        },
      }, SetOptions(merge: true));
      committed = true;
      if (reminderKeys.contains(key)) {
        final active = await HealthyRemindersService.instance.synchronize(
          settings,
          askPermission: key == 'permitirRecordatorios' && value == true,
        );
        if (!active && settings['permitirRecordatorios'] == true) {
          throw StateError(
            'Android no tiene habilitadas las notificaciones. '
            'Permítelas en los ajustes del teléfono.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => settings[key] = before);
        _message('No se aplicó el cambio: $e');
      }
      if (committed && ref != null) {
        try {
          await ref.set({
            'settings': {key: before},
          }, SetOptions(merge: true));
          if (reminderKeys.contains(key)) {
            await HealthyRemindersService.instance.synchronize(settings);
          }
        } catch (_) {
          if (mounted) {
            _message('No se pudo restaurar la preferencia. Comprueba tu conexión.');
          }
        }
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  bool _bool(String key) => settings[key] == true;
  String _str(String key) => (settings[key] ?? defaults[key] ?? '').toString();
  void _message(String text) {
    if (!mounted) return;
    HealthyNotice.show(context, text,
      error: text.startsWith('No se pudo') ||
          text.startsWith('No se aplicó'));
  }

  void _betaUnavailable(String feature, {String? detail}) {
    HealthyNotice.beta(context, feature: feature, detail: detail);
  }

  void _page(String tipo) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => InformacionAppScreen(tipo: tipo)),
  );

  Future<void> _choose(String key, String title, List<String> options) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder:
          (ctx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RadioGroup<String>(
                groupValue: _str(key),
                onChanged: (value) {
                  if (value != null) {
                    Navigator.pop(ctx, value);
                  }
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    for (final option in options)
                      RadioListTile<String>(
                        title: Text(option),
                        value: option,
                      ),
                  ],
                ),
              ),
            ),
          ),
    );
    if (chosen != null && chosen != _str(key)) await _save(key, chosen);
  }

  Future<void> _categories() async {
    final selected = Set<String>.from(
      (settings['categoriasInteres'] as List?)?.map((e) => e.toString()) ??
          categories,
    );
    final result = await showDialog<List<String>>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, update) => AlertDialog(
                  title: const Text('Categorías de interés'),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children:
                        categories
                            .map(
                              (c) => CheckboxListTile(
                                title: Text(c),
                                value: selected.contains(c),
                                onChanged:
                                    (v) => update(() {
                                      if (v == true) {
                                        selected.add(c);
                                      } else {
                                        selected.remove(c);
                                      }
                                    }),
                              ),
                            )
                            .toList(),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton(
                      onPressed:
                          selected.isEmpty
                              ? null
                              : () => Navigator.pop(ctx, selected.toList()),
                      child: const Text('Guardar'),
                    ),
                  ],
                ),
          ),
    );
    if (result != null) await _save('categoriasInteres', result);
  }

  Future<void> _editEmail() async {
    final user = auth.currentUser;
    if (user == null) return;
    final ctrl = TextEditingController(text: user.email ?? '');
    final email = await showDialog<String>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Cambiar correo'),
            content: TextField(
              controller: ctrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Nuevo correo electrónico',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                child: const Text('Continuar'),
              ),
            ],
          ),
    );
    ctrl.dispose();
    if (email == null || email.isEmpty || !email.contains('@')) return;
    try {
      await user.verifyBeforeUpdateEmail(email);
      _message(
        'Revisa el correo de verificación. Puede requerirse iniciar sesión de nuevo.',
      );
    } on FirebaseAuthException catch (e) {
      _message(
        e.code == 'requires-recent-login'
            ? 'Por seguridad, cierra sesión, vuelve a entrar y repite el cambio.'
            : 'No se pudo cambiar el correo: ${e.message ?? e.code}',
      );
    }
  }

  Future<void> _resetPassword() async {
    final email = auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      _message('Esta cuenta no tiene correo asociado.');
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Restablecer contraseña'),
            content: Text(
              '¿Enviar un enlace para cambiar tu contraseña a $email?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Enviar'),
              ),
            ],
          ),
    );
    if (yes != true) return;
    try {
      await auth.sendPasswordResetEmail(email: email);
      _message('Enlace enviado a $email');
    } on FirebaseAuthException catch (e) {
      _message('No se pudo enviar: ${e.message ?? e.code}');
    }
  }

  Future<void> _showVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Versión de Healthy Habit'),
          content: Text(
            'Versión: ${info.version}\n'
            'Compilación: ${info.buildNumber}\n'
            'Paquete: ${info.packageName}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    } catch (e) {
      _message('No se pudo consultar la versión instalada: $e');
    }
  }

  Future<void> _showEvidence() async {
    final ref = userRef;
    if (ref == null) return;
    try {
      final snap = await ref.collection('temporary_habit_evidence').get();
      if (!mounted) return;
      final now = DateTime.now();
      final active =
          snap.docs.where((doc) {
            final expires = doc.data()['expiresAt'];
            return expires is! Timestamp || expires.toDate().isAfter(now);
          }).length;
      await showDialog<void>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('Evidencias temporales'),
              content: Text(
                'Documentos encontrados: ${snap.size}\nEvidencias aún vigentes: $active\n\nLas fotos se almacenan temporalmente y su limpieza depende del servicio de evidencias de la aplicación.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
      );
    } catch (e) {
      _message('No se pudieron consultar las evidencias: $e');
    }
  }

  Future<void> _deleteAccount() async {
    final user = auth.currentUser;
    if (user == null) return;
    // No se ofrece borrado parcial: eliminar solo Auth dejaría datos personales huérfanos.
    await showDialog<void>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Eliminar cuenta'),
            content: const Text(
              'Esta acción requiere un proceso seguro de eliminación integral de Authentication, Firestore y evidencias. Todavía no existe un servicio de backend verificado para hacerlo sin dejar datos huérfanos. No se ha eliminado nada.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Entendido'),
              ),
            ],
          ),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 0, 10),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: green),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      color: green,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: .6,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: panelBorder),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: panelBorder),
                    children[i],
                  ],
                ],
              ),
            ),
          ],
        ),
      );

  Widget _action(
    String title,
    VoidCallback onTap, {
    String? value,
    String? subtitle,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(
      title,
      style: TextStyle(
        color: navy,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
      ),
    ),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
        Icon(Icons.chevron_right, color: muted, size: 19),
      ],
    ),
    onTap: onTap,
  );

  Widget _toggle(String key, String title, {String? subtitle}) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(
          title,
          style: TextStyle(
            color: navy,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle:
            subtitle == null
                ? null
                : Text(
                  subtitle,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
        value: _bool(key),
        activeTrackColor: green,
        onChanged: saving ? null : (v) async {
          await _save(key, v);
          if (key == 'sonidosApp' && mounted && settings[key] == v) {
            HealthyRetroSoundService.setEnabled(v);
          }
          // Comprobación inmediata y perceptible del ajuste en Android.
          if (key == 'vibracionHaptica' && mounted &&
              settings[key] == v) {
            await HealthyHaptics.setEnabled(v);
            if (v) await HealthyHaptics.success();
          }
        },
      );

  void _openSoundLibrary() {
    const options = <(String, String, IconData)>[
      ('tap', 'Navegación · madera suave', Icons.touch_app_outlined),
      ('open', 'Catálogo · apertura aérea', Icons.menu_book_outlined),
      ('guide', 'Guía mágica · cristales', Icons.auto_awesome_rounded),
      ('talk', 'Mr. Healthy · voz digital', Icons.chat_bubble_outline),
      ('habit_register', 'Registrar hábito · confirmación', Icons.task_alt_outlined),
      ('habit', 'Completar hábito · éxito', Icons.check_circle_outline),
      ('streak_reward', 'Recompensa de racha · continuidad', Icons.local_fire_department_outlined),
      ('coins_gain', 'Ganar Habit Coins · monedas', Icons.savings_outlined),
      ('level_up', 'Subir de nivel · arpegio', Icons.trending_up_rounded),
      ('reward', 'Recompensa · destello', Icons.redeem_outlined),
      ('purchase', 'Tienda · compra confirmada', Icons.shopping_bag_outlined),
      ('equip', 'Armario · objeto equipado', Icons.checkroom_outlined),
      ('achievement', 'Logro · celebración', Icons.emoji_events_outlined),
      ('friend', 'Amistad · conexión', Icons.people_outline),
      ('error', 'Error · aviso discreto', Icons.error_outline),
    ];
    var playing = false;
    String? diagnostic;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Identidad sonora · Healthy Habit',
                style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text(
                'Quince sonidos originales. Prueba con el volumen multimedia '
                'del teléfono activado.'),
              const SizedBox(height: 9),
              if (diagnostic != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: SelectableText(
                    diagnostic!,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              SizedBox(
                height: MediaQuery.sizeOf(sheetContext).height * 0.48,
                child: ListView(
                  children: [
                    for (final (kind, title, icon) in options)
                      ListTile(
                        leading: Icon(icon),
                        title: Text(title),
                        trailing: playing
                            ? const Icon(Icons.hourglass_top_rounded)
                            : const Icon(Icons.play_arrow_rounded),
                        enabled: !playing && _bool('sonidosApp'),
                        onTap: () async {
                          setSheetState(() {
                            playing = true;
                            diagnostic = 'Reproduciendo $title...';
                          });
                          final result = await HealthyRetroSoundService.preview(kind);
                          if (!sheetContext.mounted) return;
                          setSheetState(() {
                            playing = false;
                            diagnostic = result;
                          });
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Si Android confirma la reproducción pero no escuchas nada, '
                'verifica el volumen multimedia o la salida Bluetooth.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Inicia sesión para configurar tu cuenta.')),
      );
    }
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final selected = (settings['categoriasInteres'] as List?)?.join(', ') ?? '';
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        title: Text(
          'Configuración',
          style: TextStyle(color: navy, fontWeight: FontWeight.w900),
        ),
        actions: [
          if (saving)
            const Padding(
              padding: EdgeInsets.all(15),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          _section('CUENTA', Icons.person_outline, [
            _action(
              'Editar perfil',
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditarPerfilScreen()),
              ),
            ),
            _action(
              'Cambiar correo electrónico',
              _editEmail,
              value: user.email ?? 'Sin correo',
            ),
            _action('Cambiar contraseña', _resetPassword),
            _action(
              'Foto o avatar',
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditarPerfilScreen()),
              ),
              subtitle: 'Gestionar desde Editar perfil',
            ),
            _action(
              'Nombre de usuario',
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditarPerfilScreen()),
              ),
              value: 'Editar',
            ),
          ]),
          _section('PREFERENCIAS DE HÁBITOS', Icons.tune, [
            _action(
              'Objetivo principal',
              () => _choose('objetivoPrincipal', 'Objetivo principal', [
                'Mejorar mi bienestar',
                'Beber más agua',
                'Alimentarme mejor',
                'Tener más energía',
                'Mantener constancia',
              ]),
              value: _str('objetivoPrincipal'),
              subtitle: 'Se guarda como preferencia; aún no genera un plan automático.',
            ),
            _action('Categorías de interés', _categories, value: selected,
              subtitle: 'Prioriza recomendaciones de estas categorías.'),
            _action(
              'Nivel de dificultad',
              () => _choose('dificultad', 'Dificultad', [
                'Fácil',
                'Moderado',
                'Difícil',
              ]),
              value: _str('dificultad'),
              subtitle: 'Ordena sugerencias según la dificultad preferida; no altera metas ni XP.',
            ),
            _action(
              'Frecuencia de hábitos',
              () => _betaUnavailable('Frecuencia general',
                detail: 'Las metas individuales siguen funcionando.'),
              value: _str('frecuencia'),
              subtitle: 'Aún no reprograma tus hábitos activos.',
            ),
            _action(
              'Máximo de hábitos activos',
              () => _message(
                'Los espacios activos dependen de los desbloqueos del sistema de Hábitos; no se pueden aumentar desde Configuración.',
              ),
              value: 'Según desbloqueos',
            ),
            _action(
              'Recalcular mis recomendaciones',
              () => _betaUnavailable('Recalcular recomendaciones',
                detail: 'Las sugerencias se actualizan al consultar Hábitos.'),
              subtitle: 'La selección utiliza intereses, dificultad y progreso',
            ),
          ]),
          _section('ASISTENTE IA', Icons.auto_awesome_outlined, [
            _toggle(
              'analizarHistorialIA',
              'Permitir análisis del historial',
              subtitle:
                  'Consentimiento guardado; Mr.Healthy debe consultar este ajuste antes de analizar datos.',
            ),
          ]),
          _section('PRIVACIDAD Y DATOS', Icons.shield_outlined, [
            _action('Ver información de privacidad', () => _page('privacidad')),
            _action('Evidencias temporales guardadas', _showEvidence),
            _action(
              'Eliminar mi cuenta definitivamente',
              _deleteAccount,
              subtitle: 'Requiere eliminación segura desde backend',
            ),
          ]),
          ExpansionTile(
            key: const ValueKey('configuracion-menu-accesibilidad'),
            leading: const Icon(Icons.accessibility_new_rounded),
            title: const Text('ACCESIBILIDAD', style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('Mostrar u ocultar herramientas de accesibilidad'),
            initiallyExpanded: false,
            children: [
            ValueListenableBuilder<bool>(
              valueListenable: HealthyVoiceGuide.instance.easyNavigation,
              builder: (context, active, _) => SwitchListTile.adaptive(
                key: const ValueKey('configuracion-navegacion-asistida'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Menú de navegación asistida'),
                subtitle: const Text(
                  'Activa un menú con controles grandes para cambiar '
                  'de sección, abrir el asistente y escuchar instrucciones.'),
                value: active,
                onChanged: (value) async {
                  try {
                    await HealthyVoiceGuide.instance.setEasyNavigation(value);
                  } catch (_) {
                    if (mounted) {
                      _message('No se pudo guardar la navegación asistida.');
                    }
                  }
                },
              ),
            ),

            ValueListenableBuilder<bool>(
              valueListenable: HealthyVoiceGuide.instance.enabled,
              builder: (context, active, _) => SwitchListTile(
                key: const ValueKey('configuracion-lector-healthy-habit'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Lectura por voz de Healthy Habit'),
                subtitle: const Text(
                  'Lee las secciones al navegar, sin activar TalkBack. '
                  'Utiliza la voz TTS instalada en Android.'),
                value: active,
                activeTrackColor: green,
                onChanged: (value) async {
                  try {
                    await HealthyVoiceGuide.instance.setEnabled(value);
                    if (value) {
                      await HealthyVoiceGuide.instance.speak(
                        'Lector de Healthy Habit activado. '
                        'Puedes escuchar la sección al navegar.',
                      );
                    }
                  } catch (_) {
                    if (mounted) {
                      _message(
                        'No se pudo activar la lectura. '
                        'Comprueba las voces TTS del teléfono.');
                    }
                  }
                },
              ),
            ),
            _action(
              'Probar lectura en voz alta',
              () async {
                try {
                  await HealthyVoiceGuide.instance.speak(
                    'Hola, soy Mr. Healthy. '
                    'Te acompaño a completar tus hábitos saludables.',
                    preview: true,
                  );
                } catch (_) {
                  if (mounted) {
                    _message(
                      'Este dispositivo no dispone de síntesis de voz compatible.');
                  }
                }
              },
              subtitle: 'Prueba la voz sin cambiar la configuración.',
            ),
            _action(
              'Detener lectura',
              () => HealthyVoiceGuide.instance.stop(),
              subtitle: 'Interrumpe la voz inmediatamente.',
            ),
            _action(
              'Guía del UFO para Configuración',
              () => HealthyMagicGuide.open(context, 'configuracion'),
              subtitle: 'Explica accesibilidad, privacidad y controles.',
            ),
            AnimatedBuilder(
              animation: HealthyVisualController.instance,
              builder: (context, _) => SwitchListTile(
                key: const ValueKey('configuracion-alto-contraste'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Alto contraste'),
                subtitle: const Text(
                  'Refuerza el contraste de controles Material. '
                  'Se aplica también antes de iniciar sesión.'),
                value: HealthyVisualController.instance.highContrast,
                onChanged: (value) async {
                  try {
                    await HealthyVisualController.instance
                        .setHighContrast(value);
                  } catch (_) {
                    if (mounted) {
                      _message('No fue posible guardar el alto contraste.');
                    }
                  }
                },
              ),
            ),
            _action(
              'Compatibilidad con TalkBack',
              () => showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Lector de pantalla'),
                  content: const Text(
                    'El lector de Healthy Habit se activa aquí mismo, ' 
                    'sin necesitar TalkBack. Como opción adicional, ' 
                    'Healthy Habit utiliza etiquetas accesibles y '
                    'controles de Android compatibles con TalkBack. '
                    'Para activar el lector, abre los ajustes de '
                    'Accesibilidad de Android y selecciona TalkBack. '
                    'El lector se controla desde el sistema.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Entendido'),
                    ),
                  ],
                ),
              ),
              subtitle: 'Instrucciones para activar TalkBack en Android',
            ),
            ],
          ),
          _section('EXPERIENCIA VISUAL', Icons.visibility_outlined, [
            _action(
              'Tema',
              () => _choose('tema', 'Tema', ['Sistema', 'Claro', 'Oscuro']),
              value: _str('tema'),
            ),
            _action(
              'Estilo visual',
              () => _choose('estiloVisual', 'Estilo visual',
                ['Healthy Original', 'Navidad Esmeralda']),
              value: _str('estiloVisual'),
              subtitle: 'Personaliza la paleta sin cambiar Claro / Oscuro',
            ),
            _action(
              'Modo visual',
              () => _choose('modoVisual', 'Rendimiento visual', ['Lite', 'Normal']),
              value: _str('modoVisual'),
              subtitle: 'Lite reduce animaciones y efectos sin quitar funciones',
            ),
            ValueListenableBuilder<bool>(
              valueListenable: HealthyUfoVisibility.enabled,
              builder: (context, visible, _) => SwitchListTile(
                key: const ValueKey('configuracion-mostrar-ufo'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('Mostrar UFO de Mr. Healthy',
                    style: TextStyle(color: navy, fontSize: 13.5,
                        fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'Oculta el radar flotante y sus sugerencias. '
                  'Puedes activarlo de nuevo aquí.',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
                value: visible,
                activeTrackColor: green,
                onChanged: (value) async {
                  try {
                    await HealthyUfoVisibility.setEnabled(value);
                  } catch (_) {
                    if (mounted) {
                      _message('No se pudo guardar la preferencia del UFO.');
                    }
                  }
                },
              ),
            ),
            _action(
              'Ver animación de Mr. Healthy',
              () => showDialog<void>(
                context: context,
                builder: (dialogContext) {
                  final reduceMotion =
                      MediaQuery.disableAnimationsOf(dialogContext) ||
                      HealthyVisualController.instance.isLite;
                  return AlertDialog(
                    title: const Text('Mr. Healthy curioso'),
                    content: Semantics(
                      image: true,
                      label: reduceMotion
                          ? 'Mr. Healthy, ilustración estática'
                          : 'Animación de Mr. Healthy curioso',
                      child: SizedBox(
                        width: 320,
                        height: 184,
                        child: reduceMotion
                            ? Image.asset(
                                'assets/logo/MrHealty.png',
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              )
                            : Image.asset(
                                'Mr. Healthy curioso.gif',
                                key: const ValueKey('ajustes-mr-healthy-curioso'),
                                cacheWidth: 640,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.low,
                                excludeFromSemantics: true,
                                errorBuilder: (_, __, ___) => Image.asset(
                                  'assets/logo/MrHealty.png',
                                  fit: BoxFit.contain,
                                  excludeFromSemantics: true,
                                ),
                              ),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Cerrar'),
                      ),
                    ],
                  );
                },
              ),
              subtitle: 'Reproduce la nueva animación; respeta el movimiento reducido.',
            ),
            _toggle('sonidosApp', 'Sonidos de la app'),
            _action(
              'Escuchar sonidos originales',
              () => _openSoundLibrary(),
              subtitle: 'Prueba quince efectos propios de Healthy Habit',
            ),
            _toggle('vibracionHaptica', 'Vibración háptica',
              subtitle: 'Respeta las preferencias de vibración de Android.'),
            _action(
              'Probar vibración',
              () async {
                if (!HealthyHaptics.enabled.value) {
                  HealthyNotice.show(context,
                    'Activa primero Vibración háptica en estos ajustes.');
                  return;
                }
                await HealthyHaptics.success();
                if (!context.mounted) return;
                HealthyNotice.show(context,
                  'Se solicitó vibración al dispositivo. '
                  'Si no se percibe, revisa los ajustes hápticos de Android.');
              },
              subtitle: 'Prueba la respuesta sin modificar tu cuenta.',
            ),
            _toggle('animacionesDivertidas', 'Animaciones divertidas',
              subtitle: 'Reduce animaciones compatibles con HealthyVisualEffects en toda la app.'),
            _action(
              'Tamaño de texto',
              () => _choose('tamanoTexto', 'Tamaño de texto', [
                'Pequeño',
                'Normal',
                'Grande',
              ]),
              value: _str('tamanoTexto'),
            ),
            _action(
              'Idioma',
              () => _choose('idioma', 'Idioma', ['Español']),
              value: _str('idioma'),
            ),
          ]),
          _section('CONFIGURACIÓN SOCIAL', Icons.people_outline, [
            _action(
              'Quién puede ver mis logros',
              () => _choose('visibilidadLogros', 'Visibilidad de logros', [
                'Todos',
                'Solo amigos',
                'Solo yo',
              ]),
              value: _str('visibilidadLogros'),
              subtitle: 'Aún no restringe el acceso a logros. Requiere reglas de Firestore.',
            ),
            _action(
              'Quién puede enviarme desafíos',
              () => _betaUnavailable('Permisos de invitación a desafíos',
                detail: 'Aún no se aplican las restricciones en el servidor.'),
              value: _str('desafiosDe'),
              subtitle: 'Aún no restringe invitaciones a desafíos.',
            ),
            _toggle('mostrarRachaAmigos', 'Mostrar racha a mis amigos'),
            _toggle('permitirReacciones', 'Permitir reacciones',
              subtitle: 'Pendiente de conectarse con los módulos sociales.'),
            _action(
              'Administrar usuarios bloqueados',
              () => _betaUnavailable('Administrar usuarios bloqueados',
                detail: 'Todavía no existe un bloqueo efectivo de cuentas.'),
            ),
          ]),
          _section('RECORDATORIOS', Icons.notifications_none, [
            _toggle(
              'permitirRecordatorios',
              'Permitir recordatorios',
              subtitle:
                  'Programa avisos locales aproximados; Android puede retrasarlos.',
            ),
            _action('Horario preferido', () async {
              final parts = _str('horarioRecordatorio').split(':');
              final time = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: int.tryParse(parts.first) ?? 9,
                  minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
                ),
              );
              if (time != null) {
                await _save(
                  'horarioRecordatorio',
                  '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                );
              }
            }, value: _str('horarioRecordatorio')),
            _toggle('recordatorioHabito', 'Recordatorios por hábito',
              subtitle: 'Se programa a la hora preferida si los avisos están activados.'),
            _toggle('recordatorioRacha', 'Recordatorio de racha',
              subtitle: 'Se programa a la hora preferida si los avisos están activados.'),
            _toggle('recordatorioDesafios', 'Recordatorios de desafíos',
              subtitle: 'Se programa a la hora preferida si los avisos están activados.'),
            _toggle('recordatorioExploracion', 'Ideas de hábitos y rutinas',
              subtitle: 'Sugerencias locales durante el día, si autorizas avisos.'),
            _toggle('recordatorioAsistente', 'Preguntas para Mr. Healthy',
              subtitle: 'Propuestas de consultas al asistente.'),
            _toggle('recordatorioCatalogo', 'Explorar el catálogo',
              subtitle: 'Curiosidades e invitaciones a revisar alimentos.'),
            _toggle('recordatorioTienda', 'Visitar la tienda',
              subtitle: 'Invita a consultar artículos, sin prometer ofertas nuevas.'),
            _toggle('descansoSemanal', 'Descanso semanal',
              subtitle: 'Omite los recordatorios los domingos; no cambia tus metas.'),
          ]),
          _section('GAMIFICACIÓN', Icons.emoji_events_outlined, [
            _toggle('mostrarXp', 'Mostrar XP lograda'),
            _toggle('mostrarPuntos', 'Mostrar Habit Coins'),
            _toggle('mostrarNivelPerfil', 'Mostrar nivel en perfil'),
            _toggle('mostrarRachasDiarias', 'Mostrar rachas diarias'),
            _toggle('efectosRecompensa', 'Efectos visuales de recompensa'),
            _toggle('modoDiscreto', 'Modo discreto',
              subtitle: 'Oculta datos en tu perfil y efectos de compra; faltan otros módulos.'),
          ]),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              'Los ajustes de visualización, funciones sociales, IA y avisos se guardan en tu cuenta. Para aplicarlos en todas las pantallas, cada módulo debe leer estas preferencias.',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ),
          _section('INFORMACIÓN Y SOPORTE', Icons.info_outline, [
            _action('Sobre nosotros', () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SobreNosotrosScreen()))),
            _action('Acerca de Healthy Habit', () => _page('acerca')),
            _action('Términos de uso', () => _page('terminos')),
            _action('Aviso de privacidad', () => _page('privacidad')),
            _action(
              'Versión de la aplicación',
              _showVersion,
              value: 'Ver detalle',
            ),
            _action('Ayuda y soporte técnico', () => _page('ayuda')),
            _action('Comentarios y dudas', () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => const HealthyFeedbackScreen())),
              subtitle: 'Envía sugerencias, preguntas o reportes durante la beta'),
          ]),
        ],
      ),
    );
  }
}
