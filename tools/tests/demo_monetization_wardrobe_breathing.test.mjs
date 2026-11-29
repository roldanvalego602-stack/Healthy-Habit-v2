import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';

const read = (file) => readFileSync(file, 'utf8');
const season = read('lib/páginas/tienda/season_pass_preview_screen.dart');
const shop = read('lib/páginas/tienda/store_screen.dart');
const breathing = read('lib/páginas/habitos/habit_interaction_card.dart');
const wardrobe = read('lib/páginas/tienda/wardrobe_screen.dart');
const mascot = read('lib/páginas/tienda/healthy_mascot_live.dart');
const profile = read('lib/páginas/perfil/profile_screen.dart');
const chatbot = read('lib/páginas/chatbot/nutrichat.dart');
const chatAvatar = read('lib/páginas/chatbot/mr_healthy_chat_avatar.dart');
const shelf = read('lib/páginas/tienda/healthy_achievement_display.dart');
const outfit = read('lib/páginas/tienda/healthy_mascot_outfit.dart');

test('monetización es únicamente exhibición sin dinero ni economía real', () => {
  assert.match(shop, /const SeasonPassPreviewScreen\(\)/);
  assert.match(season, /Simulación académica/);
  assert.match(season, /No se realiza ningún cargo ni se entregan recompensas/);
  assert.match(season, /_explain\('Pase premium'\)/);
  assert.doesNotMatch(season, /cloud_firestore|cloud_functions|Firebase|in_app_purchase|buy\(/);
});

test('el cronómetro no se reinicia al informar su propio avance al padre', () => {
  assert.match(breathing, /widget\.initialValue != _value/);
  assert.match(breathing, /_watch\.elapsed\.inSeconds/);
  assert.match(breathing, /Timer\.periodic/);
});

test('el armario conserva y gira accesorios, y centraliza títulos de perfil', () => {
  assert.match(wardrobe, /'rotation': rotation/);
  assert.match(wardrobe, /Transform\.rotate\(/);
  assert.match(wardrobe, /wardrobe-accessory-rotation/);
  assert.match(wardrobe, /perfil_titulo/);
  assert.match(wardrobe, /'profileTitle': title\.name/);
  assert.match(wardrobe, /httpsCallable\('selectProfileTitleBeta'\)/);
  assert.match(wardrobe, /wardrobe-title-collection/);
  assert.doesNotMatch(profile, /_showCustomization\(/);
  assert.match(shelf, /class HealthyAchievementDisplay/);
});

test('vestimenta guardada se aplica a perfil y chat con animación de atención', () => {
  assert.match(mascot, /ShopService\.instance\.watch\(\)/);
  assert.match(mascot, /hh_wardrobe_layout_v1_/);
  assert.match(mascot, /HealthyMascotIdle\(/);
  assert.match(chatbot, /Mr\. Healthy sigue tu mensaje/);
  assert.match(chatbot, /MrHealthyChatAvatar\(/);
  assert.match(chatAvatar, /HealthyMascotLive\(/);
  assert.match(chatAvatar, /Transform\.rotate\(/);
  assert.match(profile, /HealthyMascotLive\(/);
});

test('armario permite cifras exactas, y títulos bloqueados no se seleccionan', () => {
  const titles = read('lib/páginas/perfil/profile_titles.dart');
  assert.match(wardrobe, /wardrobe-edit-size-number/);
  assert.match(wardrobe, /wardrobe-edit-rotation-number/);
  assert.match(wardrobe, /double\.tryParse\(draft\.trim\(\)\)/);
  assert.match(wardrobe, /parsed < min \|\| parsed > max/);
  assert.match(wardrobe, /title\.available\(level, const <String>\{\}\)/);
  assert.match(wardrobe, /_safeLayout\(/);
  assert.match(titles, /festival_participant_2026/);
  assert.match(titles, /racha_7/);
});

test('sudadera mantiene rostro visible en armario, perfil y chat', () => {
  assert.match(outfit, /class HealthyHoodieOverlay/);
  assert.match(outfit, /ClipOval/);
  assert.match(outfit, /assets\\/mascot\\/healthy\\.png/);
  assert.match(outfit, /id == 'leaf_hoodie'/);
  assert.match(wardrobe, /HealthyHoodieOverlay\\(size: placement\\.size\\)/);
  assert.match(mascot, /HealthyHoodieOverlay\\(/);
  assert.match(wardrobe, /armario-compact-scroll/);
  assert.match(wardrobe, /armario-perfil-scroll/);
  assert.match(wardrobe, /_slotScroller/);
  assert.doesNotMatch(wardrobe, /height: 580/);
});

test('Mr Healthy muestra pensamiento animado y espera acotada', () => {
  assert.match(chatbot, /thinkingMs = \(1000 \+ response\.runes\.length \* 9\)\.clamp\(1100, 2400\)/);
  assert.match(chatbot, /_replyPending = true/);
  assert.match(chatbot, /HealthyTypingIndicator\(/);
});
