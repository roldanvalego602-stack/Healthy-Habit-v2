import 'package:flutter/material.dart';
import '../páginas/tienda/healthy_mascot_live.dart';

/// Acceso contextual al asistente: no se superpone a otros controles.
/// No envía información de la pantalla al chatbot automáticamente.
class HealthyContextHelpCard extends StatelessWidget {
  const HealthyContextHelpCard({
    super.key,
    required this.title,
    required this.message,
    required this.onOpen,
    this.actionLabel = 'Preguntar a Mr. Healthy',
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      child: Material(
        color: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('mr-healthy-context-card'),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Semantics(
                  image: true,
                  label: 'Mr. Healthy, mascota de Healthy Habit',
                  child: Container(
                    width: 64,
                    height: 68,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const RepaintBoundary(
                      child: HealthyMascotLive(size: 58),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 2,
                        style: TextStyle(
                          color: colors.onSurface,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        )),
                      const SizedBox(height: 3),
                      Text(message,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurfaceVariant,
                        )),
                      const SizedBox(height: 6),
                      Text(actionLabel,
                        style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        )),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded,
                  size: 16, color: colors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
