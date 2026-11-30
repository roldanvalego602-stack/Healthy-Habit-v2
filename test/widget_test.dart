import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/niveles/levels_system.dart';

void main() {
  group('Sistema de niveles de Healthy Habit', () {
    test('empieza en nivel 1 con cero XP', () {
      expect(LevelSystem.fromXp(0).number, 1);
      expect(LevelSystem.fromXp(-10).number, 1);
    });

    test('cambia de nivel al alcanzar el umbral', () {
      expect(LevelSystem.fromXp(99).number, 1);
      expect(LevelSystem.fromXp(100).number, 2);
      expect(LevelSystem.fromXp(249).number, 2);
      expect(LevelSystem.fromXp(250).number, 3);
    });

    test('calcula XP restantes al siguiente nivel', () {
      expect(LevelSystem.remainingXp(0), 100);
      expect(LevelSystem.remainingXp(99), 1);
      expect(LevelSystem.remainingXp(100), 150);
    });

    test('calcula progreso dentro del nivel', () {
      expect(LevelSystem.progress(0), 0.0);
      expect(LevelSystem.progress(50), 0.5);
      expect(LevelSystem.progress(100), 0.0);
      expect(LevelSystem.progress(175), 0.5);
    });

    test('los veinte niveles conservan sus umbrales y premios', () {
      expect(LevelSystem.levels.length, 20);
      expect(LevelSystem.levels.map((level) => level.number),
          orderedEquals(List.generate(20, (i) => i + 1)));
      expect(LevelSystem.levels.last.requiredXp, 10500);
      expect(LevelSystem.levels.last.rewardCoins, 300);
      expect(LevelSystem.xpEarnedThisLevel(175), 75);
      expect(LevelSystem.xpNeededThisLevel(175), 150);
      expect(LevelSystem.prestigeName(1), 'Semilla');
      expect(LevelSystem.prestigeName(7), 'Cultivo');
      expect(LevelSystem.prestigeName(13), 'Guardián');
      expect(LevelSystem.prestigeName(20), 'Leyenda');
      expect(LevelSystem.levels.map((x) => x.icon.codePoint).toSet().length,
          LevelSystem.levels.length);
    });

    testWidgets('insignia futura conserva su símbolo sin fingir desbloqueo',
        (tester) async {
      final future = LevelSystem.levels[3];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(
          child: HealthyLevelMedallion(
            level: future, unlocked: false, size: 72),
        )),
      ));
      expect(find.byKey(const ValueKey('level-medallion-4')),
          findsOneWidget);
      expect(find.byIcon(future.icon), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('ultimo nivel no tiene nivel siguiente', () {
      expect(LevelSystem.fromXp(10500).number, 20);
      expect(LevelSystem.nextLevel(10500), isNull);
      expect(LevelSystem.remainingXp(10500), 0);
      expect(LevelSystem.progress(10500), 1.0);
    });
  });
}
