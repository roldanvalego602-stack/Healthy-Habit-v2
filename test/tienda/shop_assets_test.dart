import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/páginas/tienda/shop_service.dart';
import '../../lib/páginas/tienda/healthy_mascot_outfit.dart';
import '../../lib/tema/healthy_asset_catalog.dart';
import '../../lib/tema/healthy_cosmetics.dart';

void main() {
  testWidgets('la sudadera conserva ventana para el rostro sin desbordar',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(
        child: HealthyHoodieOverlay(size: 135),
      )),
    ));
    expect(find.byType(HealthyHoodieOverlay), findsOneWidget);
    expect(find.byType(ClipOval), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la sudadera se adapta también a una vista reducida',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(
        child: HealthyHoodieOverlay(size: 64),
      )),
    ));
    expect(find.byType(HealthyHoodieOverlay), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el conjunto equipado usa el mismo rostro visible',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(
        child: HealthyMascotOutfit(
          equipped: {'torso': 'leaf_hoodie'},
        ),
      )),
    ));
    expect(find.byType(HealthyHoodieOverlay), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('los 8 accesorios gráficos están vinculados al catálogo', () {
    expect(HealthyAssetCatalog.shopImages.length, 8);
    for (final entry in HealthyAssetCatalog.shopImages.entries) {
      final item = shopItemById(entry.key);
      expect(item, isNotNull, reason: entry.key);
      expect(entry.value.endsWith('.png'), isTrue);
      expect(item!.slot, isNotNull);
    }
  });

  test('cada cosmético nuevo existe, tiene nombre, precio y PNG/GIF', () {
    expect(HealthyCosmetics.artwork.length, 39);
    for (final entry in HealthyCosmetics.artwork.entries) {
      final item = shopItemById(entry.key);
      expect(item, isNotNull, reason: 'No existe: ${entry.key}');
      expect(item!.price, greaterThan(0), reason: entry.key);
      expect(File(entry.value).existsSync(), isTrue, reason: entry.value);
      expect(entry.value.endsWith('.png') || entry.value.endsWith('.gif'),
          isTrue, reason: entry.value);
    }
    expect(HealthyCosmetics.artwork['avatar_snowman']!.endsWith('.gif'),
        isTrue);
  });

  test('los marcos y banners equipan las ranuras de perfil', () {
    for (final item in shopCatalog) {
      if (item.category == 'Marcos') expect(item.slot, 'perfil_marco');
      if (item.category == 'Banners') expect(item.slot, 'perfil_banner');
      if (item.category == 'Avatares' &&
          HealthyCosmetics.artwork.containsKey(item.id)) {
        expect(item.slot, 'perfil_avatar');
      }
    }
    for (final id in HealthyCosmetics.reactionEmoji.keys) {
      expect(shopItemById(id)?.category, 'Reacciones');
      expect(shopItemById(id)?.slot, isNull);
    }
  });

  test('un artículo comprado desaparece de la tienda pero permanece en catálogo', () {
    final state = ShopState(
      coins: 500,
      owned: {'frame_arcane', 'banner_gradient_yellow_pink'},
      equipped: {'perfil_marco': 'frame_arcane'},
    );
    final available = availableShopItems(state);
    expect(available.any((item) => item.id == 'frame_arcane'), isFalse);
    expect(available.any((item) =>
      item.id == 'banner_gradient_yellow_pink'), isFalse);
    expect(available.any((item) => item.id == 'frame_emerald'), isTrue);
    expect(shopItemById('frame_arcane'), isNotNull);
    expect(state.owns('frame_arcane'), isTrue);
    expect(availableShopItems(state, category: 'Marcos')
        .every((item) => item.category == 'Marcos'), isTrue);
    expect(availableShopItems(state, category: 'Marcos')
        .any((item) => item.id == 'frame_arcane'), isFalse);
  });

  test('los cosméticos provisionales no se ofrecen ni se equipan', () {
    const removed = {
      'crown', 'mint_aura', 'elite_avatar', 'banner',
      'avatar_frame', 'streak_guard', 'mint_scarf', 'bandana', 'cape', 'pixel_glasses',
      'cat_ears',
    };
    for (final id in removed) {
      expect(isShopItemVisible(id), isFalse, reason: id);
      expect(shopItemById(id), isNotNull,
          reason: 'Las compras antiguas deben conservar su identificador.');
    }
    final available = availableShopItems(null);
    expect(available.any((item) => removed.contains(item.id)), isFalse);
    expect(available.any((item) =>
        item.id == 'achievement_display'), isTrue);
    expect(available.any((item) =>
        item.id == 'leaf_crown'), isTrue);
  });

  test('no hay identificadores duplicados en tienda', () {
    final ids = shopCatalog.map((item) => item.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('nuevos objetos tienen precios y ranuras coherentes', () {
    const expected = <String, (int, String)>{
      'sports_headband': (70, 'cabeza'),
      'leaf_headphones': (140, 'cabeza'),
      'leaf_hoodie': (200, 'torso'),
      'wellness_medal': (100, 'cuello'),
      'water_bottle': (90, 'mano'),
      'leaf_backpack': (170, 'espalda'),
    };
    for (final entry in expected.entries) {
      final item = shopItemById(entry.key)!;
      expect(item.price, entry.value.$1);
      expect(item.slot, entry.value.$2);
    }
  });

  test('los estilos de avatar y banner apuntan a los PNG registrados', () {
    expect(HealthyAssetCatalog.avatars.keys.toSet(),
        {'naturaleza', 'agua', 'energia'});
    expect(HealthyAssetCatalog.banners.keys.toSet(),
        {'Amanecer', 'Bosque', 'Océano'});
    expect(
      [...HealthyAssetCatalog.avatars.values,
        ...HealthyAssetCatalog.banners.values]
          .every((file) => file.endsWith('.png')),
      isTrue,
    );
  });
}
