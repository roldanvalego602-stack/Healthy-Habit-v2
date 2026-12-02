import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../servicios/beta_habit_gateway.dart';
import 'mental_puzzles.dart';

/// Solo el servidor concede las 100 monedas. La partida local no modifica XP,
/// saldo, estadísticas ni datos de economía.
class MentalDailyRewardService {
  const MentalDailyRewardService();

  static bool get enabled => BetaHabitGateway.enabled;

  /// Día comercial compartido por la beta (UTC-06:00), no reloj local mutable.
  static DateTime betaDay() =>
      DateTime.now().toUtc().subtract(const Duration(hours: 6));

  Future<Map<String, dynamic>> claim({
    required String game,
    required DateTime day,
    required Object proof,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (!enabled || user == null ||
        Firebase.app().options.projectId != BetaHabitGateway.projectId) {
      throw StateError('La recompensa requiere iniciar sesión en la beta.');
    }
    final callable = FirebaseFunctions.instanceFor(
      app: Firebase.app(), region: 'us-central1',
    ).httpsCallable('claimMentalDailyRewardBeta');
    final response = await callable.call<Map<String, dynamic>>({
      'game': game,
      'dayKey': MentalDailyKey.forDate(day),
      'proof': proof,
    });
    if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('La sesión cambió durante la recompensa.');
    }
    return Map<String, dynamic>.from(response.data);
  }
}
