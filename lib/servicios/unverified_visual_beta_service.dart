import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'beta_habit_gateway.dart';

/// Guarda una observación local como declaración de beta NO verificada.
/// Jamás sube una foto ni acredita XP, monedas, rachas o progreso oficial.
class UnverifiedVisualBetaService {
  const UnverifiedVisualBetaService();

  Future<Map<String, dynamic>> register({
    required String habitId,
    required String attemptId,
  }) async {
    if (!BetaHabitGateway.enabled ||
        Firebase.app().options.projectId != BetaHabitGateway.projectId) {
      throw StateError('El registro provisional requiere la beta autorizada.');
    }
    final originalUser = FirebaseAuth.instance.currentUser?.uid;
    if (originalUser == null) {
      throw StateError('Debes iniciar sesión para guardar la declaración.');
    }
    final result = await FirebaseFunctions.instanceFor(
      app: Firebase.app(), region: 'us-central1',
    ).httpsCallable('registerUnverifiedVisualHabitBeta')
        .call<Map<String, dynamic>>({
          'habitId': habitId,
          'attemptId': attemptId,
        });
    if (FirebaseAuth.instance.currentUser?.uid != originalUser) {
      throw StateError('La sesión cambió durante el registro provisional.');
    }
    final data = Map<String, dynamic>.from(result.data);
    if (data['provisional'] != true ||
        data['xpAwarded'] != 0 ||
        data['coinsAwarded'] != 0 ||
        data['progressAwarded'] != 0) {
      throw const FormatException('Respuesta de registro provisional inválida.');
    }
    return data;
  }
}
