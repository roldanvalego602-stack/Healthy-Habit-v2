import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../tema/healthy_theme.dart';
import '../../tema/healthy_motion.dart';
import '../../tema/healthy_visual_mode.dart';
import 'mental_progress_service.dart';
import 'mental_daily_reward_service.dart';
import 'mental_puzzles.dart';

/// Sopa de letras diaria con premio autorizado exclusivamente por Functions.
/// Tocar el inicio y el final de una palabra la selecciona.
class MentalWordSearchScreen extends StatefulWidget {
  const MentalWordSearchScreen({super.key});

  @override
  State<MentalWordSearchScreen> createState() => _MentalWordSearchScreenState();
}

class _MentalWordSearchScreenState extends State<MentalWordSearchScreen> {
  final _progress = const MentalProgressService();
  late final DateTime _day;
  late final MentalWordSearchPuzzle _puzzle;
  Set<String> _found = {};
  int? _start;
  int? _hintCell;
  int? _dragEnd;
  int? _invalidCell;
  bool _lastAttemptFailed = false;
  int _hints = 0;
  bool _completed = false;
  bool _claimingReward = false;
  bool _rewardConfirmed = false;
  bool _loading = true;
  String? _loadFailure;
  String _feedback = 'Toca la primera y la última letra '
      'de una palabra, en línea recta. Puedes seleccionar al revés.';

  @override
  void initState() {
    super.initState();
    _day = MentalDailyRewardService.betaDay();
    _puzzle = MentalWordSearchPuzzle.forDate(_day);
    _load();
  }

  Future<void> _load() async {
    try {
      final saved = await _progress.foundWords(_day);
      final today = await _progress.progress(_day);
      if (!mounted) return;
      setState(() {
        _found = saved.intersection(_puzzle.words.toSet());
        if (today.wordSearch) {
          _found = _puzzle.words.toSet();
        }
        _completed = today.wordSearch ||
            _found.length == _puzzle.words.length;
        _loading = false;
        _loadFailure = null;
      });
      if (_completed && MentalDailyRewardService.enabled) {
        await _claimReward();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailure = 'No se pudieron leer las palabras guardadas.';
      });
    }
  }

  Future<void> _select(int index) async {
    if (_loading || _completed) return;
    if (_start == null) {
      HapticFeedback.selectionClick();
      setState(() {
        _start = index;
        _invalidCell = null;
        _lastAttemptFailed = false;
        _hintCell = null;
        _feedback = 'Ahora selecciona la última letra '
            'de la palabra en cualquier dirección.';
      });
      return;
    }
    final first = _start!;
    if (first == index) {
      setState(() {
        _start = null;
        _invalidCell = null;
        _lastAttemptFailed = false;
        _feedback = 'Selección cancelada. Elige una nueva letra.';
      });
      return;
    }
    final word = _puzzle.wordBetween(first, index);
    if (word == null || _found.contains(word)) {
      HapticFeedback.mediumImpact();
      setState(() {
        _start = index;
        _invalidCell = index;
        _lastAttemptFailed = true;
        _feedback = 'No coincide con las palabras restantes. '
            'Esta letra será el nuevo punto de partida.';
      });
      return;
    }
    HapticFeedback.lightImpact();
    final found = {..._found, word};
    setState(() {
      _found = found;
      _start = null;
      _hintCell = null;
      _invalidCell = null;
      _lastAttemptFailed = false;
      _feedback = 'Encontraste ${word.toLowerCase()} · '
          '${found.length}/${_puzzle.words.length} palabras.';
    });
    await _progress.saveFoundWords(_day, found);
    if (found.length == _puzzle.words.length) {
      await _progress.complete(_day, 'sopa');
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _completed = true;
        _feedback = _hints == 0
            ? '✦ Siete estrellas: encontraste todas las palabras '
                'sin pistas. ¡Easter egg descubierto!'
            : '¡Todas las palabras encontradas! '
                'Completaste la sopa de letras de hoy.';
      });
      if (MentalDailyRewardService.enabled) await _claimReward();
    }
  }

  Future<void> _claimReward() async {
    if (_claimingReward || _rewardConfirmed ||
        !MentalDailyRewardService.enabled) {
      return;
    }
    setState(() => _claimingReward = true);
    try {
      final outcome = await const MentalDailyRewardService().claim(
        game: 'sopa',
        day: _day,
        proof: <String, List<int>>{
          for (final entry in _puzzle.wordPaths.entries)
            entry.key: List<int>.from(entry.value),
        },
      );
      if (!mounted) return;
      setState(() {
        _rewardConfirmed = true;
        _feedback = outcome['coinsAwarded'] == 100
            ? 'Sopa de letras confirmada: +100 Habit Coins.'
            : 'La recompensa de la sopa de letras ya fue cobrada hoy.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feedback = 'Sopa de letras completada. El premio no pudo '
            'confirmarse con el servidor. Puedes reintentar.';
      });
    } finally {
      if (mounted) setState(() => _claimingReward = false);
    }
  }

  void _hint() {
    if (_loading || _completed || _hints >= 3) return;
    final word = _puzzle.words.firstWhere(
      (word) => !_found.contains(word),
    );
    final start = _puzzle.wordPaths[word]!.first;
    setState(() {
      _hintCell = start;
      _start = null;
      _invalidCell = null;
      _lastAttemptFailed = false;
      _hints++;
      _feedback = 'Pista $_hints/3: la primera letra '
          'de «${word.toLowerCase()}» está resaltada. '
          'Busca su última letra.';
    });
  }

  Set<int> _dragPreviewCells() {
    final start = _start;
    final end = _dragEnd;
    if (start == null || end == null) return const <int>{};
    final row0 = start ~/ _puzzle.size;
    final col0 = start % _puzzle.size;
    final row1 = end ~/ _puzzle.size;
    final col1 = end % _puzzle.size;
    final dr = row1 - row0;
    final dc = col1 - col0;
    if (dr != 0 && dc != 0 && dr.abs() != dc.abs()) {
      return {start, end};
    }
    final steps = dr.abs() > dc.abs() ? dr.abs() : dc.abs();
    return {
      for (var i = 0; i <= steps; i++)
        (row0 + dr.sign * i) * _puzzle.size + col0 + dc.sign * i,
    };
  }

  // Convierte el gesto horizontal/vertical/diagonal en una casilla del tablero.
  // Las letras pueden seguir seleccionándose con dos toques accesibles.
  int? _cellAt(Offset point, double extent) {
    if (extent <= 0 || point.dx < 0 || point.dy < 0 ||
        point.dx >= extent || point.dy >= extent) {
      return null;
    }
    final col = (point.dx / extent * _puzzle.size).floor();
    final row = (point.dy / extent * _puzzle.size).floor();
    return row * _puzzle.size + col;
  }

  @override
  Widget build(BuildContext context) {
    final text = HealthyAdaptive.text;
    final muted = HealthyAdaptive.muted;
    final accent = HealthyAdaptive.accent;
    final marked = <int>{
      for (final word in _found)
        ...?_puzzle.wordPaths[word],
    };
    final gesturePreview = _dragPreviewCells();
    return Scaffold(
      backgroundColor: HealthyAdaptive.background,
      appBar: AppBar(title: const Text('Sopa de letras diaria')),
      body: Stack(children: [
        const Positioned.fill(child: HealthyAmbientBackdrop(density: .65)),
        _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadFailure != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_rounded, size: 40),
                        const SizedBox(height: 12),
                        Text(_loadFailure!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const ValueKey('wordsearch-retry-local'),
                          onPressed: () {
                            setState(() {
                              _loading = true;
                              _loadFailure = null;
                            });
                            _load();
                          },
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                ))
              : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.menu_book_rounded, size: 27,
                              color: accent),
                          const SizedBox(width: 9),
                          Expanded(child: Text('Palabras para pensar',
                            style: TextStyle(color: text,
                                fontWeight: FontWeight.w800,
                                fontSize: 18))),
                          if (_completed)
                            Icon(Icons.check_circle_rounded, color: accent),
                        ]),
                        const SizedBox(height: 8),
                        const Text('Encuentra siete palabras relacionadas '
                            'con la atención, el aprendizaje y la calma. '
                            'Selecciona la primera letra y luego la última.'),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: _found.length / _puzzle.words.length,
                          minHeight: 7,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        const SizedBox(height: 7),
                        Text('${_found.length}/${_puzzle.words.length} '
                            'palabras · ${3 - _hints} pistas disponibles',
                          style: TextStyle(color: muted, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 470),
                    child: LayoutBuilder(
                      builder: (context, board) => AspectRatio(
                      aspectRatio: 1,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: _completed ? null : (details) {
                          final index = _cellAt(
                            details.localPosition, board.maxWidth);
                          if (index == null) return;
                          HapticFeedback.selectionClick();
                          setState(() {
                            _start = index;
                            _dragEnd = index;
                            _invalidCell = null;
                            _lastAttemptFailed = false;
                            _feedback = 'Desliza hasta la última letra '
                                'de la palabra.';
                          });
                        },
                        onPanUpdate: _completed ? null : (details) {
                          final index = _cellAt(
                            details.localPosition, board.maxWidth);
                          if (index != null && index != _dragEnd) {
                            setState(() => _dragEnd = index);
                          }
                        },
                        onPanEnd: _completed ? null : (_) {
                          final end = _dragEnd;
                          setState(() => _dragEnd = null);
                          if (end != null && end != _start) {
                            _select(end);
                          }
                        },
                      child: GridView.builder(
                        key: const ValueKey('mental-wordsearch-grid'),
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _puzzle.cells.length,
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: _puzzle.size,
                        ),
                        itemBuilder: (context, index) {
                          final selected = _start == index ||
                              _dragEnd == index;
                          final inPath = gesturePreview.contains(index);
                          final isFound = marked.contains(index);
                          final highlighted = _hintCell == index;
                          return Semantics(
                            button: true,
                            label: 'Fila ${index ~/ _puzzle.size + 1}, '
                                'columna ${index % _puzzle.size + 1}, '
                                'letra ${_puzzle.cells[index]}',
                            child: InkWell(
                              key: ValueKey('mental-wordsearch-cell-$index'),
                              onTap: () => _select(index),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 130),
                                margin: const EdgeInsets.all(.8),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  color: _invalidCell == index
                                      ? Theme.of(context).colorScheme.error
                                          .withValues(alpha: .21)
                                      : selected || highlighted
                                      ? accent.withValues(alpha: .4)
                                      : inPath
                                          ? accent.withValues(alpha: .17)
                                      : isFound
                                          ? accent.withValues(alpha: .24)
                                          : HealthyAdaptive.surface,
                                  border: Border.all(
                                    color: _invalidCell == index
                                        ? Theme.of(context).colorScheme.error
                                        : selected || highlighted || inPath
                                        ? accent : HealthyAdaptive.border,
                                    width: selected || highlighted ? 1.6 : .4,
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(_puzzle.cells[index],
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: isFound || selected
                                          ? FontWeight.w900
                                          : FontWeight.w600,
                                      color: isFound || selected || highlighted
                                          ? accent : text,
                                    )),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8, runSpacing: 8,
                  children: [
                    for (final word in _puzzle.words)
                      AnimatedContainer(
                        key: ValueKey('mental-wordsearch-word-$word'),
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: _found.contains(word)
                              ? accent.withValues(alpha: .2)
                              : HealthyAdaptive.surface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                              color: _found.contains(word)
                                  ? accent : HealthyAdaptive.border),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (_found.contains(word)) ...[
                            Icon(Icons.check_rounded, size: 15, color: accent),
                            const SizedBox(width: 4),
                          ],
                          Text(word,
                            style: TextStyle(
                              fontSize: 12,
                              color: _found.contains(word) ? accent : text,
                              fontWeight: FontWeight.w700,
                              decoration: _found.contains(word)
                                  ? TextDecoration.lineThrough : null,
                            )),
                        ]),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  key: const ValueKey('mental-wordsearch-hint'),
                  onPressed: _completed || _hints >= 3 ? null : _hint,
                  icon: const Icon(Icons.lightbulb_outline_rounded),
                  label: Text('Mostrar primera letra '
                      '(${3 - _hints} pistas)'),
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: HealthyVisualEffects.duration(context,
                      const Duration(milliseconds: 220)),
                  child: AnimatedContainer(
                    key: ValueKey('sopa-feedback-$_feedback'),
                    duration: HealthyVisualEffects.duration(context,
                      const Duration(milliseconds: 220)),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _lastAttemptFailed
                          ? Theme.of(context).colorScheme.errorContainer
                          : HealthyAdaptive.mint,
                      border: Border.all(color: _lastAttemptFailed
                          ? Theme.of(context).colorScheme.error
                          : accent.withValues(alpha: .4)),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(children: [
                      Icon(_lastAttemptFailed
                          ? Icons.info_outline_rounded
                          : Icons.auto_awesome_rounded,
                          color: _lastAttemptFailed
                              ? Theme.of(context).colorScheme.error
                              : accent),
                      const SizedBox(width: 9),
                      Expanded(child: Text(_feedback, style: TextStyle(
                        color: _lastAttemptFailed
                            ? Theme.of(context).colorScheme.onErrorContainer
                            : text,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ))),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                if (_completed && MentalDailyRewardService.enabled &&
                    !_rewardConfirmed) ...[
                  OutlinedButton.icon(
                    onPressed: _claimingReward ? null : _claimReward,
                    icon: const Icon(Icons.savings_outlined),
                    label: Text(_claimingReward
                        ? 'Confirmando premio…'
                        : 'Cobrar 100 Habit Coins'),
                  ),
                  const SizedBox(height: 10),
                ],
                Text(MentalDailyRewardService.enabled
                    ? '100 Habit Coins por sopa de letras, una vez al día. '
                      'Solo se acreditan tras validación del servidor; '
                      'el juego no modifica XP.'
                    : 'Progreso local por cuenta y día. '
                      'Sin premios económicos fuera de la beta.',
                  style: TextStyle(color: muted, fontSize: 11)),
              ],
            ),
      ]),
    );
  }
}
