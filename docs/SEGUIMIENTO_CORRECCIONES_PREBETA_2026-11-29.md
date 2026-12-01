# Healthy Habit · Seguimiento continuo de correcciones prebéta

**Fecha:** 2026-11-29. **Proyecto:** roldanvalego602-stack/Healthy-Habit-v2. **Única rama:** `main`. **Carpeta local única:** `~/Documentos/Integradora/Healthy-Habit`.
**Instrucción permanente:** no crear ramas, worktrees, clones ni carpetas adicionales; conservar cambios locales de iconos y Flutter. No usar `git reset --hard`, `git clean` ni `git add .` a ciegas.

## Contexto operativo
- Firebase: `cloud-firestore-d8c61`, Firestore **base nombrada `default`**.
- Reglas restrictivas en producción: NO abrir escritura directa de economía, logros o hábitos.
- Auth y App Check validados; APK release requiere `flutter build apk --release --dart-define=HH_BETA_HABITS_CLIENT=true`. Firma release registrada; instalación debug no actualiza a release por firmas distintas.
- Seis Cloud Functions beta ya publicadas y funcionales para un UID autorizado; compras, equipamiento, hábitos, imágenes, estadísticas, sociales y recompensas confirmados por el propietario en su dispositivo.
- Inscripción automática mediante invitación, 20 plazas: cambios preparados en `main`, función `enrollBetaTester` **NO desplegada**, `HH_BETA_ENROLLMENT_ENABLED` **NO activada**. No distribuir el APK aún. El archivo `functions/.env.cloud-firestore-d8c61` es privado/ignorado; no registrar código o hash en Git.
- Previas 205 pruebas unitarias y 45 de integración completadas para el estado anterior; volver a validar en cada modificación. El propietario reportó pruebas locales de la inscripción correctas.

## Incidencias con capturas 2026-11-29
| ID | Prioridad | Reproducción y resultado observado | Resultado esperado | Estado |
| --- | --- | --- | --- | --- |
| HH-01 | P1 UX | Confirmaciones de registro, compra y equipamiento muy arriba / sobre contenido o elementos de navegación, estilos inconsistentes entre SnackBar y banner flotante; capturas 1, 2, 3, 4 | Avisos visibles en zona segura, estilo común, sin invadir FAB/teclado/barra, feedback coherente | Implementación inicial en main; prueba Android pendiente |
| HH-02 | P1 visual | Accesorios del armario (p.ej. sudadera ecológica) permiten equipar pero escala y anclajes cubren la cara o no se adaptan al cuerpo de Mr. Healthy; capturas 4, 5 | Anclajes y proporciones por tipo de prenda, previsualización y persistencia | Implementación inicial en main; verificación Android pendiente |
| HH-03 | P1 UX | Títulos: pestaña del armario solo muestra botón para abrir colección; poca visibilidad de selección y feedback sin previsualización efectiva; capturas 4, 5 | Catálogo seleccionable en la propia pestaña, estado activo/bloqueado y previsualización en perfil, confirmación | Pendiente |
| HH-04 | P1 funcional | El expositor comprado es imagen con tres medallas fijas; no puede seleccionar ni ordenar logros reales; captura 6 | Elegir 3 logros conseguidos, editar/guardar de forma segura, mostrar esos logros en expositor personal y perfil público; sustituir arte fijo | Picker y callable preparados; validación de perfil público pendiente |
| HH-05 | P0 funcional | Abandonar hábito histórico fuera del catálogo falla con `Bad state: Ese hábito no pertenece al catálogo oficial.`; captura 7 | Retirar del conjunto activo sin borrar historial ni recompensas, con autorización y operación idempotente del servidor | Callable y pruebas unitarias preparadas; despliegue y prueba real pendientes |
| HH-06 | P2 UX | Carga a pantalla blanca con spinner circular solitario; captura 2 | Pantalla de carga con marca Mr. Healthy, animación discreta y estados de error/tiempo razonable | Pendiente |

## Diagnóstico de código inicial
- HH-05: `lib/páginas/habitos/habit_action_service.dart` → `preview()` rechaza antes de consultar estado si `findCatalogHabit(habitId)==null`; pantalla `lib/páginas/habitos/habits_screen.dart` lo comunica como `Bad state`. No permitir que una eliminación cliente escriba /user_habits; backend debe hacer transacción idempotente, no borrar historial ni tocar XP/coins.
- HH-03: `lib/páginas/tienda/wardrobe_screen.dart` tiene pestaña `perfil_titulo` pero únicamente botón `_changeProfileTitle` a bottom sheet; selección servidor ya existe (`selectProfileTitleBeta`).
- HH-04: `lib/páginas/tienda/healthy_achievement_display.dart` dibuja iconos fijos; `lib/páginas/perfil/profile_screen.dart` pasa únicamente `earned`. El cambio de `profileShelf` no debe abrir un campo arbitrario de Firestore: utilizar allowlist y pruebas de permisos.
- HH-02: `wardrobe_screen.dart` permite edición de escala/posición; revisar capa de composición y los anclajes predeterminados antes de ajustar cada cosmético.
- HH-01: avisos dispersos `SnackBar`, `HealthyCelebration` y superposiciones; revisar safe area y tamaño del mensaje, no solo moverlo.
- HH-06: revisar carga de `habits_screen.dart`, `splash_screen.dart` y otras pantallas; evitar spinner infinito.

## Orden y criterios de aceptación
1. HH-05: impedir que hábitos heredados ocupen cupos imposibles de liberar; sin borrar documentos históricos o permitir manipulación de monedas/XP; pruebas de idempotencia y permisos.
2. HH-03 y HH-04: selección visual de títulos y logros reales, persistencia, exposición pública validada en servidor.
3. HH-02: ajustar accesorios y probar múltiples tamaños de pantalla.
4. HH-01 y HH-06: diseño unificado de avisos y carga, pruebas widget y Android.
5. Ejecutar `npm --prefix functions test`, pruebas de emulador para base `default`, `flutter analyze --no-fatal-infos lib`, `flutter test`, más prueba manual APK release firmado.
6. Documentar aquí por commit cada cambio: qué se hizo, qué se probó, bloqueos y siguiente acción. No desplegar funciones/reglas hasta pasar verificaciones y autorización explícita.

## Registro de progreso
- **2026-11-29**: recibido inventario de seis incidencias y siete capturas. Localizados módulos causantes y separado lo visual de los cambios que requieren transacción privilegiada. Documento creado en `main`. **Próximo paso**: implementar y verificar el retiro seguro de hábitos históricos y la interfaz de títulos; después expositor y pulido visual.

## Avance de implementación — 2026-11-29

**Cambios únicamente en `main`, aún no desplegados a producción:**

- **HH-05:** `functions/legacy_habit_cancellation.js`, `cancelLegacyHabitBeta` en `functions/index.js`, `habits_screen.dart`, pruebas unitarias. Cancelación server-only de un intento histórico (no borrado); preserva historiales y no modifica saldo/XP. Requiere inspeccionar compatibilidad con documentos históricos reales y test de emulador antes de desplegar.
- **HH-03:** `wardrobe_screen.dart`: títulos visibles y seleccionables en la pestaña, bloqueos, indicador de equipado, estado tras transacción y vista previa del título en escenario del perfil. Se conserva `selectProfileTitleBeta`.
- **HH-04:** `functions/achievement_shelf_transaction.js`, `setAchievementShelfBeta` en `functions/index.js`, `profile_screen.dart`, `healthy_achievement_display.dart`, tests. Hasta 3 ID de logros validados por datos almacenados en el servidor, únicamente cuando el usuario compró y equipó el expositor. Arte de iconos reales, espacios vacíos sin premios ficticios. **Pendiente importante:** vista para otros usuarios/perfil público y confirmar criterio de badges históricos no certificados; no introducir campos públicos sin actualizar reglas y pruebas.
- **HH-02:** `wardrobe_screen.dart`: limitación de posición, tamaño y giro de ranura torso; saneamiento de ajustes guardados para evitar capucha sobre el rostro. Pendiente prueba visual en OPPO y otros cosméticos.
- **HH-01:** `healthy_celebration.dart` introduce `HealthyNotice` compacto con color/icono, márgenes y textos acotados; integrado en Hábitos, Tienda y Armario. La terminología “push” del usuario se refiere principalmente a avisos in-app (SnackBar); no confundir con notificaciones Android remotas. Pendiente revisar todas las pantallas y safe areas.
- **HH-06:** nuevo indicador `lib/tema/healthy_loading.dart` con logo, pulso y barra de progreso; integración inicial en Hábitos, Perfil y Armario. Pendiente comprobar tiempos, mensaje de error y múltiples tamaños.
- CI: comprobar el resultado del último commit, no dar por válidos los pipelines cancelados por commits sucesivos.
- Configuración segura: **NO desplegar `cancelLegacyHabitBeta` ni `setAchievementShelfBeta` aún**. Los endpoints necesitan validación de reglas, emulador y la primera prueba en la cuenta autorizada.

**Próxima acción exacta:** `git pull --ff-only origin main` en la única carpeta local con cuidado de cambios no confirmados; ejecutar `npm --prefix functions test`, `flutter analyze --no-fatal-infos lib`, `flutter test` y pruebas del emulador. Corregir cualquier fallo antes de publicar Cloud Functions.

## Validación local confirmada — 2026-11-29, 21:55

- Carpeta única `~/Documentos/Integradora/Healthy-Habit`, rama `main`, sincronizada por `git fetch origin main` + `git merge --ff-only origin/main`. HEAD verificado `98810e1a`.
- `flutter analyze --no-fatal-infos lib`: **0 errores, 0 advertencias, 7 informes informativos** (`curly_braces_in_flow_control_structures`).
- `flutter test`: **607 tests aprobados**.
- `npm --prefix functions test`: **216 tests aprobados**; incluye nuevas pruebas de inscripción, cancelación histórica y selección de insignias.
- GitHub Actions del commit `98810e1a`: integración **success**; emulador estricto también pasó en ejecución anterior.
- Ningún cambio de backend de estas correcciones fue desplegado a Firebase real; la prueba del APK release con estos cambios aún pendiente.
- El equipo conserva modificaciones locales sin confirmar (iconos Android, `android/app/google-services.json`, archivos generados). Hay un PDF personal sin seguimiento en `android/app/`; **no añadirlo al repositorio**.
- **Revisión pendiente antes de desplegar `setAchievementShelfBeta`:** confrontar `shopInventory`, `shopEquipped.perfil_expositor` y métricas/insignias reales de `LogrosService` con el contrato del servidor. La implementación inicial calcula logros a partir de resúmenes y no sustituye una validación contra constancias auditables.
- **Revisión pendiente antes de desplegar `cancelLegacyHabitBeta`:** confrontar `status`, `lastAttemptId`, `latestAttemptId`, y documentos antiguos de `user_habits` con datos de ensayo; no aceptar cancelaciones arbitrarias de historial.
- **Próximo paso:** revisar contratos y corregir discrepancias mediante pruebas emuladas; después ejecutar prueba visual del APK release y obtener autorización expresa para desplegar únicamente las funciones nuevas.

## Revisión de contratos y pruebas adicionales (continuación)

- Se contrastó `lib/páginas/habitos/modelo/habit.dart` y `habits_screen.dart` con `functions/legacy_habit_cancellation.js`: las tarjetas activas proceden de `user_habits/{habitId}/attempts/{attemptId}` cuando `status = inProgress`. La transacción retira el intento, preserva sesiones y saldo. **Corrección:** si el documento histórico carece de ambos punteros actuales, no debe reescribir a ciegas `latestStatus`/`lastStatus`. Solo se sincroniza ese resumen si ambos punteros coinciden y ambos estados están activos. Se añadieron pruebas de punteros ausentes, intentos desactualizados e idempotencia. Commits `5f29cdba`, `c91929f6`.
- Expositor: `shopInventory` contiene ID `achievement_display` y `shopEquipped.perfil_expositor` debe ser `achievement_display`. El cálculo de las 12 medallas es consistente con `LogrosService.progreso`; para `primer_paso` se exige el documento persistido en `users/{uid}/achievements/primer_paso`. Se ajustó prueba para no aceptar progreso antiguo sin constancia; commit `0ba2e570`.
- La pantalla de carga utiliza un recurso existente declarado en `pubspec.yaml`: `assets/logo/logo.png`.
- **Aún sin cerrar:** previsualización pública del expositor. `firestore.beta.rules` actualmente solo admite una lista limitada de campos en `public_profiles/{uid}`. No se debe agregar `profileShelfAchievements` a ese documento público sin plan de privacidad, migración y pruebas negativas de reglas. La vista propia sí lee el campo privado del usuario.
- Las modificaciones permanecen exclusivamente en `main`, sin despliegues nuevos a producción. Comprobar los CI que correspondan al HEAD final antes de construir APK, y realizar ensayo seguro con documentos históricos auténticos.

- **Vista previa del expositor (commit `feaef0f5`):** el panel «Diseñar mi expositor» muestra en vivo las tres insignias conforme el usuario las selecciona; todavía necesita validación visual y endpoint `setAchievementShelfBeta` desplegado para persistir.
- **Estado del cierre:** pruebas automatizadas finales en ejecución tras los commits recientes. No se garantiza aptitud para distribuir hasta que CI y ensayo manual sean satisfactorios.

## Continuación postbeta — exposición pública segura de insignias (2026-11-29)

- **HH-04, cambios preparados en main, no desplegados:** la callable `setAchievementShelfBeta` ahora publica la selección verificada también en `public_profiles/{uid}/achievement_shelf/current` dentro de la misma transacción de Firestore que actualiza `users/{uid}.profileShelfAchievements`. El documento subordinado contiene únicamente `badgeIds` (máximo tres) y `updatedAt`, sin inventario, datos privados, correo ni progreso de hábitos.
- La sincronización de `HealthyPublicProfileService` mantiene su contrato actual y **no puede borrar la proyección del servidor**, pues actualiza solo el documento padre `public_profiles/{uid}`.
- `firestore.beta.rules`: lectura individual del expositor disponible solo para propietario, visibilidad `Todos`, o `Solo amigos` con dos amistades recíprocas. Se prohíbe listar, crear, actualizar o eliminar desde cualquier cliente. No se han cambiado reglas productivas ni se han desplegado reglas.
- `perfil_muestra.dart`: cuando el expositor está equipado, se consultan las insignias certificadas en lugar de las tres insignias inferidas por nivel, XP o racha. El resto de la tarjeta conserva su visualización preexistente. Se respeta el control actual de visibilidad del módulo.
- Tests agregados para la escritura transaccional doble y para lecturas permitidas/denegadas y prohibición de escritura por el cliente.
- Commits: `8210f5e6`, `6ab98e86`, `e320c51e`, `a4443385`, `ff7b297d`.
- **Sin comprobación local de Flutter ni del emulador en esta sesión**: ejecutar suites de tests/CI sobre el último HEAD, revisar en Android el perfil de otro usuario y la política de privacidad antes de cualquier despliegue.
- **Compatibilidad:** los usuarios con una selección privada anterior no mostrarán su expositor público hasta que vuelvan a guardar su selección usando la nueva callable; no se migra ni publica datos históricos automáticamente.
- **Requiere despliegue coordinado futuro:** reglas de lectura de `achievement_shelf` y callable actualizada antes de probar en cuenta autorizada. **No se autoriza publicar ni distribuir APK todavía.**

## Auditoría de continuidad — privacidad del expositor y backend

- Se verificó en `functions/index.js` que `setAchievementShelfBeta` y `cancelLegacyHabitBeta` exigen `enforceAppCheck: true` y `requireBetaHabitAccess(request)`.
- Se revisó el estado actual de `functions/legacy_habit_cancellation.js`: opera exclusivamente sobre `users/{uid}`, no modifica `habitCoins` ni `xp`, conserva la historia y registra recibo idempotente. La validación contra documentos auténticos sigue pendiente.
- Se ampliaron las pruebas `tools/firestore-tests/beta_rules.test.mjs` para negar lecturas tras perder reciprocidad de amistad, negar lecturas tras cambiar a «Solo yo» aun con amistad recíproca, permitir al propietario consultar su propio expositor e impedir que un tercero falsifique insignias. Commit `dc0a7300`.
- **Estado de ejecución:** este entorno tiene Node pero no Flutter ni acceso de red Git; las pruebas del emulador y Flutter aún no se han ejecutado contra el HEAD actualizado. No interpretar ausencia de checks GitHub como aprobación. Ejecutar las pruebas en la única carpeta local de trabajo antes de desplegar.
- **Despliegue:** sigue prohibido en esta fase; la app actual instalada continúa siendo la referencia de estabilidad, pendiente confirmación local.

## Validación recibida desde Linux Mint y corrección (2026-11-29)

- El propietario actualizó la carpeta única mediante `git fetch origin main` y `git merge --ff-only origin/main`, sin conflictos, hasta `e86671b8`.
- `flutter analyze --no-fatal-infos lib`: 0 errores, 0 warnings, 7 notas informativas de llaves en if.
- `flutter test`: **607/607 aprobadas**.
- `npm --prefix functions test`: **220/220 aprobadas**; incluye persistencia transaccional del expositor.
- `firebase emulators:exec --project demo-healthy-habit --config firebase.emulator.json --only firestore "node --test tools/firestore-tests/beta_rules.test.mjs"`: el emulador inició, pero el archivo de pruebas falló **antes de ejecutar casos** por `SyntaxError: missing ) after argument list` en línea 127 (`assertFails(getDoc(...))`).
- Corregido el paréntesis faltante en `tools/firestore-tests/beta_rules.test.mjs`; commit `daf4641b` en main. **Pendiente:** actualizar localmente y repetir exclusivamente el test del emulador. No afirmar que las reglas ya están aprobadas hasta conocer el resultado.
- Se conservaron intactas las modificaciones locales a recursos Android, `google-services.json`, archivos generados, `functions/.gitignore` y `pubspec.lock`. El PDF local no debe añadirse al repositorio. No desplegar a Firebase.

## Validación final del emulador recibida — 2026-11-29

- El propietario actualizó la única carpeta local mediante fast-forward hasta `1b2e0908` y ejecutó el emulador Firestore con proyecto aislado `demo-healthy-habit`.
- Resultado confirmado: **11/11 tests de reglas beta aprobados, 0 fallos, exit code 0**. La prueba específica de visibilidad e inmutabilidad del expositor aprobó.
- Sumado a las verificaciones del mismo ciclo: **607/607 Flutter**, **220/220 Functions**, **11/11 reglas Firestore** (838 pruebas individuales aprobadas). `flutter analyze --no-fatal-infos lib`: 7 observaciones informativas, sin errores ni advertencias.
- Los mensajes `PERMISSION_DENIED` del emulador corresponden a casos negativos deliberados y no representan fallos de la suite.
- **Alcance:** esto valida `firestore.beta.rules` en el entorno demo, no certifica que las reglas activas en producción sean idénticas; Firebase real no fue modificado.
- **Pendientes antes del despliegue:** confirmar reglas realmente activas en Firebase, construir/probar APK release en Android, verificar expositor entre cuentas con tres niveles de visibilidad y retiro de hábitos históricos con datos reales autorizados, y definir despliegue coordinado de reglas/funciones. Sin autorización expresa, mantener beta general cerrada y no desplegar.

## Compilación release local confirmada — 2026-11-29

- El propietario actualizó por fast-forward `main` desde `1b2e0908` hasta `81e28476`, sin conflictos reportados.
- Comando: `flutter build apk --release --dart-define=HH_BETA_HABITS_CLIENT=true`.
- Resultado: **assembleRelease satisfactorio** (469,2 s). Archivo local `build/app/outputs/flutter-apk/app-release.apk`, tamaño reportado **261,2 MB**. Optimización de fuente MaterialIcons informativa, no error.
- **No consta instalación ni prueba funcional Android todavía**, tampoco despliegue de las funciones o reglas beta pendientes. La compilación demuestra que se generó APK, no que los flujos de backend no desplegados ya funcionen.
- Próximas comprobaciones: instalación sin perder datos locales ni desinstalar por incompatibilidad de firmas, evaluación visual HH-01/02/03/04/06, verificación de privacy/perfiles y cancelación histórica solo después de autorizar despliegue coordinado.

## Correcciones visuales tras ensayo APK — capturas 2026-11-29

Observaciones aportadas en Android:
- **Armario/Perfil:** previsualización comprimida; marco y título se superponen y parte del contenido no es alcanzable con desplazamiento.
- **Perfil/Logros:** el expositor equipado convive con el estante anterior; el usuario requiere que lo sustituya.
- **Guardar selección:** respuesta `NOT_FOUND`. El APK contiene la llamada a `setAchievementShelfBeta` pero la función continúa **sin desplegar**; no abrir escritura cliente como solución.
- **Avisos flotantes:** las confirmaciones aparecen sobre tarjetas y controles y ocultan información.

Cambios preparados únicamente en `main`:
- `wardrobe_screen.dart`: modo Perfil en `SingleChildScrollView` vertical, escenario de altura explícita, banner, avatar, insignia de expositor y título dispuestos secuencialmente sin superposición; lista de títulos/cosméticos mantiene scroll propio. Mr. Healthy y OVNI conservan su composición anterior.
- `profile_screen.dart`: el expositor equipado reemplaza el bloque visual del estante predeterminado (logro siguiente + barra de progreso). Se conserva el acceso a todos los logros. Avisos de guardado del expositor usan `HealthyNotice`; `not-found` informa que el servicio remoto no está disponible en vez de mostrar el código bruto. **No se simula guardado ni se eluden permisos**.
- `healthy_celebration.dart`: los dos tipos de mensajes habituales usan `SnackBarBehavior.fixed` sin márgenes flotantes, para que Scaffold reserve espacio y no tapen las tarjetas; pendiente comprobar experiencia con bottom navigation, FAB y teclado.
- Commits: `8770320d`, `adc6feb9`, `19b1efa0`.
- **Sin ejecución local de Flutter desde este entorno**. Antes de dar estas correcciones por aprobadas: `flutter analyze --no-fatal-infos lib`, `flutter test`, compilar APK release y probar en el Android usado para las capturas. Las 838 pruebas previas NO cubren estos commits nuevos.
- No desplegar nuevas funciones/reglas sin consentimiento explícito y plan coordinado; la beta general continúa cerrada.

## Nueva revisión solicitada — Android continuaba mostrando la versión anterior

**Diagnóstico del registro aportado por el propietario:** se ejecutaron `git fetch`, `git merge --ff-only`, `flutter analyze` (7 infos) y `flutter test` (607 tests aprobados) y luego `adb install -r build/app/outputs/flutter-apk/app-release.apk`. **No hay un `flutter build apk --release` entre la actualización y la instalación**, por lo que el APK instalado era el previamente generado. Un `git pull` no recompila binarios ni los actualiza en Android.

Cambios preparados únicamente en `main`:
- `notifications_screen.dart` y `configuracion_screen.dart`: se retiran los botones «Enviar aviso de prueba» y «Probar aviso programado (+2 min)», además de la tarjeta instructiva de pruebas; siguen disponibles los ajustes y la reprogramación real de recordatorios.
- `wardrobe_screen.dart`: previsualización de Perfil con lienzo vertical amplio (580 px) y desplazamiento, banner y avatar separados, título y `HealthyAchievementDisplay` **reales debajo**, sin colocar las distinciones a los costados. La selección sigue siendo de hasta tres insignias.
- `registrar_habito_screen.dart`: mensajes ordinarios por `HealthyNotice` (SnackBar fijo), veredicto de asociación fotográfica y texto remoto más explícitos. Cuando la evidencia privada está desactivada, se permite **análisis exclusivamente local** de la foto; si se intenta registrar, el usuario debe consentir expresamente que se registre **sin adjuntarla** o cancelar. No hay degradación silenciosa, XP adicional ni falsa acreditación del cumplimiento.
- `healthy_local_vision_panel.dart`: identifica resultado visual compatible / sin coincidencia suficiente y recuerda explícitamente que eso no verifica una actividad real.
- `inicio.dart`: distingue `NOT_FOUND` del servicio de inscripción (backend no desplegado) de una cuenta realmente no autorizada; no indica falsamente «código incorrecto» cuando el servicio falta.
- `healthy_celebration.dart` sigue usando `SnackBarBehavior.fixed` para notificaciones comunes; esta modificación **solo será visible al instalar un APK recompilado con el HEAD nuevo**.
- Commits de esta etapa: `398a1955`, `31ca4a5c`, `2dc20f8`, `592aed71`, `c0f0e689`, `91aac246`, `ed3f83d9`, `e8e34bff`.

**Limitaciones y bloqueos reales:**
- `setAchievementShelfBeta` y el servicio `enrollBetaTester` no se encuentran desplegados; los cambios Flutter no pueden guardar la elección ni entregar plazas por sí solos.
- El código de invitación se compara con el hash privado `HH_BETA_INVITE_HASH` en un entorno ignorado; **el código en texto claro no está disponible en Git y no debe inventarse ni publicarse**.
- El APK previo tenía `HH_BETA_HABITS_CLIENT=true` pero **no** `HH_BETA_EVIDENCE_CLIENT=true` ni `HH_BETA_VISION_CLIENT=true`. Las funciones de evidencia, conservación y purga requieren su propio gate de seguridad y auditoría, por lo que no se activan arbitrariamente.
- **No hubo despliegues ni validación Flutter sobre estos commits en esta sesión.** Antes de aprobar: volver a ejecutar `flutter analyze --no-fatal-infos lib`, `flutter test`, `npm --prefix functions test` y el emulador; recompilar `flutter build apk --release --dart-define=HH_BETA_HABITS_CLIENT=true` y solo entonces reinstalar el APK **nuevo**. Respetar cambios locales; no añadir documentos privados al repositorio.

## Endurecimiento del armario y composición de prendas — revisión de captura

**Observación del propietario:** la sudadera ecológica aparece como una capucha negra sin rostro y el botón flotante de ayuda tapa parte de la tarjeta. Se solicitó mejorar tamaños, distribución y prevención de futuras roturas.

**Causa técnica verificada:** `leaf_hoodie` era un PNG dibujado delante de la imagen base, tanto por `HealthyMascotOutfit` como por las rutas de posiciones personalizadas. La capucha tiene una región opaca que oculta la cara; ajustar la escala por sí solo no evita el problema.

**Cambios en main (sin nuevas carpetas):**
- `healthy_mascot_outfit.dart`: componente `HealthyHoodieOverlay` con la sudadera y una ventana recortada de la **ilustración base** para recuperar ojos/rostro. Se emplean tamaños relativos y recorte en el propio widget; no se altera la imagen de origen ni se duplica inventario.
- `wardrobe_screen.dart`: la misma pieza compuesta se usa en accesorios con posición personalizada, incluidas prendas en edición. La vista del perfil usa altura intrínseca, sin 580 píxeles rígidos; dispositivos bajos o texto ampliado utilizan scroll de todo el Armario, pero los escenarios e inventarios conservan alturas legibles. Selector de ranuras con desplazamiento a la categoría elegida; se corrige el texto de límites para tamaños y giros de torso. Iconos de la barra de estado con contraste según tema. Ayuda accesible en el encabezado, **sin overlay sobre tarjetas**.
- `healthy_mascot_live.dart`: el Perfil y Chat utilizan la misma composición de sudadera, y los tamaños/posiciones de torso guardados anteriormente se acotan a rangos compatibles con Armario.
- `test/tienda/shop_assets_test.dart`: se añadieron tres pruebas de widgets para sudadera de tamaño normal/reducido y equipamiento por defecto.
- `tools/tests/demo_monetization_wardrobe_breathing.test.mjs`: prueba de contrato que exige la composición compartida y scroll adaptable.
- Todos los cambios se limitaron a `main`, sin escribir a Firebase ni tocar los archivos locales del usuario.

**Validaciones pendientes:** no se pudo ejecutar Flutter en este entorno. El propietario debe ejecutar `flutter analyze --no-fatal-infos lib`, `flutter test`, `node --test tools/tests/demo_monetization_wardrobe_breathing.test.mjs`, recompilar un APK nuevo y comprobar sudadera en Armario, Perfil y Chat, además de accesibilidad con fuente aumentada y pantalla angosta. No afirmar que la composición sea visualmente perfecta hasta ver el resultado en Android.

### Ajustes de cierre de interfaz

- La ayuda flotante del Armario se sustituyó por un botón de ayuda en el encabezado, para impedir que tape fichas del inventario; sigue abriendo la misma guía. Commit `428c8e34`.
- Indicaciones de edición de prendas corregidas para reflejar rango torso de **90–135** de tamaño y **−12° a 12°** de giro, en vez de instrucciones genéricas contradictorias. Commit `dbd8c239`.
- Selector de categorías con `ScrollController` (liberado en `dispose`) para que la ranura escogida no quede parcialmente cortada. El diseño dispone de alternativa con scroll cuando falta altura o aumenta la escala de texto.
- Barra de estado Android legible en tema claro/oscuro (commit `dc4ed63f`).
- Revisión de pruebas del contrato Node: se corrigieron escapes de expresiones regulares antes de ejecutarlas (`f445a01f`).
- Cuadrícula de inventario adaptada a fuentes grandes y nombres de hasta dos líneas (commit `f3a956b6`).
- **Ninguna prueba Android ejecutada en esta sesión**: validar visualmente la posición del rostro dentro de la sudadera con el dispositivo y ajustar proporciones si la imagen real produce un encuadre imperfecto. No marcar como aprobado el diseño hasta verlo. Conservadas las reglas y funciones Firebase sin cambios.

## Renovación visual y de experiencia solicitada — ciclo postbeta (2026-11-29)

**Alcance implementado únicamente en la rama `main`, sin desplegar Firebase ni tocar archivos locales:**

- **Análisis estático:** corrección de los once diagnósticos aportados por el propietario: llaves en `habits_screen.dart`, `healthy_interests_onboarding.dart`, `inicio.dart`, `profile_screen.dart`, `healthy_magic_guide.dart`. Se restauró la acción legítima «Sincronizar recordatorios» dentro de la pantalla de notificaciones para eliminar el warning `_reprogramar` sin volver a exponer botones de prueba.
- **Logros:** catálogo ampliado de **12 a 70 insignias únicas** (58 nuevas): cinco rarezas, metas distintas de hábitos, completados, racha, nivel y XP; 58 sellos visuales distintos asociados a las nuevas medallas. Se modificó el mapa `META` en `functions/achievement_shelf_transaction.js` para validar los mismos 70 IDs desde el servidor. Las selecciones del expositor siguen restringidas a tres insignias obtenidas. **No hay premios de monedas, artículos, compras o XP nuevos:** los sellos son únicamente decorativos y el primer paso conserva su recompensa heredada. La vitrina carga 12 medallas por lote y permite revelar el resto progresivamente.
- **Ambiente:** `HealthyAmbientBackdrop` dibuja 8 puntos + 3 hojas tenues usando un solo Canvas, sin recursos extra, desenfoques o intercepción de gestos; transición breve de 4.8 segundos y descanso después. Respeta `HealthyVisualEffects`, modo Lite, TickerMode y accesibilidad del sistema. Integrado detrás de Inicio, Ranking, Pase de temporada, Sudoku y Sopa de letras.
- **Avisos:** entrada sutil fade/desplazamiento para `HealthyNotice`; `SnackBarBehavior.fixed` y temas claro/oscuro para mensajes estándar del sistema. Migrados avisos de Notificaciones, Pase de temporada y confirmación beta a la función unificada. Esta pasada no sustituye arbitrariamente todas las llamadas históricas individuales a SnackBar; quedan bajo el tema Material global.
- **Ranking:** podio y posición propia con tarjetas de entrada y selección animadas sin cambiar puntuaciones.
- **Navegación:** iconos activos/restantes diferenciados en barra inferior, transición de escala/opacidad, `Semantics` y texto más legible. AppBars claro/oscuro con contraste y estilos unificados.
- **Pase de temporada:** encabezado mensual basado en la fecha, tarjetas de recompensa con escala y color animados, fondo sutil y Easter Egg del jardín secreto activado con siete toques. Continúa siendo **simulación académica**, sin cobros ni canjes reales.
- **Sudoku:** comentario por selección, acierto, error y borrado; vibración ligera, celda errónea resaltada, teclado 3×3 con botones amplios, aviso animado y secreto por resolución perfecta sin errores ni pistas. El progreso sigue exclusivamente local.
- **Sopa de letras:** selección por toques o arrastre, previsualización de la trayectoria, aciertos/errores señalizados con vibración y tarjetas animadas, secreto por completar sin pistas. El progreso sigue exclusivamente local.
- **Hábitos:** activación comienza con herramienta «Registro sencillo», opciones avanzadas expandibles y explicación de recompensas plegable. Registro con dos modos «Rápido» y «Guiado», nota y foto opcionales bajo sección expandible, resumen económico de beta en una sola tarjeta y estado de vinculación de foto. No se tocaron las operaciones transaccionales oficiales ni se concede bonificación por imagen.
- **Pruebas agregadas/ajustadas:** 70 IDs de cliente/servidor por test Node, tests Functions del catálogo/umbrales, test Flutter de 70 rarezas, y pruebas del fondo ambiental y Easter Egg del pase.
- **Inspección sin ejecución:** validación estructural de archivos Dart por balance de delimitadores, verificación de unicidad/paridad de **70/70 IDs** y análisis sintáctico básico de los tres archivos JS relevantes. **No se ejecutó Flutter, Node tests completos, Gradle ni Android en esta sesión.** No marcar el conjunto como validado hasta obtener resultados locales y comprobarlo visualmente.

**Puerta de aceptación antes de distribuir una nueva APK:** `flutter analyze --no-fatal-infos lib` (esperado sin diagnósticos), `flutter test`, `npm --prefix functions test`, `node --test tools/tests/demo_monetization_wardrobe_breathing.test.mjs`, pruebas de emuladores en reglas candidatas según el plan existente, `flutter build apk --release --dart-define=HH_BETA_HABITS_CLIENT=true` y prueba de navegación/hábitos/medallas/pase/ranking/Sudoku/Sopa en Android real. Un `git pull` + `adb install` del APK anterior **no incorpora modificaciones**. No hacer `git reset --hard`, limpiar cambios del propietario ni desplegar reglas/Functions sin autorización y auditoría de seguridad.

**Bloqueos independientes de estética:** expositores públicos y evidencias remotas requieren sus Functions, reglas y permisos verificados; el código de invitación sigue almacenado fuera del repositorio. El sistema no puede prometer ausencia de errores futuros, sino regresiones detectables por pruebas.

## Corrección de regresiones reportadas en Flutter (registro recibido 2026-11-29)

El propietario compiló el lote `8dd5502f` y encontró tres diagnósticos en `flutter analyze`:
- `inicio.dart:461`: uso de `HealthyVisualEffects` sin importar `healthy_visual_mode.dart`; añadida la importación.
- `ranking_screen.dart:248`: `_myPosition` utiliza `BuildContext` sin recibirlo; se añadió el argumento y se actualizó la invocación.
- `mental_word_search_screen.dart:163`: condición de punto fuera de límites sin llaves; ahora devuelve `null` en un bloque explícito.

La mayor parte de las cargas de tests Flutter fallaron como consecuencia de los dos errores de compilación anteriores. Además, se observaron cuatro incompatibilidades de pruebas con la UX renovada:
- Sudoku: el test tocaba botones fuera del área de 800×600 después de cambiar el teclado a 3×3; las dos pruebas ahora declaran `Size(420, 1120)`, esperan a que finalice el scroll y comprueban el resultado correcto o error sin guardar.
- `habit_add_sheet_test.dart`: se esperaba que el selector de herramientas y el sobre de recompensas se vieran desde el inicio, aunque la nueva UI los pliega por diseño. Las pruebas ahora verifican el plegado predeterminado, la apertura explícita y la confirmación del registro manual. Se agregó un test de acceso a herramientas avanzadas.

**Evidencia aportada por el propietario:** `npm --prefix functions test`: 221 aprobadas, 0 fallos; `node --test tools/tests/demo_monetization_wardrobe_breathing.test.mjs`: 8 aprobadas, 0 fallos. Estos resultados corresponden al commit previo, no validan los cambios Flutter nuevos.

**Estado:** correcciones guardadas exclusivamente en `main`; sin despliegues, ramas nuevas, carpetas del proyecto ni cambios de configuración Firebase. Git local contiene modificaciones previas (por ejemplo, `google-services.json`, iconos, archivos generados y `pubspec.lock`); no eliminarlas ni usar reset/clean. Pendiente `flutter analyze --no-fatal-infos lib`, tests Flutter focalizados y `flutter test` íntegro en el entorno local del propietario. No afirmar pruebas Flutter aprobadas antes de ver su salida.

## Confirmación del propietario y apertura de pruebas Android — 2026-11-29

- El propietario confirmó que, tras integrar las correcciones posteriores al commit `6b33d1f5`, **`flutter analyze --no-fatal-infos lib` y las pruebas Flutter solicitadas terminaron correctamente**. La confirmación incluye las pruebas focalizadas de Sudoku y ficha de activación y la suite completa ejecutadas siguiendo las instrucciones anteriores. No se adjuntó un registro terminal detallado de esta nueva ejecución; se consigna como **resultado reportado por el propietario**, no como ejecución independiente del asistente.
- En el ciclo anterior quedaron confirmadas **221/221 pruebas de Functions** y **8/8 pruebas Node**. Esas cifras pertenecen a la ejecución previa a las últimas correcciones Flutter.
- **Nueva puerta de calidad:** compilar `flutter build apk --release --dart-define=HH_BETA_HABITS_CLIENT=true` y después instalar el APK recién creado con `adb install -r`, preservando datos. Probar en Android el flujo Rápido/Guiado, Armario/mascota, navegación, avisos inferiores, ranking, vitrina de 70 logros, pase mensual, Sudoku y Sopa de letras con gestos, fondos y rendimiento en modo Lite.
- Las Functions y reglas beta remotas permanecen sin desplegar. Las pruebas visuales no implican habilitar nuevas operaciones de evidencia, expositor o invitación. Queda pendiente revisión controlada del despliegue y acceso a beta, separada de esta aceptación visual.
- Persisten cambios locales del propietario en archivos Android, Firebase, iconos y otros recursos; no resetear, limpiar ni sobrescribir.

## Mejora de experiencia e iconografía de niveles — 2026-11-30

**Objetivo:** unificar el sistema de los 20 niveles oficiales entre Inicio, Mi camino, Ranking, perfil privado y perfiles públicos, con iconos más claros, buena accesibilidad y progreso coherente. Solamente `main`; sin ramas ni carpetas nuevas; no se desplegó Firebase.

### Cambios de interfaz

- `levels_system.dart`: se conservaron **todos** los nombres, hitos de XP y Habit Coins existentes. Los 20 iconos se normalizaron a variantes Material redondeadas y distintas. `HealthyLevelMedallion` dibuja un símbolo central, borde del color del nivel, número legible y candado de niveles bloqueados. El modelo añade solo auxiliares de presentación: `prestigeName`, `xpEarnedThisLevel`, `xpNeededThisLevel`. Rango visual: Semilla (1–5), Cultivo (6–10), Guardián (11–15), Leyenda (16–20). No afecta títulos verificables ni transacciones económicas.
- `camino_niveles_screen.dart`: resumen con insignia del nivel, nombre y rango, XP consumidos del tramo/XP requeridos para el siguiente, barra accesible con progreso real y texto de recompensa sin reclamarla. Por defecto se ve un segmento cercano; los chips «Cerca de mí» / «Ver 20 niveles» permiten alternar. Se añadió ayuda desplazable con explicación de premios validados por servidor.
- `xp_journey_path.dart`: insignias visibles también en los niveles futuros (más candado); nodo actual destacado; tarjetas desplegables al tocar con detalle y estado real; retroalimentación háptica ligera. Se mantiene el pintor y la semántica de las 20 etapas, junto a modo Lite y movimiento reducido. La animación inicial queda acotada a 3,2 segundos.
- `inicio.dart` y `ranking_screen.dart`: se usa la misma insignia, con el rango visible en Inicio; la barra de progreso ofrece una fracción real del tramo.
- `profile_screen.dart`: se corrigió un problema funcional heredado: nombre del nivel fijado indebidamente a «Raíces fuertes» y cálculo por `xp % 1000`. Ahora se derivan nombre, rango, porcentaje y XP faltantes de `LevelSystem`, con respaldo `currentXp` y acceso a Mi camino; permanecen las preferencias de visibilidad `mostrarNivelPerfil`, `mostrarXp` y `modoDiscreto`.
- `perfil_muestra.dart`: nombre auténtico y medallón coherente a partir del nivel público disponible. No se consultan XP ni documentos privados de otra cuenta.

### Comprobaciones y límite de validación

- Inspección de los nueve archivos modificados, sin desbalances de delimitadores observados en el código; verificados 20 niveles ordenados, 20 símbolos distintos y los umbrales originales de XP (del 0 al 10500). **Esto NO equivale a ejecutar el compilador.**
- Nuevas pruebas `test/widget_test.dart`: rangos, XP por tramo, 20 niveles intactos, y estado de bloqueo de la insignia.
- Nueva prueba `test/xp_journey_path_test.dart`: vista cercana con seis nodos, interacción con la etapa actual y modo Lite.
- **Pendiente en el equipo del propietario:** `flutter analyze --no-fatal-infos lib`, `flutter test test/widget_test.dart`, `flutter test test/xp_journey_path_test.dart`, `flutter test`, compilación release y comprobación Android. Validar XP=0, XP=99, XP=100, XP=10500, vista cercana / completa, modo Lite, texto al 160 %, perfiles privado/público y privacidad. No afirmar que todo pase hasta recibir el log.
- Se preservan las modificaciones locales del usuario. Sin migración de esquemas, escrituras Firestore adicionales, nuevas recompensas cobrables, Cloud Functions, reglas ni despliegues. La beta permanece cerrada.

### Cierre de revisión de niveles

- Se añadió estado explícito de carga y fallo de Firestore en «Mi camino», evitando mostrar accidentalmente un saldo cero o XP de respaldo como si fueran valores confirmados durante la carga.
- La medalla numérica se dimensiona para ser legible también en su uso compacto del Ranking.
- La tarjeta pública de nivel respeta `settings.mostrarNivelPerfil == false` y `settings.modoDiscreto == true` cuando estos controles constan en el documento público; no se consulta XP privado de otras cuentas.
- La hoja informativa de niveles es desplazable para pantallas y tipografías grandes. Acceso desde el perfil propio mediante «Explorar mis niveles».
- La insignia interactiva permite descubrir etapas bloqueadas sin habilitar premios, monedas, XP ni selecciones no acreditadas.
- Sin validación en un SDK Flutter local de este entorno. Condición de cierre: ejecución exitosa de tests y QA Android antes de compilar/distribuir. Cambios guardados solo en main.

## Corrección de regresión al abrir detalles del camino de niveles — 2026-11-30

El propietario actualizó por fast-forward `main` desde `6b33d1f5` hasta `f3986dda` con modificaciones locales preservadas. Reportó:
- `flutter analyze --no-fatal-infos lib`: 1 warning `unused_local_variable` en `profile_screen.dart:130` (variable `level` heredada).
- `flutter test test/widget_test.dart`: **7/7 aprobadas**.
- `flutter test test/xp_journey_path_test.dart`: **4/5 aprobadas**, fallo en «vista cercana muestra el tramo relevante y permite detalles», `RenderAnimatedSize was mutated in its own performLayout implementation`.
- `flutter test`: **616 aprobadas / 1 fallida** por el mismo test de la expansión.
- Durante el ensayo **no se recompiló ni distribuyó APK**; no hubo despliegues Firebase. Las modificaciones locales (Android, `google-services.json`, iconos, `pubspec.lock`, archivos generados, PDF personal y lock del emulador) permanecen intactas.

**Causa y solución:** el árbol de `xp_journey_path.dart` combinaba `IntrinsicHeight`, usado para dibujar la línea vertical, con `AnimatedSize` al abrir un nodo. `RenderAnimatedSize` podía invalidar su propio layout cuando la tarjeta modificaba su altura dentro de esa fila. Se quitó exclusivamente la animación de tamaño del bloque desplegable; se mantiene el acordeón funcional y el efecto táctil del `InkWell`. Se eliminó `level` sin usar de `profile_screen.dart`.

**Regresión cubierta:** `test/xp_journey_path_test.dart` ahora comprueba abrir, cerrar y reabrir el detalle del nivel 10 sin excepción de layout. Commits: `cc8632c2`, `3b5c59ef`, `fc162a8a`.

**Estado:** correcciones guardadas en `main`, pero **pendientes de ejecución Flutter real** desde el dispositivo del propietario. Verificar primero `flutter test test/xp_journey_path_test.dart` y `flutter analyze --no-fatal-infos lib`, luego `flutter test` completo. No hacer `git reset --hard`, `git clean`, cambios Firebase ni compilar APK hasta confirmar tests.

## Compatibilidad multiplataforma, operación local y estabilidad visual (2026-11-30)

**Solicitudes recibidas:** funcionamiento sin conexión, mejor visibilidad del icono correspondiente al nivel/insignia, cierre inesperado al analizar fotografías y alternativas para iOS, web o escritorio.

### Implementado en main sin alterar servidores ni datos de usuario

1. **Caché y señales de sincronización:** indicador reutilizable `HealthyCachedDataNotice` que advierte cuando los datos llegan de caché Firestore, integrado en Inicio, Perfil, Mi camino y Hábitos; las escuchas de Inicio, Perfil y Mi camino incluyen actualizaciones de metadatos. En Android y Apple la caché persistente Firestore existe por defecto. **El estado en caché no certifica operaciones nuevas**; los registros oficiales, saldos, XP y premios requieren confirmación de Cloud Functions. Las operaciones beta pendientes continúan en su diario local idempotente original para recuperación manual, nunca como créditos ganados.
2. **Fotografías:** `prepareHabitEvidenceOffMain` prepara JPEG en un isolate (`compute`) tras comprobar que el archivo original no supera 12 MB; el selector reduce las imágenes a 640 px y deshabilita acciones duplicadas durante la preparación. Laboratorio usa el mismo flujo. `HealthyLocalVisionPanel` **no ejecuta ML Kit ni el modelo ONNX automáticamente** al seleccionar o cambiar foto; análisis general y especializado requieren pulsaciones separadas, con tiempo máximo y errores legibles. Se limita a un etiquetado ML Kit simultáneo, con cierre seguro del motor y borrado temporal. El clasificador nativo ONNX verifica dimensiones de la imagen *antes* de decodificar, usa un hilo CPU y captura agotamiento de memoria controlable. ML Kit se habilitó para Android/iOS, no para web/escritorio. Esto **mitiga** bloqueos/OOM, no certifica que la causa exacta del cierre en el dispositivo esté resuelta sin `adb logcat`.
3. **Iconografía de niveles:** medallones con icono específico más grande, bordes y contraste reforzados; títulos futuros más legibles. Se mantienen intactos los 20 niveles, los umbrales de XP y Habit Coins.
4. **Modalidad local y multiplataforma:** nuevo archivo dentro de `lib/páginas/` (no se crea carpeta) `healthy_offline_companion_screen.dart`, controlado por la bandera `HH_PLATFORM_COMPANION=true`. Al arrancar no se inicializa Firebase y se bloquea mezclar el modo local con beta o demo. Incluye cinco actividades del día persistidas solo en el dispositivo, Sudoku y Sopa de letras (progreso local) y galería de niveles informativa. **No se sincronizan datos, no hay autenticación ni economía oficial**; es una aplicación compañera funcional, no una migración completa de la beta. Android beta actual conserva las protecciones y arranque anteriores.
5. **iOS:** preparación de `ios/Podfile` ausente, aumento del target y framework a iOS 15.5, textos de permisos actualizados. El cliente beta iOS requiere además `HH_IOS_BETA_CLIENT=true` junto a la bandera beta, App Check de Apple App Attest/DeviceCheck y configuración de Firebase/iOS y firma en macOS; no se permite por defecto. La modalidad local iOS no usa Firebase. No se han añadido archivos privados de Firebase ni credenciales Apple al repositorio.
6. **Web:** manifest e identidad PWA actualizados, nuevo service worker con caché exclusiva de assets públicos estáticos del mismo origen y estrategia de red con respaldo en caché. No intercepta respuestas Firebase. Requiere abrir al menos una vez con internet, HTTPS/localhost y un navegador compatible; **la disponibilidad offline total de Flutter CanvasKit debe verificarse** tras compilar. No se habilita automáticamente caché persistente de Firestore web que podría conservar datos privados en un equipo compartido.
7. **Escritorio:** el modo local permite intentar builds Linux/Windows/macOS sin backend; plugins e instaladores deben validarse en los respectivos sistemas. Firebase Firestore nativo de escritorio no garantiza la misma caché offline que Android/iOS.

### Comandos de verificación, sin tocar archivos locales

```bash
git fetch origin main && git merge --ff-only origin/main
flutter analyze --no-fatal-infos lib
flutter test test/habit_evidence_image_preparer_test.dart
flutter test test/healthy_local_vision_stability_test.dart
flutter test test/healthy_offline_companion_test.dart
flutter test
flutter build apk --release --dart-define=HH_BETA_HABITS_CLIENT=true
adb install -r build/app/outputs/flutter-apk/app-release.apk
# Ejecutar modo independiente en Linux o navegador (sin Firebase):
flutter run -d linux --dart-define=HH_PLATFORM_COMPANION=true
flutter run -d chrome --dart-define=HH_PLATFORM_COMPANION=true
flutter build web --release --dart-define=HH_PLATFORM_COMPANION=true
# iOS (requiere macOS, Xcode, CocoaPods, firma del app):
flutter build ios --dart-define=HH_PLATFORM_COMPANION=true
```

Para diagnóstico de cierre nativo Android: reproducir con la versión nueva y después consultar `adb logcat -d -b crash -v time | tail -n 150`; redactar identificadores personales si aparecen.

**Estado de validación:** inspección de 17 archivos Dart modificados sin errores estructurales detectados, manifest JSON y service worker JS validados sintácticamente; **no se ha ejecutado SDK Flutter, Xcode, Gradle, builds de Linux ni pruebas reales en este entorno**. La promesa de funcionamiento en plataformas adicionales queda limitada al modo local y su compilación pendiente, no a toda la app beta. Firestore y Functions de producción sin despliegues, sin modificación de reglas, sin nuevas ramas ni reset de cambios locales. Conservar también el PDF privado local y el `google-services.json` del propietario fuera de cualquier commit.

## Afinación adicional: beta sin red, reconocimiento estable e iOS — 2026-11-30

El propietario volvió a precisar los requisitos: funcionar sin red, iconos de logros verdaderos bien visibles, evitar cierre de app al analizar fotos y **beta real para iOS**, además de modalidad web o escritorio. Se revisó código en `main` y se añadieron correcciones, conservando los límites de producción.

- **Logro en perfil:** con un expositor equipado, la tarjeta del «próximo logro» se ocultaba porque el widget se condicionaba a `!hasDisplay`. Ahora siempre se muestra el **icono exacto `next.icono`** de `LogrosService.siguiente`, nombre, rareza y avance `LogrosService.progreso/meta`, con icono grande de 42 px y fondo contrastado. El expositor y sus tres logros siguen visibles. Prueba nueva en `test/logros_rareza_test.dart` verifica que el siguiente logro mostrado es «Explorador saludable» y su símbolo `Icons.explore_rounded` cuando corresponde, no un icono genérico. Este cambio no concede logros ni modifica Firestore.
- **Sin conexión en beta:** `SplashScreen` limita a cinco segundos `FirebaseAuth.reload()`, conserva exclusivamente una sesión local previa válida en fallos de red/timeout y deja al servidor aplicar permisos al reconectar. En el registro beta, cuando una llamada falla, la interfaz consulta **el diario local ya existente** y solo si confirma una solicitud del mismo intento muestra «solicitud guardada, SIN confirmar». No atribuye XP/coins, no presenta foto como vinculada, no realiza reenvíos silenciosos y mantiene el recuperador manual en Hábitos. Si el diario local no existe o no puede leerse, no afirma que el registro se haya conservado. Sin datos previamente cacheados la pantalla requiere conexión.
- **Fotos:** Android `MainActivity.kt` expone el estado de presión de memoria real con `ActivityManager.MemoryInfo` (sin fotos ni datos privados). `HealthyFoodModelService.memoryWarning()` y `HealthyLocalVisionPanel` impiden comenzar ML Kit u ONNX si el dispositivo presenta poca memoria y ofrecen continuar con registro sin análisis. Se mantiene el análisis voluntario, el límite de foto, el procesamiento JPEG secundario y la separación ML Kit/ONNX implementados anteriormente. Esto mitiga cierres por OOM, pero **no constituye un diagnóstico definitivo sin reproducir con `adb logcat`**; la app puede ser terminada por el sistema operativo incluso sin excepción Dart.
- **Beta iOS:** la inicialización existente permite probar la beta protegida solo con flags `HH_BETA_HABITS_CLIENT=true` y `HH_IOS_BETA_CLIENT=true` y Apple App Check. Se incorporó en `ios/Runner/Info.plist` `GIDClientID` y el esquema URL de retorno **público** de Google Sign-In que corresponde al OAuth client ID de `DefaultFirebaseOptions.ios`, previamente ausentes. El bundle ID sigue siendo `com.example.healthyHabit`, igual que `firebase_options.dart`; iOS target 15.5, Podfile y permisos preparados del lote anterior. **No está certificada**: requiere un Mac, Xcode y CocoaPods, firma Apple, habilitar App Attest/DeviceCheck y registrar app correspondiente en Firebase App Check; comprobar correo, Google Sign-In, cámara, ML Kit y callables reales. No activar aplicación de App Check ni publicar antes de autorización y verificación. iOS no ofrece aún paridad de recordatorios Android.
- **Web/escritorio:** funcionan en diseño como **modalidad local independiente** `HH_PLATFORM_COMPANION=true`, sin sincronizar progresos oficiales y sin cuenta/XP/tienda beta. Para permitir beta online con identidad y economía real en web o desktop harían falta App Check web, autenticación/registro de dominios, reglas seguras y pruebas de plugins/sesión; no se habilitan con un simple flag en esta etapa.
- **Validez del lote:** revisión de delimitadores de seis archivos Dart recién editados sin avisos, contraste de URL scheme Apple y canal memoria Android por inspección. No se dispone de Flutter, Dart o Xcode en el entorno del asistente, por lo cual NO se han ejecutado pruebas de compilación ni se afirma la disponibilidad real de APK/IPA/PWA.

### Puertas de aceptación

```bash
cd ~/Documentos/Integradora/Healthy-Habit
git status --short
git fetch origin main
git merge --ff-only origin/main
flutter analyze --no-fatal-infos lib
flutter test test/logros_rareza_test.dart
flutter test test/healthy_local_vision_stability_test.dart
flutter test test/habit_evidence_image_preparer_test.dart
flutter test test/healthy_offline_companion_test.dart
flutter test
# Android beta existente (NO despliega Firebase):
flutter build apk --release --dart-define=HH_BETA_HABITS_CLIENT=true
# Flutter web modo local:
flutter build web --release --dart-define=HH_PLATFORM_COMPANION=true
# iOS solo en macOS, después de configurar Apple/Firebase:
flutter build ios --release --dart-define=HH_BETA_HABITS_CLIENT=true --dart-define=HH_IOS_BETA_CLIENT=true
```

Revisar en Android el caso exacto de cierre con foto; si se reproduce, recoger `adb logcat -d -b crash -v time` sin información sensible. No efectuar `git clean`/reset de modificaciones del propietario y no distribuir beta multiplataforma hasta confirmar compatibilidad y protección real.

## Regresión de pruebas de modalidad local — reporte 2026-11-30

El propietario actualizó `main` desde `73a5868f` hasta `9cebcaf9` mediante `git fetch` y `git merge --ff-only`. Reportó:

- `flutter analyze --no-fatal-infos lib`: **dos avisos informativos**, sin errores ni warnings: `healthy_local_vision_panel.dart:161` (condicional sin llaves) y `habit_evidence_image_preparer.dart:1` (`dart:typed_data` importado de forma redundante).
- `flutter test test/logros_rareza_test.dart`: **4/4 aprobados**.
- `flutter test test/healthy_local_vision_stability_test.dart`: **1/1 aprobado**.
- `flutter test`: **621 aprobados / 2 fallidos**, ambos en `test/healthy_offline_companion_test.dart`. En el primer caso, el contador local permaneció en cero tras marcar una actividad. En el segundo, `ensureVisible` lanzó `Bad state: No element` al buscar Sudoku fuera del tramo construido del `ListView`.

**Corrección de causa raíz (solo `main`):**
1. La pantalla utiliza `SharedPreferencesAsync`, mientras que la prueba configuraba `SharedPreferences.setMockInitialValues` — un simulador de la API antigua que no controla el almacenamiento asíncrono. Se añadió `shared_preferences_platform_interface: ^2.4.1` a `dev_dependencies` y se configura `SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty()` en cada prueba. No se cambia la persistencia real de la app.
2. La prueba de guardado también desmonta y vuelve a construir el widget y comprueba que la actividad marcada persista, no solamente que aparezca temporalmente en la interfaz.
3. La prueba de Sudoku utiliza `tester.scrollUntilVisible` sobre el `Scrollable` de la lista; `ensureVisible` exigía que la tarjeta ya existiera en el árbol aunque el `ListView` todavía no la hubiera construido.
4. Corregidos los dos avisos del analizador: llaves de seguridad en el guard de ML Kit especializado e import redundante de `dart:typed_data`.

**Pendiente:** ejecutar en el equipo del propietario `flutter pub get`, `flutter analyze --no-fatal-infos lib`, `flutter test test/healthy_offline_companion_test.dart` y `flutter test` completa. **No se han ejecutado estas pruebas nuevas desde el entorno remoto del asistente**; los resultados 621/2 pertenecen al commit anterior. No compilar ni instalar APK nuevo hasta verificar. Las pruebas Dart no sustituyen el control en Android o web del almacenamiento real y el análisis fotográfico.

Conservar intactos los cambios locales de configuración Firebase, iconos, `pubspec.lock`, complementos generados, PDFs y emulador. Sin nuevas ramas, carpetas de proyecto, acciones de despliegue ni modificaciones de producción Firebase.

## Regresión de modalidad local — Sudoku no estabiliza el test (2026-11-30)

**Evidencia del propietario:** tras integrar `main` hasta `12aa3fa8`, `flutter pub get` terminó correctamente y `flutter analyze --no-fatal-infos lib` informó **«No issues found»**. `flutter test test/healthy_offline_companion_test.dart` aprobó la primera prueba de persistencia pero falló la segunda, «Sudoku y niveles se ofrecen como actividades independientes», en `test/healthy_offline_companion_test.dart:58` con **`pumpAndSettle timed out`**. La suite total terminó **622 aprobados y 1 fallido**, el mismo test. Los avisos sobre paquetes con versiones nuevas son informativos, no errores de resolución.

**Diagnóstico de código:** `HealthyOfflineCompanionScreen` utiliza `SharedPreferencesAsync`, mientras que `MentalSudokuScreen`, `MentalWordSearchScreen` y `MentalProgressService` todavía consultan la API clásica `SharedPreferences.getInstance()`. El test solo inicializaba el mock asíncrono. Al navegar a Sudoku podía quedarse en `CircularProgressIndicator`, que programa fotogramas y evita que `pumpAndSettle` termine. Este es el motivo probable a confirmar con la nueva ejecución; el stack de Flutter demuestra el timeout, pero no registra por sí solo el resultado concreto de la llamada a SharedPreferences.

**Cambios correctivos solamente en `main`:**
- `test/healthy_offline_companion_test.dart`: simular ambas API de preferencias: `SharedPreferences.setMockInitialValues({})` para Sudoku/Sopa y `InMemorySharedPreferencesAsync.empty()` para el diario local. Verificar que los juegos abren realmente, que se renderiza su tablero y que desaparece el indicador de carga. Agregar tercera prueba para Sopa de letras.
- `lib/páginas/mente/mental_sudoku_screen.dart` y `mental_word_search_screen.dart`: el error al leer las preferencias locales ya no deja un indicador animado indefinidamente. Cada juego muestra un error claro con botón «Reintentar», sin fingir que se guardó un progreso ni premiar al usuario.
- Inspección de balance de delimitadores en los tres archivos Dart modificados: sin problemas detectados. **Flutter no se ha ejecutado desde este entorno**, por lo que la aprobación del lote requiere resultados nuevos del propietario.

**Validación requerida:**
```bash
git fetch origin main
git merge --ff-only origin/main
flutter analyze --no-fatal-infos lib
flutter test test/healthy_offline_companion_test.dart
flutter test
```
No compilar ni distribuir APK hasta el resultado completo. Las modificaciones locales del propietario, configuraciones Firebase, iconos, documentos privados y locks deben permanecer intactas. No crear ramas adicionales ni desplegar Firebase.

## Siguiente etapa: validación web y Linux, cliente compañero aislado — 2026-11-30

Tras la corrección de `SharedPreferencesAsync` y el timeout de Sudoku, el propietario confirmó que **las pruebas están en orden** y autorizó continuar con la compatibilidad de plataformas. Solo se realizaron cambios en `main`.

### Correcciones preventivas y pruebas

- El reconocedor de fotografías compartido importaba directamente `dart:io`. Se aisló el almacenamiento temporal del JPEG en `healthy_local_image_file_io.dart`, con la implementación `healthy_local_image_file_stub.dart` para navegadores, seleccionada con `if (dart.library.io)`. De esta forma el código compartido no necesita acceso directo a `dart:io`. En Android e iOS el etiquetado continúa usando un archivo temporal local que se elimina al finalizar, incluso si ML Kit devuelve error; no se cambia el contenido o los requisitos de la fotografía.
- Se añadió `tools/tests/companion_platform_contract.test.mjs`: verificaciones de que el cliente `HH_PLATFORM_COMPANION` arranca antes de Firebase, está aislado de escrituras monetarias y de XP, la visión web utiliza un stub seguro, y el service worker solo admite peticiones GET del mismo origen para recursos estáticos. Son pruebas de contrato sobre código, **no sustituyen un build**.
- Inspección manual de seis invariantes del contrato: **6/6 conformes** en `main`; la ejecución real del test Node y las compilaciones Flutter siguen pendientes en el equipo del propietario.

### Secuencia de aceptación

```bash
cd ~/Documentos/Integradora/Healthy-Habit
git status --short
git fetch origin main
git merge --ff-only origin/main
flutter pub get
flutter analyze --no-fatal-infos lib
flutter test
node --test tools/tests/companion_platform_contract.test.mjs
flutter doctor -v
flutter build web --release --dart-define=HH_PLATFORM_COMPANION=true
flutter build linux --release --dart-define=HH_PLATFORM_COMPANION=true
```

**QA web:** abrir `flutter run -d chrome --dart-define=HH_PLATFORM_COMPANION=true`, marcar una actividad, abrir Sudoku y Sopa de letras, volver y comprobar persistencia tras recarga; en un despliegue HTTPS real comprobar la instalación y la disponibilidad del shell *tras cargar los recursos con internet*, desactivar conexión y repetir. No afirmar offline web completo antes de pasar esta prueba. Para servir `build/web` localmente con caché PWA, usar un servidor HTTP en localhost, nunca abrir el archivo `index.html` con `file://`.

**QA Linux:** `flutter run -d linux --dart-define=HH_PLATFORM_COMPANION=true`, comprobar los cinco hábitos y el funcionamiento de los juegos sin sesión de Firebase; luego cortar red y reiniciar. Si falla la compilación, obtener el log completo y revisar `flutter doctor -v`; no asumir que es un defecto del motor de hábitos sin ese diagnóstico.

**Alcance:** Android sigue usando su beta protegida con flags existentes; web y escritorio solo tienen cliente local sin sincronizar XP, moneda ni cuenta. iOS beta real necesita Apple, Firebase y validación de App Check en Mac, independiente de los builds Linux/web. Las reglas y Functions de producción no se tocaron, no hubo deploy ni alteraciones de la base de datos `default`. Respetar los archivos locales modificados del propietario y nunca hacer `git reset --hard` ni `git clean`.

## Linux Mint 21.3: corrección de instalación involuntaria a /usr/local (2026-11-30)

El propietario ejecutó `flutter doctor -v` y `flutter build linux --release --dart-define=HH_PLATFORM_COMPANION=true`. Primero, CMake no podía enlazar un ejecutable C++ por ausencia de `-lstdc++`. Tras instalar `libstdc++-12-dev` con apt, **ese error desapareció**; la compilación avanzó hasta la instalación y falló con `file INSTALL cannot copy file ... to "/usr/local/healthy_habit": Permission denied`.

**Causa de proyecto:** `linux/CMakeLists.txt` configuraba `CMAKE_INSTALL_PREFIX` como `${PROJECT_BINARY_DIR}/bundle` únicamente si `CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT` estaba activo. Cuando CMake tenía un valor cacheado de `/usr/local`, el condicional no cambiaba la ruta y Flutter intentaba escribir fuera del proyecto. Se reemplazó el bloque condicional por `set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "Local Flutter Linux application bundle" FORCE)`, conservando todas las rutas de archivos relativos al bundle y evitando requerir `sudo`. Prueba de regresión en `tools/tests/companion_platform_contract.test.mjs` verifica la ruta forzada y la ausencia del condicional.

**Resultado de revisión estática del código:** 5/5 comprobaciones básicas de ruta conformes; no se dispone aquí de Flutter/CMake para ejecutar una compilación Linux real. La actualización de `linux/CMakeLists.txt` debe forzar la regeneración CMake al reconstruir; no se debe borrar la carpeta `build`, usar `sudo flutter` ni modificar permisos de `/usr/local`.

**Validar:**
```bash
git fetch origin main && git merge --ff-only origin/main
node --test tools/tests/companion_platform_contract.test.mjs
flutter build linux --release --dart-define=HH_PLATFORM_COMPANION=true
ls -l build/linux/x64/release/bundle/healthy_habit
```
Si el fallo persiste, recopilar el fragmento exacto del registro nuevo, inspeccionar solo la variable del prefijo de CMake (sin destruir la caché de usuario) y el archivo `build/linux/x64/release/CMakeCache.txt`. El diagnóstico Flutter de canal `[user-branch]` y ausencia de Android SDK cmdline-tools no es la causa del error de instalación Linux; tratarlo por separado más adelante.

## Cierre funcional solicitado: herramientas fijas, retos mentales, agua, Inicio e imágenes (2026-11-30)

Se implementaron en `main` los cinco pendientes señalados por el propietario. **No se han ejecutado Flutter, Gradle, simuladores ni pruebas Node/Functions reales desde este entorno.** Por tanto el cierre está sujeto a validación de compilación y comportamiento en el equipo del propietario. No se han desplegado reglas ni Functions.

**1. Sudadera:** `leaf_hoodie` se añadió al catálogo de retirados en Flutter (`shop_service.dart`) y Functions (`shop_daily_rotation.js`). Se oculta en tienda, armario, perfil, chat y mascota incluso si figura equipada previamente. **Inventario histórico, precio de catálogo y recibos de compras permanecen intactos**; no se conceden devoluciones ni se altera el saldo. Ajustados tests del armario y transacciones.

**2. Fotos:** `HealthyLocalVisionPanel` ahora muestra inicialmente un veredicto compacto de compatibilidad por categoría del hábito, con un botón para detalles técnicos. En el registro se elimina la posibilidad de seleccionar manualmente otra categoría visual como si verificara el hábito; el laboratorio libre conserva esa opción. Las etiquetas, puntuaciones y modelos se agrupan bajo detalle expandible. **El resultado visual nunca demuestra que se comió/bebió o cumplió una actividad**; las pruebas basadas en la imagen no deben acreditarse como verificadas automáticamente. Mantener consentimiento de procesamiento remoto y flujos de error ya existentes.

**3. Mental:** ampliación de catálogo local/servidor de 36 a **38 hábitos** con `ment_001` Sudoku diario y `ment_002` Sopa de letras diaria. El reto fijo por hábito es obligatorio en el formulario y el botón de guardar solo se habilita tras `MentalProgressService.progress` indicando solución completada ese día. Se guarda un indicador de registro por usuario/hábito/fecha **únicamente tras confirmación de Functions**. El cliente vuelve a consultar al cambiar de día, con temporizador a la siguiente medianoche civil local (00:00). La transacción oficial existente limita `registrationsPerPeriod=1` dentro de `registration_periods`, con timezone persistente en el intento y operación idempotente, evitando crédito repetido. `parseOfficialRegistration` exige una declaración `counter=1/1 sesion` para esos dos IDs. **Limitación de seguridad:** el backend no puede garantizar que se resolvió el Sudoku/Sopa solo con esa declaración; un cliente manipulado puede falsificarla. A futuro sería necesario un validador de partida del servidor o prueba de solución reproducible por backend, que esta entrega NO implementa. Se mantiene el bloqueo del servidor para XP/monedas y ninguna premisa falsa de prueba irrefutable. Backend `functions/official_habit_catalog.js` **aún no desplegado**, por lo que los hábitos nuevos NO deben anunciarse disponibles en beta de producción hasta completar QA, aprobación y despliegue posterior.

**4. Herramientas fijas y agua:** `HabitDefaultToolPolicy.forId` determina automáticamente herramientas para 38 hábitos; hidratación utiliza medidor `ml`, energía temporizador o contador, respiración guiada, bienestar/alimentación restante declarado. Se retiraron los selectores tanto de la ficha de activación como del registro, y se ignoran ajustes históricos de herramienta. `WaterGlassFill` tiene una animación de 650 ms con forma de vaso y porcentaje visible, tomando del contador de mililitros controlado con +100/+250/+500 y corrección −100. No puede modificar la meta, XP o premios del backend.

**5. Inicio:** `HomeSectionPreferences` persiste por usuario y dispositivo qué tarjetas mostrar (10 opciones) con predeterminados compactos; botón de controles en encabezado, «Personalizar Inicio». No desaparecen funciones del menú ni se alteran autorizaciones Firestore; solo visibilidad local.

**Pruebas nuevas/adaptadas:** `test/habit_default_tool_policy_test.dart`, `test/mental_habit_policy_test.dart`, `test/home_section_preferences_test.dart`, `test/water_glass_fill_test.dart`, `test/habit_add_sheet_test.dart`, `test/habit_interaction_navigation_test.dart`, `test/tienda/shop_assets_test.dart`. JS: `functions/tests/official_habit_catalog.test.js`, `functions/tests/habit_activation_transaction.test.js`, `functions/tests/official_habit_reward_policy.test.js`, `functions/tests/habit_cancellation_transaction.test.js`, `functions/tests/habit_registration_transaction.test.js`, `functions/tests/habit_registration.integration.js`, `functions/tests/shop_purchase_transaction.test.js`, `tools/tests/demo_monetization_wardrobe_breathing.test.mjs`.

**Validación prioritaria (NO despliega Firebase ni borra modificaciones locales):**
```bash
cd ~/Documentos/Integradora/Healthy-Habit
git status --short
git fetch origin main
git merge --ff-only origin/main
flutter pub get
flutter analyze --no-fatal-infos lib
flutter test test/habit_add_sheet_test.dart
flutter test test/habit_default_tool_policy_test.dart
flutter test test/mental_habit_policy_test.dart
flutter test test/home_section_preferences_test.dart
flutter test test/water_glass_fill_test.dart
flutter test test/habit_interaction_navigation_test.dart
flutter test test/tienda/shop_assets_test.dart
flutter test
node --test tools/tests/demo_monetization_wardrobe_breathing.test.mjs
cd functions
npm test
npm run test:integration
```
El test de integración requiere emulador/credenciales configurados; si falla por falta de entorno, distinguirlo de falla de lógica. No usar `git reset --hard`, `git clean`, `sudo flutter`, ni modificar archivos personales. El catálogo 38 y las reglas de tienda del servidor requieren revisión de despliegue después de las pruebas; no exponer nuevos IDs sin backend actualizado.
