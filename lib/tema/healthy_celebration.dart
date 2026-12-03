import 'package:flutter/material.dart';
import 'healthy_visual_mode.dart';
import 'healthy_theme.dart';
import 'cosmos_theme.dart';
import 'cosmos_interaction_fx.dart';

/// Aviso compacto y consistente para operaciones ordinarias.
/// Avisos fijos: Scaffold reserva espacio sin tapar tarjetas o navegación.
class HealthyNotice {
  const HealthyNotice._();

  /// Aviso de función no implementada o retenida para una fase posterior.
  /// Solo informa: no escribe datos, no concede recompensas y no navega.
  /// Sigue el modo de movimiento reducido del dispositivo.
  static void beta(
    BuildContext context, {
    required String feature,
    String? detail,
  }) {
    if (!context.mounted) return;
    final theme = Theme.of(context).colorScheme;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      key: const ValueKey('healthy-beta-unavailable-notice'),
      behavior: SnackBarBehavior.fixed,
      duration: const Duration(milliseconds: 3600),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      backgroundColor: theme.surface,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.tertiary.withValues(alpha: .7)),
      ),
      content: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: HealthyVisualEffects.duration(
          context, const Duration(milliseconds: 340)),
        curve: Curves.easeOutBack,
        builder: (context, progress, child) => Transform.translate(
          offset: Offset(0, 12 * (1 - progress)),
          child: Opacity(opacity: progress.clamp(0.0, 1.0), child: child),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: theme.tertiaryContainer,
              borderRadius: BorderRadius.circular(13)),
            child: Icon(Icons.construction_rounded,
              color: theme.onTertiaryContainer, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('No disponible en la fase Beta',
                style: TextStyle(
                  color: theme.onSurface, fontWeight: FontWeight.w900,
                  fontSize: 13)),
              const SizedBox(height: 3),
              Text(detail == null ? feature : '$feature · $detail',
                maxLines: 3, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: theme.onSurfaceVariant,
                  fontSize: 12)),
            ],
          )),
        ]),
      ),
    ));
  }

  static void show(BuildContext context, String text, {
    bool error = false,
  }) {
    if (!context.mounted) return;
    final scheme = Theme.of(context).colorScheme;
    final accent = error ? scheme.error : HealthyAdaptive.accent;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.fixed,
      duration: const Duration(milliseconds: 2800),
      backgroundColor: scheme.surface,
      elevation: 3,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: .65)),
      ),
      content: TweenAnimationBuilder<double>(
        key: ValueKey('healthy-notice-$text'),
        tween: Tween(begin: 0.0, end: 1.0),
        duration: HealthyVisualEffects.duration(
          context, const Duration(milliseconds: 280)),
        curve: Curves.easeOutCubic,
        builder: (context, amount, child) => Opacity(
          opacity: amount.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - amount)), child: child),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(error ? Icons.error_outline_rounded
              : Icons.check_circle_outline_rounded,
            color: accent, size: 23),
          const SizedBox(width: 10),
          Expanded(child: Text(text,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: scheme.onSurface,
              fontWeight: FontWeight.w700, fontSize: 13))),
        ]),
      ),
    ));
  }
}

/// Feedback exclusivamente visual: jamás concede XP, monedas ni desbloqueos.
class HealthyCelebration {
  HealthyCelebration._();

  static void show(
    BuildContext context, {
    required String title,
    required String subtitle,
    IconData icon = Icons.auto_awesome_rounded,
    Color? color,
    CosmosEffect effect = CosmosEffect.reward,
  }) {
    if (effect == CosmosEffect.level) CosmosLevelOverlay.show(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.fixed,
      duration: const Duration(milliseconds: 2400),
      backgroundColor: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: color ?? Theme.of(context).colorScheme.primary),
      ),
      content: HealthyCelebrationBanner(
        effect: effect,
        title: title,
        subtitle: subtitle,
        icon: icon,
        color: color,
      ),
    ));
  }
}

class HealthyCelebrationBanner extends StatelessWidget {
  const HealthyCelebrationBanner({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.color,
    this.effect = CosmosEffect.reward,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color? color;
  final CosmosEffect effect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = color ?? scheme.primary;
    final body = Row(
      children: [
        HealthyAdaptive.isCosmos
            ? CosmosOrbitingIcon(icon: icon, size: 27)
            : Icon(icon, color: accent, size: 27),
        const SizedBox(width: 12),
        Expanded(child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurface,
              fontWeight: FontWeight.w800, fontSize: 15)),
            Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurfaceVariant,
              fontSize: 12)),
          ],
        )),
      ],
    );

    final decorated = HealthyAdaptive.isCosmos
        ? SizedBox(
            height: 58,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CosmosParticleBurst(effect: effect),
                Align(alignment: Alignment.centerLeft, child: body),
              ],
            ),
          )
        : body;
    if (!HealthyVisualEffects.enabled(context)) return decorated;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.scale(
          alignment: Alignment.centerLeft,
          scale: 0.88 + 0.12 * value,
          child: child,
        ),
      ),
      child: decorated,
    );
  }
}
