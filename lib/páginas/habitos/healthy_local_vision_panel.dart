import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../servicios/healthy_local_image_recognition.dart';
import '../../servicios/healthy_visual_match.dart';
import '../../servicios/healthy_specific_food_recognition.dart';
import '../../servicios/healthy_food_model_service.dart';
import '../../tema/healthy_theme.dart';

/// Análisis local y comparación informativa con el hábito elegido.
/// Nunca verifica acciones humanas ni modifica XP, monedas o registros.
class HealthyLocalVisionPanel extends StatefulWidget {
  const HealthyLocalVisionPanel({
    super.key,
    required this.image,
    this.saving = false,
    this.analyzeOnSelection = false,
    this.requiredForRegistration = false,
    this.onAnalysisFinished,
    this.habitTitle = '',
    this.category = '',
    this.initialProfile,
  });

  final Uint8List image;
  final bool saving;
  final bool analyzeOnSelection;
  final bool requiredForRegistration;
  final ValueChanged<bool>? onAnalysisFinished;
  final String habitTitle;
  final String category;
  final String? initialProfile;

  @override
  State<HealthyLocalVisionPanel> createState() =>
      _HealthyLocalVisionPanelState();
}

class _HealthyLocalVisionPanelState extends State<HealthyLocalVisionPanel> {
  static const _profiles = <String, String>{
    'fruit_vegetable': 'Frutas y verduras',
    'hydration': 'Agua e hidratación',
    'meal': 'Comida',
  };
  int _request = 0;
  bool _busy = false;
  bool _showDetails = false;
  bool _showTechnicalLabels = false;
  bool _showSpecializedLabels = false;
  bool _modelInstalled = false;
  bool _installingModel = false;
  String? _modelError;
  List<HealthyDetectedLabel>? _specializedLabels;
  String? _error;
  String? _profile;
  List<HealthyDetectedLabel>? _labels;

  @override
  void initState() {
    super.initState();
    _loadModelStatus();
    _profile = widget.initialProfile ??
        HealthyVisualMatch.suggestedProfile(
          widget.habitTitle, widget.category);
    // El registro de hábitos habilita reconocimiento al seleccionar la
    // fotografía, una acción explícita. La inferencia sigue siendo local.
    if (widget.analyzeOnSelection) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.saving) _analyze();
      });
    }
  }

  @override
  void didUpdateWidget(covariant HealthyLocalVisionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.image, widget.image) ||
        oldWidget.habitTitle != widget.habitTitle ||
        oldWidget.category != widget.category) {
      _request++;
      _busy = false;
      _error = null;
      _labels = null;
      _specializedLabels = null;
      // El padre reinicia este estado al elegir otra fotografía.
      _showDetails = false;
      _showTechnicalLabels = false;
      _showSpecializedLabels = false;
      _profile = widget.initialProfile ??
          HealthyVisualMatch.suggestedProfile(
              widget.habitTitle, widget.category);
      _modelError = null;
      if (widget.analyzeOnSelection) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !widget.saving) _analyze();
        });
      }
    }
  }

  Future<void> _loadModelStatus() async {
    try {
      final status = await const HealthyFoodModelService().status();
      if (!mounted) return;
      setState(() => _modelInstalled = status.installed);
    } catch (_) {
      // En iOS, web o escritorio el canal Android no existe.
      if (mounted) setState(() => _modelInstalled = false);
    }
  }

  Future<void> _installModel() async {
    if (_installingModel || _busy || widget.saving) return;
    setState(() {
      _installingModel = true;
      _modelError = null;
    });
    try {
      await const HealthyFoodModelService().install();
      if (!mounted) return;
      setState(() => _modelInstalled = true);
    } catch (error) {
      if (!mounted) return;
      final detail = error is PlatformException
          ? (error.message ?? error.code)
          : error.runtimeType.toString();
      setState(() => _modelError =
          'No se pudo instalar el modelo. '
          'Comprueba la conexión y el espacio disponible. '
          'Detalle: $detail.');
    } finally {
      if (mounted) setState(() => _installingModel = false);
    }
    // Instalar el modelo no activa análisis automático.

  }

  Future<void> _analyze() async {
    if (_busy || widget.saving || !HealthyLocalImageRecognition.supported) {
      return;
    }
    final current = ++_request;
    widget.onAnalysisFinished?.call(false);
    setState(() {
      _busy = true;
      _error = null;
      _labels = null;
      _specializedLabels = null;
      _showDetails = false;
      _showTechnicalLabels = false;
      _showSpecializedLabels = false;
    });
    try {
      final warning = await HealthyFoodModelService.memoryWarning();
      if (!mounted || current != _request) return;
      if (warning != null) {
        setState(() => _error = warning);
        return;
      }
      final result = await const HealthyLocalImageRecognition()
          .analyze(widget.image)
          .timeout(const Duration(seconds: 25));
      if (!mounted || current != _request) return;
      if (!mounted || current != _request) return;
      setState(() => _labels = result);
      // Notifica únicamente que el detector consiguió etiquetas.
      // No certifica la actividad ni la identidad del usuario.
      final expectedProfile = HealthyVisualMatch.suggestedProfile(
          widget.habitTitle, widget.category);
      final compatibility = HealthyVisualMatch.evaluate(
          labels: result, profile: expectedProfile);
      widget.onAnalysisFinished?.call(compatibility.isMatch);
    } catch (error) {
      if (!mounted || current != _request) return;
      debugPrint('ML Kit image labeling failed: $error');
      setState(() => _error =
          'No fue posible ejecutar el reconocimiento de esta foto. '
          'Comprueba que instalaste la última versión de Healthy Habit '
          'en Android o iOS e inténtalo nuevamente. '
          'Detalle técnico: ${error.runtimeType}.');
    } finally {
      if (mounted && current == _request) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _analyzeSpecialized() async {
    if (_busy || widget.saving || !_modelInstalled ||
        !HealthyFoodModelService.supported || _labels == null) {
      return;
    }
    final current = ++_request;
    setState(() {
      _busy = true;
      _modelError = null;
    });
    try {
      final warning = await HealthyFoodModelService.memoryWarning();
      if (!mounted || current != _request) return;
      if (warning != null) {
        setState(() => _modelError = warning);
        return;
      }
      final result = await const HealthyFoodModelService()
          .analyze(widget.image).timeout(const Duration(seconds: 25));
      if (!mounted || current != _request) return;
      setState(() => _specializedLabels = result.labels);
      final expectedProfile = HealthyVisualMatch.suggestedProfile(
          widget.habitTitle, widget.category);
      widget.onAnalysisFinished?.call(HealthyVisualMatch.evaluateCombined(
        labels: _labels ?? const [],
        profile: expectedProfile,
        specializedLabels: result.labels,
      ).isMatch);
    } catch (_) {
      if (mounted && current == _request) {
        setState(() => _modelError = 'El motor especializado no pudo '
            'examinar esta foto. Puedes conservar el resultado general.');
      }
    } finally {
      if (mounted && current == _request) setState(() => _busy = false);
    }
  }

  Widget _labelBar(HealthyDetectedLabel label) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(
          HealthyVisualMatch.displayName(label.name),
          style: TextStyle(color: HealthyAdaptive.text))),
        Text('${(label.confidence * 100).round()}%',
          style: TextStyle(color: HealthyAdaptive.muted)),
      ]),
      const SizedBox(height: 3),
      LinearProgressIndicator(
        value: label.confidence.clamp(0.0, 1.0),
        minHeight: 4,
      ),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final match = _labels == null
        ? null
        : HealthyVisualMatch.evaluateCombined(
            labels: _labels!, profile: _profile,
            specializedLabels: _specializedLabels);
    final specific = _labels == null
        ? null
        : (_specializedLabels != null
            ? HealthySpecificFoodRecognition.identifyFromSpecializedModel(
                _specializedLabels!)
            : HealthySpecificFoodRecognition.identify(_labels!));
    final relevant = _labels == null
        ? const <HealthyDetectedLabel>[]
        : HealthyVisualMatch.relevantLabels(
            labels: _labels!, profile: _profile);
    final expectedHabitProfile = HealthyVisualMatch.suggestedProfile(
      widget.habitTitle, widget.category);
    final exploratory = widget.habitTitle.isNotEmpty &&
        expectedHabitProfile != null &&
        _profile != expectedHabitProfile;
    final resultColor = match == null
        ? HealthyAdaptive.muted
        : match.isMatch ? HealthyAdaptive.accent
            : Theme.of(context).colorScheme.error;

    return Container(
      key: const ValueKey('healthy-local-vision-panel'),
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HealthyAdaptive.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HealthyAdaptive.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(Icons.center_focus_strong_outlined,
                color: HealthyAdaptive.accent, size: 21),
            const SizedBox(width: 8),
            Expanded(child: Text('Análisis de evidencia visual',
              style: TextStyle(color: HealthyAdaptive.text,
                  fontWeight: FontWeight.w800))),
            const Text('LOCAL', style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          Text('Google ML Kit identifica elementos de la fotografía. '
              'Comparamos el resultado con el tipo de hábito esperado; '
              'esto no prueba que se haya realizado la actividad.',
            style: TextStyle(color: HealthyAdaptive.muted, fontSize: 12)),
          const SizedBox(height: 12),
          if (widget.habitTitle.isEmpty) ...[
          DropdownButtonFormField<String>(
              key: const ValueKey('healthy-local-vision-profile'),
              initialValue: _profile,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: widget.habitTitle.isEmpty
                    ? 'Categoría para comparación exploratoria'
                    : 'Comparación visual del hábito',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final entry in _profiles.entries)
                  DropdownMenuItem(
                      value: entry.key, child: Text(entry.value)),
              ],
              onChanged: widget.saving ? null : (value) {
                setState(() => _profile = value);
              },
            ),
            const SizedBox(height: 5),
            Text(widget.habitTitle.isEmpty
                ? 'Cambiar de categoría solo recalcula la comparación; '
                  'no identifica automáticamente una actividad.'
                : 'La comparación está asociada al hábito '
                  '«${widget.habitTitle}». Seleccionar otra categoría '
                  'solo explora etiquetas: no verifica ese hábito.',
                style: TextStyle(color: HealthyAdaptive.muted,
                    fontSize: 11)),
            ],
          if (widget.habitTitle.isNotEmpty)
            Text('Hábito: ${widget.habitTitle}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('healthy-local-vision-analyze'),
            onPressed: _busy || widget.saving ||
                !HealthyLocalImageRecognition.supported ? null : _analyze,
            icon: _busy
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.document_scanner_outlined),
            label: Text(_busy ? 'Analizando fotografía…' :
                _labels == null ? 'Analizar fotografía' :
                'Analizar nuevamente'),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('Buscando elementos reconocibles en la imagen…',
                textAlign: TextAlign.center),
            ),
          if (_modelInstalled && _labels != null) ...[
            const SizedBox(height: 9),
            OutlinedButton.icon(
              key: const ValueKey('healthy-local-vision-specialized'),
              onPressed: _busy || widget.saving
                  ? null : _analyzeSpecialized,
              icon: const Icon(Icons.restaurant_menu_rounded),
              label: Text(_specializedLabels == null
                  ? 'Analizar alimentos con el modelo instalado'
                  : 'Repetir análisis especializado'),
            ),
            const Text('Opcional. Se ejecuta después del detector general '
              'para reducir el consumo de memoria.',
              style: TextStyle(fontSize: 11)),
          ],
          if (_labels == null && !_busy &&
              HealthyLocalImageRecognition.supported)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(widget.requiredForRegistration
                  ? 'Este hábito requiere ejecutar el reconocimiento '
                    'de la fotografía antes de registrar.'
                  : 'La fotografía está lista. Pulsa Analizar cuando '
                    'quieras; puedes registrar el hábito sin analizarla.'),
            ),
          if (!HealthyLocalImageRecognition.supported)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('El reconocimiento local requiere Android o iOS.'),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SelectableText(_error!, style: TextStyle(
                  color: Theme.of(context).colorScheme.error)),
            ),
          if (match != null) ...[
            const SizedBox(height: 14),
            Container(
              key: const ValueKey('healthy-local-vision-verdict'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: resultColor.withValues(alpha: 0.08),
                border: Border.all(color: resultColor.withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(match.isMatch ? Icons.check_circle_outline :
                      Icons.help_outline, color: resultColor),
                  const SizedBox(width: 8),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(match.isMatch
                            ? (exploratory
                                ? 'Coincidencia exploratoria'
                                : 'Imagen compatible con el hábito')
                            : 'Imagen sin coincidencia suficiente',
                        style: TextStyle(color: resultColor,
                            fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Text(match.message, style: TextStyle(
                          color: HealthyAdaptive.text, fontSize: 12)),
                      const SizedBox(height: 5),
                      Text('Resultado de reconocimiento visual: '
                        'no verifica que realizaste el hábito ni modifica XP.',
                        style: TextStyle(color: HealthyAdaptive.muted,
                          fontSize: 11)),
                      if (exploratory) ...[
                        const SizedBox(height: 5),
                        Text('El hábito activo espera '
                            '«${HealthyVisualMatch.titleOf(expectedHabitProfile)}». '
                            'Esta comparación no respalda ese hábito.',
                          style: TextStyle(
                              color: HealthyAdaptive.muted, fontSize: 11)),
                      ],
                      if (match.isMatch) ...[
                        const SizedBox(height: 5),
                        Text(
                            _specializedLabels != null &&
                                    match.matchedLabel != null &&
                                    HealthySpecificFoodRecognition
                                        .identifyFromSpecializedModel(
                                            _specializedLabels!).sourceLabel ==
                                        match.matchedLabel
                                ? 'Puntuación del modelo específico: '
                                  '${(match.confidence * 100).round()}%'
                                : 'Confianza de la etiqueta de ML Kit: '
                                  '${(match.confidence * 100).round()}%',
                          style: TextStyle(color: HealthyAdaptive.text,
                              fontWeight: FontWeight.w700, fontSize: 12)),
                      ],
                    ],
                  )),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const SizedBox(height: 9),
            TextButton.icon(
              key: const ValueKey('healthy-vision-detail-toggle'),
              onPressed: () => setState(() => _showDetails = !_showDetails),
              icon: Icon(_showDetails ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded),
              label: Text(_showDetails
                  ? 'Ocultar detalles técnicos'
                  : 'Ver detalles del análisis'),
            ),
            if (_showDetails) ...[
            if (_profile == 'fruit_vegetable' || _profile == 'meal') ...[
              Container(
                key: const ValueKey('healthy-specific-food-result'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HealthyAdaptive.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: HealthyAdaptive.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(specific?.isSpecific == true
                        ? Icons.restaurant_outlined
                        : Icons.manage_search_rounded,
                      color: HealthyAdaptive.accent, size: 20),
                    const SizedBox(width: 9),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Identificación de alimento',
                          style: TextStyle(
                            color: HealthyAdaptive.text,
                            fontWeight: FontWeight.w700,
                          )),
                        const SizedBox(height: 5),
                        Text(specific?.isSpecific == true
                            ? _specializedLabels != null
                                ? 'Posible ${specific!.name}. '
                                  'Puntuación del modelo especializado: '
                                  '${(specific.confidence * 100).round()} %.'
                                : 'Etiqueta concreta de ML Kit: '
                                  '${specific!.name} '
                                  '(${(specific.confidence * 100).round()} %).'
                            : _specializedLabels == null
                                ? 'Alimento específico no identificado. '
                                  'El detector general puede reconocer '
                                  '«fruta» sin distinguir cuál es.'
                                : 'El modelo específico no encontró '
                                  'una clase suficientemente clara.',
                          style: TextStyle(
                            color: HealthyAdaptive.text, fontSize: 12)),
                        const SizedBox(height: 5),
                        Text('No es una identificación confirmada ni '
                            'una prueba de consumo.',
                          style: TextStyle(
                            color: HealthyAdaptive.muted, fontSize: 11)),
                      ],
                    )),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_specializedLabels != null &&
                _specializedLabels!.isNotEmpty) ...[
              TextButton.icon(
                key: const ValueKey('healthy-food-model-technical-toggle'),
                icon: Icon(_showSpecializedLabels
                    ? Icons.expand_less : Icons.expand_more),
                onPressed: () => setState(
                    () => _showSpecializedLabels = !_showSpecializedLabels),
                label: Text(_showSpecializedLabels
                    ? 'Ocultar otras hipótesis del modelo específico'
                    : 'Ver otras hipótesis del modelo específico'),
              ),
              if (_showSpecializedLabels) ...[
                Text('Puntuaciones de las cinco clases más altas. '
                    'No son probabilidades calibradas ni prueban consumo.',
                  style: TextStyle(
                      color: HealthyAdaptive.muted, fontSize: 11)),
                for (final item in _specializedLabels!)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(
                        HealthySpecificFoodRecognition.foodNames[
                            item.name.toLowerCase()] ??
                            item.name.replaceAll('_', ' '),
                        style: TextStyle(color: HealthyAdaptive.text,
                            fontSize: 12))),
                      Text('${(item.confidence * 100).round()} %',
                        style: TextStyle(
                            color: HealthyAdaptive.muted, fontSize: 12)),
                    ]),
                  ),
              ],
            ],
            if (HealthyFoodModelService.supported) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Icon(Icons.psychology_outlined,
                            color: HealthyAdaptive.accent),
                        const SizedBox(width: 7),
                        Expanded(child: Text('Modelo especializado · '
                            '65 categorías visuales',
                          style: TextStyle(color: HealthyAdaptive.text,
                              fontSize: 13,
                              fontWeight: FontWeight.w700))),
                        if (_modelInstalled)
                          Icon(Icons.check_circle_outline_rounded,
                              color: HealthyAdaptive.accent, size: 18),
                      ]),
                      const SizedBox(height: 6),
                      Text(_modelInstalled
                          ? 'Instalado en el dispositivo. La foto se '
                            'analiza sin conexión y no se sube.'
                          : 'Descarga opcional de los pesos '
                            '(aprox. 1,3 MB). Solo se descarga el '
                            'modelo, no se transmite tu foto.',
                        style: TextStyle(
                            color: HealthyAdaptive.muted, fontSize: 11)),
                      if (!_modelInstalled) ...[
                        const SizedBox(height: 9),
                        OutlinedButton.icon(
                          key: const ValueKey('healthy-install-food-model'),
                          onPressed: _installingModel ||
                                  _busy || widget.saving
                              ? null : _installModel,
                          icon: _installingModel
                              ? const SizedBox(width: 17, height: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2))
                              : const Icon(Icons.download_rounded),
                          label: Text(_installingModel
                              ? 'Descargando y comprobando…'
                              : 'Activar modelo específico'),
                        ),
                      ],
                      if (_modelError != null) ...[
                        const SizedBox(height: 6),
                        Text(_modelError!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 11)),
                      ],
                      const SizedBox(height: 5),
                      Text('SekoKuva Mobile 423K · BC Bertenex Oy · '
                          'Apache 2.0. Puede equivocarse y no '
                          'acredita consumo ni XP.',
                        style: TextStyle(
                            color: HealthyAdaptive.muted, fontSize: 10)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            Text('Elementos relacionados con la categoría:',
              key: const ValueKey('healthy-local-vision-result'),
              style: TextStyle(color: HealthyAdaptive.text,
                  fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (relevant.isEmpty)
              Text('No hay etiquetas relevantes para esta categoría. '
                  'Esto no significa que el objeto no esté en la imagen: '
                  'el etiquetador general puede omitirlo.',
                style: TextStyle(color: HealthyAdaptive.muted,
                    fontSize: 12)),
            for (final label in relevant)
              _labelBar(label),
            if (_labels!.length > relevant.length) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                key: const ValueKey('healthy-local-vision-technical-toggle'),
                onPressed: () => setState(
                    () => _showTechnicalLabels = !_showTechnicalLabels),
                icon: Icon(_showTechnicalLabels
                    ? Icons.expand_less : Icons.expand_more),
                label: Text(_showTechnicalLabels
                    ? 'Ocultar etiquetas técnicas'
                    : 'Ver etiquetas técnicas (pueden ser incorrectas)'),
              ),
            ],
            if (_showTechnicalLabels) ...[
              Text('Salida sin filtrar de ML Kit. Estas etiquetas '
                  'son hipótesis del modelo, no hechos confirmados.',
                style: TextStyle(color: HealthyAdaptive.muted,
                    fontSize: 11)),
              for (final label in _labels!)
                _labelBar(label),
            ],
            const SizedBox(height: 9),
            Text('Una coincidencia indica contenido visible compatible, '
                'no consumo ni cumplimiento. No entrega XP adicional.',
              style: TextStyle(color: HealthyAdaptive.muted, fontSize: 11)),
            ],
          ],
        ],
      ),
    );
  }
}
