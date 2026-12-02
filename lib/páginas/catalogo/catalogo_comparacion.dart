import 'package:flutter/material.dart';

import '../../servicios/healthy_voice_guide.dart';
import 'catalogo_explorador.dart';
import 'catalogo_media.dart';
import 'modelos/catalogo_item.dart';

/// Comparación de fichas educativas: sin decisiones clínicas ni cambios de XP.
class CatalogoComparacion extends StatefulWidget {
  const CatalogoComparacion({
    super.key,
    required this.items,
    required this.onAbrir,
    required this.onQuitar,
    required this.onLimpiar,
  });

  final List<CatalogoItem> items;
  final ValueChanged<CatalogoItem> onAbrir;
  final ValueChanged<CatalogoItem> onQuitar;
  final VoidCallback onLimpiar;

  @override
  State<CatalogoComparacion> createState() => _CatalogoComparacionState();
}

class _CatalogoComparacionState extends State<CatalogoComparacion> {
  bool _soloDiferencias = false;
  List<CatalogoItem> get items => widget.items;

  static const _nutrientes = [
    'Proteína', 'Grasas', 'Carbohidratos', 'Fibra',
  ];

  List<String> get _campos {
    if (items.isEmpty) return const [];
    if (items.first.categoria == 'Alimentos') {
      return [..._nutrientes, 'Referencia', 'Grupo del plato'];
    }
    if (items.first.categoria == 'Bebidas') {
      return ['Grupo de bebida'];
    }
    if (items.first.categoria == 'Ejercicios') {
      return ['Grupo muscular', 'Equipo', 'Impacto', 'Modalidad'];
    }
    return ['Objetivo', 'Frecuencia', 'Lugar', 'Costo'];
  }

  String _valor(CatalogoItem item, String campo) {
    if (_nutrientes.contains(campo)) {
      final numero = CatalogoExplorador.nutriente(item, campo);
      return numero == null ? 'Sin dato' : '${numero.toStringAsFixed(1)} g';
    }
    return item.detalles[campo] ?? 'Sin dato';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final diferencias = _campos.where((campo) {
      final values = items.map((item) => _valor(item, campo)).toSet();
      return values.length > 1;
    }).toSet();
    final visibles = _soloDiferencias ? _campos
        .where(diferencias.contains).toList() : _campos;
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 10),
              child: Row(children: [
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Comparar elementos',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900)),
                    Text('${items.length} seleccionados · datos lado a lado',
                      style: theme.textTheme.bodySmall),
                  ],
                )),
                IconButton(
                  tooltip: 'Escuchar la comparación',
                  onPressed: () {
                    final lines = <String>['Comparación de elementos.'];
                    for (final item in items) {
                      lines.add(item.titulo);
                      for (final campo in _campos) {
                        lines.add('$campo: ${_valor(item, campo)}.');
                      }
                    }
                    HealthyVoiceGuide.instance.speak(
                      lines.join(' '), preview: true);
                  },
                  icon: const Icon(Icons.record_voice_over_rounded),
                ),
                TextButton(
                  onPressed: widget.onLimpiar,
                  child: const Text('Limpiar'),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Wrap(
                spacing: 9, runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    avatar: const Icon(Icons.difference_rounded, size: 18),
                    label: Text('${diferencias.length} características diferentes'),
                  ),
                  FilterChip(
                    key: const ValueKey('comparacion-solo-diferencias'),
                    label: const Text('Solo diferencias'),
                    selected: _soloDiferencias,
                    onSelected: (value) =>
                        setState(() => _soloDiferencias = value),
                  ),
                  if (diferencias.isEmpty)
                    const Text('Los campos disponibles coinciden.'),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                scrollDirection: Axis.horizontal,
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: SizedBox(
                        width: 210,
                        child: Card(
                          elevation: 0,
                          color: color.surfaceContainerLowest,
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        12, 12, 12, 4),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                    CatalogoMedia(item: item, altura: 110),
                                    const SizedBox(height: 10),
                                    Text(item.titulo,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 5),
                                    Text(item.descripcion,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall),
                                    const SizedBox(height: 12),
                                    for (final campo in visibles) ...[
                                      Text(campo, style: theme.textTheme.labelSmall
                                        ?.copyWith(color: color.onSurfaceVariant)),
                                      const SizedBox(height: 3),
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: diferencias.contains(campo)
                                              ? color.primaryContainer.withValues(alpha: 0.42)
                                              : color.surfaceContainerLow,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 6),
                                          child: Text(_valor(item, campo),
                                            style: theme.textTheme.bodyMedium?.copyWith(
                                              fontWeight: FontWeight.w700)),
                                        ),
                                      ),
                                      const SizedBox(height: 9),
                                    ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                    12, 6, 12, 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: () => widget.onAbrir(item),
                                      icon: const Icon(Icons.open_in_new,
                                          size: 17),
                                      label: const Text('Ver ficha'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => widget.onQuitar(item),
                                      icon: const Icon(
                                          Icons.remove_circle_outline,
                                          size: 16),
                                      label: const Text('Quitar'),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Text(
                items.first.categoria == 'Alimentos'
                  ? 'Datos orientativos de las fichas. No equipara crudo con '
                      'cocido ni convierte porciones o cantidades faltantes.'
                  : 'Comparación educativa de características registradas; '
                      'no constituye una indicación personalizada.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
