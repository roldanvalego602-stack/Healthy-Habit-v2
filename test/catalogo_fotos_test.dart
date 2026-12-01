import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthy_habit/páginas/catalogo/datos/catalogo_datos.dart';
import 'package:healthy_habit/páginas/catalogo/datos/bebidas_catalogo.dart';
import 'package:healthy_habit/páginas/catalogo/modelos/catalogo_item.dart';

void main() {
  final all = <CatalogoItem>[
    ...alimentosCatalogo,
    ...ejerciciosCatalogo,
    ...consejosCatalogo,
    ...bebidasCatalogo,
  ];

  const photos = <String, String>{
    'avena': 'avena.jpg',
    'huevo': 'huevo.jpg',
    'lentejas': 'lentejas.jpg',
    'sentadillas': 'sentadillas.jpg',
    'plancha': 'plancha.jpg',
    'caminar': 'caminar.jpg',
    'dormir_mejor': 'dormir_mejor.jpg',
    'prevenir_caidas': 'prevenir_caidas.jpg',
    'pausas_activas': 'pausas_activas.jpg',
  };

  const nuevas = <String, String>{
    'manzana': 'manzana.jpeg',
    'zanahoria': 'zanahoria.jpeg',
    'espinaca': 'espinaca.jpeg',
    'arroz_integral': 'arrozintegral.jpeg',
    'tortilla_maiz': 'tortillas.jpeg',
    'garbanzos': 'garbanzos.jpeg',
    'pollo': 'pollo cocido.jpeg',
    'yogur_natural': 'yogur natural.jpeg',
    'flexiones_pared': 'flexiones pared.jpeg',
    'curl_biceps': 'curl de biceps.jpeg',
    'estiramiento_hombros': 'movimiento suave de hombros.jpeg',
    'puente_gluteo': 'puente de gluteos.jpeg',
    'movilidad_cadera': 'movilidad de cadera.jpeg',
    'estiramiento_pantorrilla': 'estiramiento de pantorrilla.jpeg',
    'equilibrio_apoyo': 'equilibrio con apoyo.jpeg',
    'recuperacion_actividad': 'recuperarse despues de la actividad.jpeg',
    'rutina_nocturna': 'preparar rutina nocturna.jpeg',
    'pausas_estudio': 'pausas de movimiento.jpeg',
    'agua_natural': 'agua natural.jpeg',
    'agua_mineral': 'agua mineral.jpeg',
    'infusion': 'infusion sin azucar.jpeg',
    'leche': 'leche sin azucar.jpeg',
    'cafe': 'cafe sin azucar.jpeg',
    'jugo': 'jugo de frutas.jpeg',
    'refresco': 'refresco azucarado.jpeg',
  };

  test('cada fotografía del ZIP pertenece a la ficha correcta', () {
    expect(all.length, 35);
    expect(all.where((item) => item.imagen.isNotEmpty), hasLength(34));
    for (final entry in photos.entries) {
      final items = all.where((item) => item.id == entry.key).toList();
      expect(items, hasLength(1), reason: entry.key);
      expect(items.first.imagen,
          'assets/images/catalogo/${entry.value}');
    }
  });

  test('las 25 fotos nuevas corresponden a su ficha y existen en assets', () {
    expect(nuevas, hasLength(25));
    for (final entry in nuevas.entries) {
      final item = all.singleWhere((element) => element.id == entry.key);
      final ruta = 'assets/images/catalogo/${entry.value}';
      expect(item.imagen, ruta, reason: entry.key);
      expect(File(ruta).existsSync(), isTrue, reason: ruta);
    }
  });

  test('el catálogo conserva las fichas y categorías existentes', () {
    expect(alimentosCatalogo.length, 12);
    expect(ejerciciosCatalogo.length, 10);
    expect(consejosCatalogo.length, 6);
    expect(bebidasCatalogo.length, 7);
    expect(all.every((item) =>
        item.titulo.isNotEmpty &&
        item.descripcion.isNotEmpty &&
        (item.imagen.isEmpty || item.imagen.endsWith('.jpg') ||
            item.imagen.endsWith('.jpeg'))), isTrue);
  });
}
