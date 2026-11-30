import 'package:flutter/material.dart';
import '../../tema/healthy_theme.dart';
import '../../tema/healthy_coin.dart';
import '../../tema/healthy_visual_mode.dart';
import '../../tema/healthy_motion.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'levels_system.dart';
import 'xp_journey_path.dart';
import 'healthy_level_reward_line.dart';

class CaminoNivelesScreen extends StatefulWidget {
  final int xp;
  const CaminoNivelesScreen({super.key, required this.xp});

  @override
  State<CaminoNivelesScreen> createState() =>
      _CaminoNivelesScreenState();
}

class _CaminoNivelesScreenState extends State<CaminoNivelesScreen> {
  bool _showAllLevels = false;

  @override
  Widget build(BuildContext context) {
    // RECOMPENSAS_NIVELES_V2
    final usuario = FirebaseAuth.instance.currentUser;
    final db = FirebaseFirestore.instanceFor(
      app: Firebase.app(),
      databaseId: 'default',
    );

    return Scaffold(
      backgroundColor: HealthyAdaptive.background,
      appBar: AppBar(
        title: const Text(
          'Mi camino',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: HealthyAdaptive.background,
        actions: [
          IconButton(
            key: const ValueKey('level-help'),
            tooltip: 'Cómo funcionan los niveles',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (sheetContext) => SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 25),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tu camino de niveles',
                        style: TextStyle(fontWeight: FontWeight.w900,
                          color: HealthyAdaptive.text, fontSize: 20)),
                      const SizedBox(height: 13),
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.bolt_rounded),
                        title: Text('La experiencia te hace avanzar'),
                        subtitle: Text('El nivel se determina por los XP '
                          'acumulados en tus hábitos oficiales.'),
                      ),
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.workspace_premium_rounded),
                        title: Text('Cada etapa tiene su insignia'),
                        subtitle: Text('Puedes explorar los veinte '
                          'niveles y descubrir sus recompensas previstas.'),
                      ),
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.verified_user_outlined),
                        title: Text('Recompensas protegidas'),
                        subtitle: Text('Las Habit Coins las calcula y '
                          'acredita el servidor. El camino solo las muestra.'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body:
          usuario == null
              ? const Center(child: Text('Inicia sesión para ver tus niveles.'))
              : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: db.collection('users').doc(usuario.uid)
                    .snapshots(includeMetadataChanges: true),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No se pudo sincronizar tu camino de niveles. '
                        'Revisa la conexión e inténtalo nuevamente.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: HealthyAdaptive.text),
                      ),
                    ));
                  }
                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator());
                  }
                  final datos = snapshot.data?.data() ?? <String, dynamic>{};

                  int leerNumero(dynamic valor, int defecto) {
                    if (valor is num) return valor.toInt();
                    return int.tryParse(valor?.toString() ?? '') ?? defecto;
                  }

                  final xpActual = leerNumero(
                    datos['xp'] ?? datos['currentXp'],
                    widget.xp,
                  );
                  final current = LevelSystem.fromXp(xpActual);
                  final next = LevelSystem.nextLevel(xpActual);
                  final monedas = leerNumero(datos['habitCoins'], 0);

                  final reclamados = <int>{
                    for (final valor
                        in (datos['claimedLevelRewards'] is List
                            ? datos['claimedLevelRewards'] as List
                            : <dynamic>[]))
                      if (leerNumero(valor, 0) >= 2) leerNumero(valor, 0),
                  };

                  return ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      HealthyCachedDataNotice(
                        fromCache: snapshot.data!.metadata.isFromCache),
                      if (snapshot.data!.metadata.isFromCache)
                        const SizedBox(height: 12),
                      _summary(context, current, next, xpActual),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: HealthyAdaptive.surface,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            const HealthyCoinIcon(size: 32),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Tu saldo de Habit Coins',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: HealthyAdaptive.muted,
                                    ),
                                  ),
                                  Text(
                                    '$monedas monedas',
                                    style: TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w900,
                                      color: HealthyAdaptive.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Tu camino de crecimiento',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: HealthyAdaptive.text,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Explora insignias, hitos y recompensas de cada etapa.',
                        style: TextStyle(color: HealthyAdaptive.muted),
                      ),
                      const SizedBox(height: 13),
                      Wrap(
                        key: const ValueKey('level-journey-filter'),
                        spacing: 9,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            key: const ValueKey('level-nearby'),
                            avatar: const Icon(Icons.my_location_rounded,
                                size: 17),
                            label: const Text('Cerca de mí'),
                            selected: !_showAllLevels,
                            onSelected: (_) {
                              setState(() => _showAllLevels = false);
                            },
                          ),
                          ChoiceChip(
                            key: const ValueKey('level-all'),
                            avatar: const Icon(Icons.route_rounded,
                                size: 17),
                            label: const Text('Ver 20 niveles'),
                            selected: _showAllLevels,
                            onSelected: (_) {
                              setState(() => _showAllLevels = true);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      XpJourneyPath(
                        currentLevel: current.number,
                        claimedRewards: reclamados,
                        nearbyOnly: !_showAllLevels,
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Las recompensas se entregan automáticamente al '
                        'subir de nivel mediante registros de hábitos. '
                        'Los niveles alcanzados anteriormente pueden '
                        'mostrar recompensas pendientes.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF71879A),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  );
                },
              ),
    );
  }

  Widget _summary(BuildContext context, HealthyLevel current, HealthyLevel? next, int xpActual) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF143834), Color(0xFF246451)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'TU NIVEL ACTUAL',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              HealthyLevelMedallion(
                key: const ValueKey('level-summary-emblem'),
                level: current,
                size: 76,
                current: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RANGO ${LevelSystem.prestigeName(current.number).toUpperCase()}',
                      style: const TextStyle(
                        color: Color(0xFFE5D49A),
                        fontSize: 10,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      current.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    HealthyCountUp(
                      value: xpActual,
                      suffix: ' XP acumulados',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: Text('PROGRESO DEL NIVEL',
                style: TextStyle(
                  color: Color(0xFFCDEBDD),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .8,
                ))),
              Text(
                next == null
                    ? 'COMPLETADO'
                    : '${LevelSystem.xpEarnedThisLevel(xpActual)}'
                      '/${LevelSystem.xpNeededThisLevel(xpActual)} XP',
                style: const TextStyle(
                  color: Color(0xFFF3F8F5),
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Semantics(
            label: next == null
                ? 'Último nivel alcanzado'
                : 'Progreso: ${(LevelSystem.progress(xpActual) * 100).round()} por ciento',
            child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: TweenAnimationBuilder<double>(
              key: ValueKey('xp-progress-$xpActual'),
              tween: Tween(begin: HealthyVisualEffects.enabled(context) ? 0.0
                  : LevelSystem.progress(xpActual),
                end: LevelSystem.progress(xpActual)),
              duration: HealthyVisualEffects.duration(
                context, const Duration(milliseconds: 850)),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 10,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(Color(0xFF08B889)),
              ),
            ),
          ),
          ),
          const SizedBox(height: 10),
          Text(
            next == null
                ? '¡Has alcanzado el último nivel disponible!'
                : 'Faltan ${LevelSystem.remainingXp(xpActual)} XP '
                    'para ${next.name}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (next != null) ...[
            const SizedBox(height: 8),
            HealthyLevelRewardLine(coins: next.rewardCoins),
          ],
        ],
      ),
    );
  }

}
