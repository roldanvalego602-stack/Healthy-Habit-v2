import 'dart:async';
import 'package:flutter/material.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../tema/healthy_theme.dart';

/// Ayudas breves compartidas por las herramientas de hábitos.
class HabitToolGuide {
  static String titleFor(String type, String unit) {
    if (type == 'timer') return 'Temporizador';
    if (type == 'stopwatch') return 'Cronómetro';
    return unit.trim().toLowerCase() == 'ml'
        ? 'Contador de hidratación'
        : 'Contador de actividad';
  }

  static String instructionsFor(String type, String unit) {
    if (type == 'breathing') {
      return 'Pulsa Iniciar para seguir el ciclo de respiración guiada: '
          'inhala 4 segundos, mantén 2 y exhala 6. '
          'Puedes pausar y reanudar. La duración es autodeclarada.';
    }
    if (type == 'pomodoro') {
      return 'Pulsa Iniciar para comenzar un bloque de concentración. '
          'Puedes pausar y reanudar. Al terminar, registra la sesión '
          'y considera hacer una pausa de descanso.';
    }
    if (type == 'timer') {
      return 'Pulsa Iniciar para comenzar la cuenta regresiva. '
          'Puedes pausar y reanudar. Al llegar a cero, continúa con el siguiente paso.';
    }
    if (type == 'stopwatch') {
      return 'Pulsa Iniciar para medir el tiempo transcurrido. '
          'Pausa o reanuda hasta alcanzar la duración objetivo.';
    }
    if (unit.trim().toLowerCase() == 'ml') {
      return 'Registra cada cantidad de agua con +100, +250 o +500 ml. '
          'Usa Corregir −100 ml para ajustar el registro.';
    }
    return 'Pulsa Registrar cada vez que completes una unidad. '
        'Utiliza el botón menos si necesitas corregir el contador.';
  }
}

class HabitInteractionCard extends StatefulWidget {
  const HabitInteractionCard({super.key, required this.type, required this.target,
    required this.unit, required this.onChanged, this.enabled = true, this.initialValue = 0});
  final String type, unit;
  final int target;
  final bool enabled;
  final int initialValue;
  final void Function(bool completed, int value) onChanged;
  @override
  State<HabitInteractionCard> createState() => _HabitInteractionCardState();
}

class _HabitInteractionCardState extends State<HabitInteractionCard> {
  final Stopwatch _watch = Stopwatch();
  Timer? _ticker;
  StreamSubscription<StepCount>? _stepsSubscription;
  int _count = 0, _seconds = 0;
  int? _stepBaseline;
  int _stepsBeforeResume = 0;
  bool _stepsStarted = false;
  int _baseSeconds = 0;

  void _restoreInitialValue() {
    final value = widget.initialValue.clamp(0, widget.target.clamp(1, 86400));
    _count = value;
    _seconds = value;
    _baseSeconds = value;
  }

  @override
  void initState() {
    super.initState();
    _restoreInitialValue();
  }

  String? _sensorError;

  bool get _timed => ['timer', 'stopwatch', 'breathing', 'pomodoro'].contains(widget.type);
  int get _target => widget.target.clamp(1, 86400);
  int get _value => _timed ? _seconds : _count;
  bool get _done => _value >= _target;
  void _notify() => widget.onChanged(_done, _value);

  void _tick(Timer timer) {
    if (!mounted || !widget.enabled) return;
    final value = (_baseSeconds + _watch.elapsed.inSeconds).clamp(0, _target);
    if (value == _seconds) return;
    setState(() => _seconds = value);
    if (_done) {
      _watch.stop();
      _ticker?.cancel();
    }
    _notify();
  }

  void _toggle() {
    if (!widget.enabled || _done) return;
    if (_watch.isRunning) {
      _watch.stop();
      _ticker?.cancel();
    } else {
      _watch.start();
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(milliseconds: 200), _tick);
    }
    setState(() {});
  }

  void _add(int delta) {
    if (!widget.enabled) return;
    setState(() => _count = (_count + delta).clamp(0, _target));
    _notify();
  }

  Future<void> _startSteps() async {
    if (!widget.enabled || _stepsStarted || _done) return;
    setState(() => _sensorError = null);
    try {
      final permission = await Permission.activityRecognition.request();
      if (!mounted) return;
      if (!permission.isGranted) {
        setState(() => _sensorError = 'Permiso de actividad física denegado. Habilítalo en ajustes.');
        return;
      }
      _stepBaseline = null;
      _stepsBeforeResume = _count;
      await _stepsSubscription?.cancel();
      _stepsSubscription = Pedometer.stepCountStream.listen((event) {
        if (!mounted || !widget.enabled) return;
        _stepBaseline ??= event.steps;
        final steps = (_stepsBeforeResume + event.steps - _stepBaseline!).clamp(0, _target);
        if (steps != _count) {
          setState(() => _count = steps);
          _notify();
        }
        if (_done) {
          _stepsSubscription?.cancel();
          setState(() => _stepsStarted = false);
        }
      }, onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _stepsStarted = false;
          _sensorError = 'No se pudo leer el podómetro de este dispositivo.';
        });
      });
      if (mounted) setState(() => _stepsStarted = true);
    } catch (_) {
      if (mounted) setState(() => _sensorError = 'El podómetro no está disponible.');
    }
  }

  void _stopSteps() {
    _stepsSubscription?.cancel();
    setState(() => _stepsStarted = false);
  }

  @override
  void didUpdateWidget(covariant HabitInteractionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type || oldWidget.target != widget.target ||
        // El padre refleja cada segundo en initialValue. No reiniciar
        // Stopwatch cuando el valor externo es el mismo valor actual.
        (oldWidget.initialValue != widget.initialValue &&
         widget.initialValue != _value) ||
        oldWidget.unit != widget.unit) {
      _ticker?.cancel();
      _watch.stop();
      _watch.reset();
      _stepsSubscription?.cancel();
      _restoreInitialValue();
      _stepBaseline = null;
      _stepsBeforeResume = 0;
      _stepsStarted = false;
      _sensorError = null;
    }
    if (!widget.enabled && oldWidget.enabled) {
      _watch.stop();
      _ticker?.cancel();
      _stepsSubscription?.cancel();
      _stepsStarted = false;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _watch.stop();
    _stepsSubscription?.cancel();
    super.dispose();
  }

  String _clock(int v) => '${(v ~/ 60).toString().padLeft(2, '0')}:${(v % 60).toString().padLeft(2, '0')}';

  String get _heading {
    switch (widget.type) {
      case 'steps': return 'Podómetro automático';
      case 'breathing': return 'Respiración guiada';
      case 'pomodoro': return 'Modo concentración';
      case 'hydration': return 'Medidor de hidratación';
      case 'timer': return 'Temporizador';
      case 'stopwatch': return 'Cronómetro';
      default: return 'Contador de actividad';
    }
  }

  String get _breathingPhase {
    final position = _seconds % 12;
    if (position < 4) return 'Inhala · 4 segundos';
    if (position < 6) return 'Mantén · 2 segundos';
    return 'Exhala · 6 segundos';
  }

  @override
  Widget build(BuildContext context) {
    final green = HealthyAdaptive.accent, ink = HealthyAdaptive.text;
    final remaining = (_target - _seconds).clamp(0, _target);
    final display = widget.type == 'timer' || widget.type == 'pomodoro' ? remaining : _seconds;
    final icon = widget.type == 'steps' ? Icons.directions_walk_rounded :
      widget.type == 'hydration' ? Icons.water_drop_rounded :
      widget.type == 'breathing' ? Icons.air_rounded :
      widget.type == 'pomodoro' ? Icons.self_improvement_rounded :
      _timed ? Icons.timer_outlined : Icons.add_circle_outline_rounded;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: HealthyAdaptive.mint, borderRadius: BorderRadius.circular(26)),
      child: Column(children: [
        Row(children: [Icon(icon, color: green), const SizedBox(width: 8),
          Expanded(child: Text(_heading, style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w900)))]),
        const SizedBox(height: 20),
        if (widget.type == 'hydration') ...[
          WaterGlassFill(
            key: const ValueKey('habit-water-glass'),
            amountMl: _count,
            goalMl: _target,
          ),
        ] else Stack(alignment: Alignment.center, children: [
          SizedBox(width: 176, height: 176, child: CircularProgressIndicator(
            value: (_value / _target).clamp(0.0, 1.0), strokeWidth: 12,
            backgroundColor: HealthyAdaptive.surface, color: green)),
          Column(children: [
            Text(_timed ? _clock(display) : '$_count / $_target',
              style: TextStyle(color: ink, fontSize: 30, fontWeight: FontWeight.w900)),
            Text(_timed ? 'Meta ${_clock(_target)}' : widget.unit,
              style: TextStyle(color: HealthyAdaptive.muted)),
          ]),
        ]),
        const SizedBox(height: 16),
        if (widget.type == 'breathing' && !_done)
          Text(_breathingPhase, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink)),
        if (widget.type == 'steps') ...[
          const Text('Cuenta los pasos nuevos desde que inicias la medición. No representa el total diario.',
            textAlign: TextAlign.center),
          const SizedBox(height: 10),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: widget.enabled && !_done ? (_stepsStarted ? _stopSteps : _startSteps) : null,
            icon: Icon(_stepsStarted ? Icons.stop : Icons.directions_walk),
            label: Text(_done ? 'Objetivo alcanzado' : _stepsStarted ? 'Detener medición' : 'Iniciar medición'),
            style: FilledButton.styleFrom(backgroundColor: green))),
          if (_sensorError != null) Padding(padding: const EdgeInsets.only(top: 8),
            child: Text(_sensorError!, style: const TextStyle(color: Colors.red))),
        ] else if (_timed) ...[
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: widget.enabled && !_done ? _toggle : null,
            icon: Icon(_watch.isRunning ? Icons.pause : Icons.play_arrow),
            label: Text(_done ? 'Objetivo alcanzado' : _watch.isRunning ? 'Pausar' : _seconds == 0 ? 'Iniciar' : 'Reanudar'),
            style: FilledButton.styleFrom(backgroundColor: green))),
          if (widget.type == 'pomodoro' && _done)
            const Padding(padding: EdgeInsets.only(top: 8),
              child: Text('Bloque de concentración terminado. Puedes descansar 5 minutos después de guardar.')),
        ] else if (widget.type == 'hydration') ...[
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
            for (final ml in [100, 250, 500]) OutlinedButton(
              onPressed: widget.enabled && !_done ? () => _add(ml) : null,
              child: Text('+$ml ml')),
            IconButton.outlined(onPressed: widget.enabled && _count > 0 ? () => _add(-100) : null,
              icon: const Icon(Icons.undo), tooltip: 'Restar 100 ml'),
          ]),
        ] else ...[
          Row(children: [
            IconButton.filledTonal(onPressed: widget.enabled && _count > 0 ? () => _add(-1) : null,
              icon: const Icon(Icons.remove)),
            const SizedBox(width: 12),
            Expanded(child: FilledButton.icon(
              onPressed: widget.enabled && !_done ? () => _add(1) : null,
              icon: const Icon(Icons.add),
              label: Text(_done ? 'Objetivo alcanzado' : 'Registrar ${widget.unit}'),
              style: FilledButton.styleFrom(backgroundColor: green))),
          ]),
        ],
        const SizedBox(height: 12),
        // ExpansionTile construye internamente un ListTile. Su Material
        // inmediato evita que el fondo del Container oculte el ink splash.
        Material(
          color: HealthyAdaptive.mint,
          child: ExpansionTile(
            key: const ValueKey('habit-tool-instructions'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            leading: Icon(Icons.help_outline_rounded, color: green),
            title: Text(
              'Cómo usar esta herramienta',
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  HabitToolGuide.instructionsFor(widget.type, widget.unit),
                  style: TextStyle(color: ink, height: 1.45),
                ),
              ),
            ],
          ),
        ),
        Text(_done ? '¡Actividad lista! Guarda tu registro.' : 'Completa la actividad para guardar.',
          textAlign: TextAlign.center, style: TextStyle(color: ink)),
      ]),
    );
  }
}


/// Vaso de agua ilustrado mediante widgets; nivel de llenado animado a
/// partir de la medición registrada. No modifica el objetivo del servidor.
class WaterGlassFill extends StatelessWidget {
  const WaterGlassFill({
    super.key,
    required this.amountMl,
    required this.goalMl,
  });
  final int amountMl;
  final int goalMl;

  @override
  Widget build(BuildContext context) {
    final goal = goalMl <= 0 ? 1 : goalMl;
    final ratio = (amountMl / goal).clamp(0.0, 1.0).toDouble();
    return Semantics(
      label: 'Vaso con ${(ratio * 100).round()} por ciento del objetivo, '
          '$amountMl de $goal mililitros',
      child: Column(children: [
        SizedBox(
          width: 128,
          height: 168,
          child: TweenAnimationBuilder<double>(
            key: const ValueKey('habit-water-fill-animation'),
            tween: Tween<double>(begin: 0, end: ratio),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeInOutCubic,
            builder: (context, fill, _) => CustomPaint(
              painter: _WaterGlassPainter(
                fill: fill,
                outline: Theme.of(context).colorScheme.primary,
              ),
              child: Center(
                child: Text('${(fill * 100).round()} %',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text('$amountMl / $goal ml',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
      ]),
    );
  }
}

class _WaterGlassPainter extends CustomPainter {
  const _WaterGlassPainter({required this.fill, required this.outline});
  final double fill;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = Path()
      ..moveTo(10, 8)
      ..lineTo(size.width - 10, 8)
      ..lineTo(size.width - 23, size.height - 9)
      ..lineTo(23, size.height - 9)
      ..close();
    canvas.drawPath(shape, Paint()
      ..color = Colors.white.withValues(alpha: .13)
      ..style = PaintingStyle.fill);
    canvas.save();
    canvas.clipPath(shape);
    final top = size.height - 9 - fill * (size.height - 17);
    final water = Path()
      ..moveTo(0, top + 4)
      ..quadraticBezierTo(size.width * .25, top - 5,
        size.width * .5, top + 2)
      ..quadraticBezierTo(size.width * .75, top + 9,
        size.width, top)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(water, Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF72D8FA), Color(0xFF168DD5)],
      ).createShader(Offset.zero & size));
    canvas.restore();
    canvas.drawPath(shape, Paint()
      ..color = outline.withValues(alpha: .9)
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(covariant _WaterGlassPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.outline != outline;
}
