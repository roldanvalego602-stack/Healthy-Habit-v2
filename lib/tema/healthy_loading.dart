import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'healthy_theme.dart';

/// Estado de espera con identidad visual. No concede recompensas ni
/// oculta errores de conectividad; la pantalla anfitriona administra el error.
class HealthyLoadingView extends StatefulWidget {
  const HealthyLoadingView({
    super.key,
    this.message = 'Preparando Healthy Habit...',
    this.compact = false,
  });

  final String message;
  final bool compact;

  @override
  State<HealthyLoadingView> createState() => _HealthyLoadingViewState();
}

class _HealthyLoadingViewState extends State<HealthyLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final size = widget.compact ? 48.0 : 90.0;
    return Center(
      child: Semantics(
        liveRegion: true,
        label: widget.message,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: AnimatedBuilder(
            animation: _motion,
            builder: (context, _) {
              final progress = still ? 0.5 : _motion.value;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.translate(
                    offset: Offset(0, -5 * math.sin(progress * math.pi)),
                    child: Transform.scale(
                      scale: 0.96 + 0.06 * progress,
                      child: Image.asset(
                        'assets/logo/logo.png',
                        width: size,
                        height: size,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                          Icon(Icons.spa_rounded,
                            size: size, color: HealthyAdaptive.accent),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: widget.compact ? 78 : 125,
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(9),
                      backgroundColor: HealthyAdaptive.border,
                      color: HealthyAdaptive.accent,
                    ),
                  ),
                  if (!widget.compact) ...[
                    const SizedBox(height: 11),
                    Text(widget.message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: HealthyAdaptive.muted,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
