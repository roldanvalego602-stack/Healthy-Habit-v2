import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthy_habit/páginas/mente/mental_puzzles.dart';
import 'package:healthy_habit/páginas/mente/mental_daily_reward_service.dart';
import 'package:healthy_habit/páginas/mente/mental_training_screen.dart';
import 'package:healthy_habit/páginas/mente/mental_sudoku_screen.dart';
import 'package:healthy_habit/páginas/mente/mental_word_search_screen.dart';
import 'package:healthy_habit/páginas/mente/mental_progress_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('el centro mental muestra Sudoku y sopa sin exigir sesión',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MentalTrainingScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Entrena tu mente'), findsOneWidget);
    expect(find.text('Sudoku'), findsOneWidget);
    expect(find.text('Sopa de letras'), findsOneWidget);
    expect(find.textContaining('0/2'), findsOneWidget);
    expect(find.byKey(const ValueKey('mental-open-sudoku')),
        findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('mental-open-sudoku')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('mental-sudoku-grid')),
        findsOneWidget);
  });

  testWidgets('Sudoku permite introducir una solución correcta',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1120));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: MentalSudokuScreen()));
    await tester.pumpAndSettle();
    final puzzle = SudokuPuzzle.forDate(MentalDailyRewardService.betaDay());
    final blankIndex = puzzle.givens.indexOf(0);
    expect(blankIndex, isNonNegative);
    final cell = find.byKey(ValueKey('mental-sudoku-cell-$blankIndex'));
    await tester.ensureVisible(cell);
    await tester.tap(cell);
    await tester.pump();
    final digit = find.byKey(ValueKey(
        'mental-sudoku-digit-${puzzle.solution[blankIndex]}'));
    await tester.ensureVisible(digit);
    await tester.pumpAndSettle();
    await tester.tap(digit);
    await tester.pumpAndSettle();
    final saved = await const MentalProgressService()
        .sudokuCells(MentalDailyRewardService.betaDay());
    expect(saved![blankIndex], puzzle.solution[blankIndex]);
  });

  testWidgets('Sudoku señala el error sin guardar números incorrectos',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1120));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: MentalSudokuScreen()));
    await tester.pumpAndSettle();
    final puzzle = SudokuPuzzle.forDate(MentalDailyRewardService.betaDay());
    final index = puzzle.givens.indexOf(0);
    final incorrect = puzzle.solution[index] == 9
        ? 1 : puzzle.solution[index] + 1;
    final cell = find.byKey(ValueKey('mental-sudoku-cell-$index'));
    await tester.ensureVisible(cell);
    await tester.tap(cell);
    await tester.pump();
    final digit = find.byKey(ValueKey('mental-sudoku-digit-$incorrect'));
    await tester.ensureVisible(digit);
    await tester.pumpAndSettle();
    await tester.tap(digit);
    await tester.pumpAndSettle();
    expect(find.textContaining('Esa cifra todavía no encaja'), findsOneWidget);
    final cells = await const MentalProgressService()
        .sudokuCells(MentalDailyRewardService.betaDay());
    expect(cells == null || cells[index] == 0, isTrue);
  });

  testWidgets('sopa de letras marca una palabra con inicio y fin',
      (tester) async {
    // La cuadrícula ocupa 470 px más cabecera y teclado; el viewport
    // predeterminado de pruebas (800×600) recorta celdas seleccionables.
    tester.view.physicalSize = const Size(1100, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: MentalWordSearchScreen()));
    await tester.pumpAndSettle();
    final puzzle = MentalWordSearchPuzzle.forDate(MentalDailyRewardService.betaDay());
    final word = puzzle.words.first;
    final path = puzzle.wordPaths[word]!;
    final start = find.byKey(
        ValueKey('mental-wordsearch-cell-${path.first}'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();
    final end = find.byKey(
        ValueKey('mental-wordsearch-cell-${path.last}'));
    await tester.ensureVisible(end);
    await tester.tap(end);
    await tester.pumpAndSettle();
    expect(find.textContaining('1/7'), findsWidgets);
    final found = await const MentalProgressService()
        .foundWords(MentalDailyRewardService.betaDay());
    expect(found, contains(word));
  });
}
