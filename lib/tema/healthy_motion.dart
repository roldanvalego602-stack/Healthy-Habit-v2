import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'healthy_visual_mode.dart';
import 'cosmos_theme.dart';
import 'healthy_theme.dart';

/// Entrada breve sin animación infinita ni cambios de tamaño de layout.
class HealthyMotionCard extends StatefulWidget {
  const HealthyMotionCard({
    super.key,
    required this.child,
    this.enableEntrance = true,
    this.enablePress = true,
    this.duration = const Duration(milliseconds: 300),
  });

  final Widget child;
  final bool enableEntrance;
  final bool enablePress;
  final Duration duration;

  @override
  State<HealthyMotionCard> createState() => _HealthyMotionCardState();
}

class _HealthyMotionCardState extends State<HealthyMotionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = HealthyVisualEffects.enabled(context);
    final entrance = enabled && widget.enableEntrance;
    final press = enabled && widget.enablePress;

    final card = Listener(
      onPointerDown: press ? (_) => setState(() => _pressed = true) : null,
      onPointerUp: press ? (_) => setState(() => _pressed = false) : null,
      onPointerCancel: press ? (_) => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        scale: press && _pressed ? 0.985 : 1,
        duration: enabled ? const Duration(milliseconds: 110) : Duration.zero,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );

    if (!entrance) return CosmosCardShell(child: card);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: widget.duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 12),
          child: child,
        ),
      ),
      child: CosmosCardShell(child: card),
    );
  }
}

/// Pequeño énfasis cuando cambia el número de días; estático en Lite.
class HealthyStreakNumber extends StatelessWidget {
  const HealthyStreakNumber({
    super.key,
    required this.days,
    required this.style,
    this.suffix = ' días',
    this.maxLines,
  });

  final int days;
  final TextStyle style;
  final String suffix;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      '$days$suffix',
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: style,
    );
    if (!HealthyVisualEffects.enabled(context)) return text;
    return TweenAnimationBuilder<double>(
      key: ValueKey('streak-number-$days'),
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutBack,
      builder: (context, progress, child) => Transform.scale(
        alignment: Alignment.centerLeft,
        scale: 0.93 + 0.07 * progress,
        child: child,
      ),
      child: text,
    );
  }
}

/// Cuenta visualmente hacia un valor ya confirmado. No modifica la cifra real.
class HealthyCountUp extends StatelessWidget {
  const HealthyCountUp({
    super.key,
    required this.value,
    required this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration = const Duration(milliseconds: 750),
  });

  final int value;
  final String prefix;
  final String suffix;
  final TextStyle style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    Text text(int number) => Text(
      '$prefix$number$suffix',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    if (!HealthyVisualEffects.enabled(context)) return text(value);
    final initial = value - (value > 200 ? 200 : value);
    return TweenAnimationBuilder<double>(
      key: ValueKey('count-up-$prefix-$value-$suffix'),
      tween: Tween<double>(begin: initial.toDouble(), end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, progress, _) => text(progress.round()),
    );
  }
}


/// Consistent lightweight transitions between major tabs.
class HealthyPageSwitch extends StatelessWidget {
  const HealthyPageSwitch({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!HealthyVisualEffects.enabled(context)) return child;
    final cosmos = HealthyAdaptive.isCosmos;
    return AnimatedSwitcher(
      duration: Duration(milliseconds: cosmos ? 360 : 240),
      reverseDuration: Duration(milliseconds: cosmos ? 210 : 130),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (page, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: cosmos ? const Offset(0.055, -0.014)
                : const Offset(0.025, 0.015),
            end: Offset.zero,
          ).animate(animation),
          child: cosmos
              ? ScaleTransition(
                  scale: Tween<double>(begin: .975, end: 1)
                      .animate(CurvedAnimation(
                        parent: animation, curve: Curves.easeOutCubic)),
                  child: page)
              : page,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey<int>(index),
        child: child,
      ),
    );
  }
}

/// Fade and slide for ordinary push routes, respecting reduced motion.
class HealthyRouteTransitions extends PageTransitionsBuilder {
  const HealthyRouteTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!HealthyVisualEffects.enabled(context)) return child;
    final cosmos = HealthyAdaptive.isCosmos;
    final reveal = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: cosmos ? const Offset(.07, -.025)
              : const Offset(0.035, 0.015),
          end: Offset.zero,
        ).animate(reveal),
        child: cosmos
            ? ScaleTransition(
                scale: Tween<double>(begin: .96, end: 1).animate(reveal),
                child: child)
            : child,
      ),
    );
  }
}


/// Fondo ambiental de coste fijo: ocho partículas dibujadas con Canvas,
/// sin shaders dinámicos, imágenes, blur ni operaciones de red. Nunca
/// captura gestos. La animación concluye suavemente (no es un bucle
/// permanente), permite que los tests hagan pumpAndSettle y ahorra batería.
/// Lite y la preferencia de reducir movimiento lo desactivan.
class HealthyAmbientBackdrop extends StatefulWidget {
  const HealthyAmbientBackdrop({super.key, this.density = 1.0});
  final double density;

  @override
  State<HealthyAmbientBackdrop> createState() => _HealthyAmbientBackdropState();
}

class _HealthyAmbientBackdropState extends State<HealthyAmbientBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase;

  @override
  void initState() {
    super.initState();
    _phase = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 4800));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.of(context) &&
        HealthyVisualEffects.enabled(context);
    if (enabled) {
      if (!_phase.isAnimating && !_phase.isCompleted) _phase.forward();
    } else {
      _phase.stop();
      _phase.value = 0;
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tone = HealthyAdaptive.accent;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _phase,
            builder: (context, _) => CustomPaint(
              painter: _AmbientPainter(
                phase: HealthyVisualEffects.enabled(context)
                    ? _phase.value : 0,
                tone: tone,
                density: widget.density.clamp(0.0, 1.0),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

class _AmbientPainter extends CustomPainter {
  const _AmbientPainter({required this.phase, required this.tone,
    required this.density});
  final double phase;
  final Color tone;
  final double density;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || density <= 0) return;
    final p = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 8; i++) {
      final x = ((i * 0.173 + .06) % 0.94) * size.width;
      final baseY = ((i * 0.239 + .08) % .95) * size.height;
      final offsetY = math.sin(phase * 2 * math.pi + i * 1.7) * 10;
      final radius = 2.2 + (i % 3) * 1.7;
      p.color = tone.withValues(alpha: (0.025 + (i % 3) * .012) * density);
      canvas.drawCircle(Offset(x, baseY + offsetY), radius, p);
    }
    // Tres hojitas pequeñas, discretas y alejadas del centro.
    for (var i = 0; i < 3; i++) {
      final x = (i.isEven ? .08 : .9) * size.width;
      final y = (.16 + i * .28) * size.height +
          math.sin(phase * 2 * math.pi + i) * 7;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(phase * .2 + i * .6);
      p.color = tone.withValues(alpha: .055 * density);
      canvas.drawOval(const Rect.fromLTWH(-3, -10, 6, 20), p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter old) =>
      phase != old.phase || tone != old.tone || density != old.density;
}


/// Indica cuándo una pantalla utiliza datos persistidos en Firestore.
/// No afirma que XP, monedas o registros nuevos ya hayan sido confirmados.
class HealthyCachedDataNotice extends StatelessWidget {
  const HealthyCachedDataNotice({super.key, required this.fromCache});
  final bool fromCache;

  @override
  Widget build(BuildContext context) {
    if (!fromCache) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      label: 'Información sin sincronizar. Algunas acciones requieren internet.',
      child: Container(
        key: const ValueKey('healthy-cached-data'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Row(children: [
          Icon(Icons.cloud_off_rounded,
            color: colors.onSecondaryContainer, size: 20),
          const SizedBox(width: 9),
          Expanded(child: Text(
            'Datos guardados en este dispositivo. Los nuevos registros, '
            'XP y premios necesitan confirmación del servidor.',
            style: TextStyle(color: colors.onSecondaryContainer,
              fontWeight: FontWeight.w700, fontSize: 12),
          )),
        ]),
      ),
    );
  }
}
