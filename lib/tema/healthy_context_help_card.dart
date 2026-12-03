import 'package:flutter/material.dart';

/// Acceso contextual al asistente: no se superpone a otros controles.
/// No envía información de la pantalla al chatbot automáticamente.
class HealthyContextHelpCard extends StatelessWidget {
  const HealthyContextHelpCard({
    super.key,
    required this.title,
    required this.message,
    required this.onOpen,
    this.actionLabel = 'Preguntar a Mr. Healthy',
    this.icon = Icons.smart_toy_outlined,
  });

  final String title;
  final String message;
  final String actionLabel;
  final IconData icon;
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
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(icon, size: 25, color: colors.onPrimaryContainer),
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
