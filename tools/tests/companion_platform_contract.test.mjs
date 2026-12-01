import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';

const read = (path) => readFileSync(path, 'utf8');
const entrypoint = read('lib/main.dart');
const companion = read('lib/páginas/healthy_offline_companion_screen.dart');
const vision = read('lib/servicios/healthy_local_image_recognition.dart');
const visionStub = read('lib/servicios/healthy_local_image_file_stub.dart');
const visionIo = read('lib/servicios/healthy_local_image_file_io.dart');
const worker = read('web/healthy_companion_sw.js');
const linuxCmake = read('linux/CMakeLists.txt');

test('modo compañero arranca antes de Firebase y no permite beta mezclada', () => {
  const start = entrypoint.indexOf('if (localCompanion) {');
  const firebase = entrypoint.indexOf('await Firebase.initializeApp(');
  assert.ok(start > 0);
  assert.ok(firebase > start);
  const block = entrypoint.slice(start, firebase);
  assert.match(block, /BetaHabitGateway\.enabled/);
  assert.match(block, /ShopDemoBootstrap\.enabled/);
  assert.match(block, /runApp\(const HealthyOfflineCompanionApp\(\)\)/);
  assert.match(block, /return;/);
  assert.doesNotMatch(block, /FirebaseAuth\.instance|FirebaseFirestore\.instance/);
});

test('diario local no introduce créditos ni escrituras remotas', () => {
  assert.match(companion, /SharedPreferencesAsync\(\)\.getStringList/);
  assert.match(companion, /SharedPreferencesAsync\(\)\.setStringList/);
  assert.match(companion, /MentalSudokuScreen\(\)/);
  assert.match(companion, /MentalWordSearchScreen\(\)/);
  assert.doesNotMatch(companion, /import 'package:firebase_/);
  assert.doesNotMatch(companion, /FirebaseFunctions\.instance|\.runTransaction\(/);
});

test('Dart web no recibe un acceso directo a dart:io desde el reconocimiento', () => {
  assert.doesNotMatch(vision, /import 'dart:io'/);
  assert.match(vision, /if \(dart\.library\.io\) 'healthy_local_image_file_io\.dart'/);
  assert.match(visionStub, /UnsupportedError\(/);
  assert.match(visionIo, /import 'dart:io'/);
  assert.match(visionIo, /Directory\.systemTemp\.createTemp/);
  assert.match(visionIo, /await parent\.delete\(recursive: true\)/);
  assert.match(visionIo, /name\.startsWith\('healthy_vision_'\)/);
});

test('service worker solo utiliza recursos estáticos del mismo origen', () => {
  assert.match(worker, /request\.method !== 'GET'/);
  assert.match(worker, /url\.origin !== self\.location\.origin/);
  assert.match(worker, /!isStaticResource\(url\)/);
  assert.match(worker, /cache\.put\(request, copy\)/);
  assert.doesNotMatch(worker, /firestore\.googleapis\.com|identitytoolkit\.googleapis\.com/);
});

test('Linux empaqueta dentro de build, nunca en /usr/local', () => {
  assert.match(linuxCmake, /set\(BUILD_BUNDLE_DIR "\$\{PROJECT_BINARY_DIR\}\/bundle"\)/);
  assert.match(linuxCmake,
    /set\(CMAKE_INSTALL_PREFIX "\$\{BUILD_BUNDLE_DIR\}" CACHE PATH/);
  assert.doesNotMatch(linuxCmake, /if\(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT\)/);
  assert.match(linuxCmake,
    /install\(TARGETS \$\{BINARY_NAME\} RUNTIME DESTINATION "\$\{CMAKE_INSTALL_PREFIX\}"/);
});
