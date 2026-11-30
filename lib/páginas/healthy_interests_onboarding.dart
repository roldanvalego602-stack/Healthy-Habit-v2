import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../servicios/healthy_personalization.dart';

/// Entrevista breve de Mr. Healthy. Persistencia por cuenta, no por instalación.
class HealthyInterestsOnboarding {
  const HealthyInterestsOnboarding._();

  static Future<void> showIfNeeded(BuildContext context) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final db = FirebaseFirestore.instanceFor(
      app: Firebase.app(), databaseId: 'default',
    );
    final ref = db.collection('users').doc(uid);
    try {
      final doc = await ref.get(const GetOptions(source: Source.server));
      if (!context.mounted || FirebaseAuth.instance.currentUser?.uid != uid ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      final raw = doc.data()?['settings'];
      final settings = raw is Map
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{};
      if (settings['interesesConfigurados'] == true) return;
      final selected = HealthyPersonalization.interests(settings).isEmpty
          ? <String>{}
          : HealthyPersonalization.interests(settings);
      var difficulty = (settings['dificultad'] ?? 'Moderado').toString();
      if (!HealthyPersonalization.difficulties.contains(difficulty)) {
        difficulty = 'Moderado';
      }
      final result = await showDialog<({List<String> categories, String difficulty})>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, update) => AlertDialog(
            title: const Text('¡Hola! Soy Mr. Healthy'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Image.asset('assets/logo/MrHealty.png',
                    height: 88, errorBuilder: (_, _, _) =>
                        const Icon(Icons.spa_rounded, size: 64)),
                const SizedBox(height: 10),
                const Text('¿Qué te gustaría mejorar? Selecciona tus intereses '
                    'para recomendarte hábitos que se adapten a ti. '
                    'Podrás modificarlos en Configuración.'),
                const SizedBox(height: 12),
                for (final category in HealthyPersonalization.categories)
                  CheckboxListTile(
                    title: Text(category),
                    value: selected.contains(category),
                    dense: true,
                    onChanged: (checked) => update(() {
                      if (checked == true) {
                        selected.add(category);
                      } else {
                        selected.remove(category);
                      }
                    }),
                  ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: difficulty,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Dificultad que prefieres',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final d in HealthyPersonalization.difficulties)
                      DropdownMenuItem(value: d, child: Text(d)),
                  ],
                  onChanged: (v) {
                    if (v != null) update(() => difficulty = v);
                  },
                ),
              ]),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Ahora no'),
              ),
              FilledButton(
                onPressed: selected.isEmpty ? null : () =>
                    Navigator.pop(dialogContext, (
                      categories: selected.toList(), difficulty: difficulty,
                    )),
                child: const Text('Personalizar'),
              ),
            ],
          ),
        ),
      );
      if (result == null || !context.mounted ||
          FirebaseAuth.instance.currentUser?.uid != uid) {
        return;
      }
      await ref.update({
        'settings.categoriasInteres': result.categories,
        'settings.dificultad': result.difficulty,
        'settings.interesesConfigurados': true,
      });
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Mr. Healthy adaptará las recomendaciones a tus intereses.'),
      ));
    } catch (error) {
      debugPrint('No se pudo iniciar la personalización: $error');
    }
  }
}
