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
| HH-01 | P1 UX | Confirmaciones de registro, compra y equipamiento muy arriba / sobre contenido o elementos de navegación, estilos inconsistentes entre SnackBar y banner flotante; capturas 1, 2, 3, 4 | Avisos visibles en zona segura, estilo común, sin invadir FAB/teclado/barra, feedback coherente | Pendiente de corrección integral |
| HH-02 | P1 visual | Accesorios del armario (p.ej. sudadera ecológica) permiten equipar pero escala y anclajes cubren la cara o no se adaptan al cuerpo de Mr. Healthy; capturas 4, 5 | Anclajes y proporciones por tipo de prenda, previsualización y persistencia | Pendiente |
| HH-03 | P1 UX | Títulos: pestaña del armario solo muestra botón para abrir colección; poca visibilidad de selección y feedback sin previsualización efectiva; capturas 4, 5 | Catálogo seleccionable en la propia pestaña, estado activo/bloqueado y previsualización en perfil, confirmación | Pendiente |
| HH-04 | P1 funcional | El expositor comprado es imagen con tres medallas fijas; no puede seleccionar ni ordenar logros reales; captura 6 | Elegir 3 logros conseguidos, editar/guardar de forma segura, mostrar esos logros en expositor personal y perfil público; sustituir arte fijo | Pendiente, requiere contrato de seguridad server |
| HH-05 | P0 funcional | Abandonar hábito histórico fuera del catálogo falla con `Bad state: Ese hábito no pertenece al catálogo oficial.`; captura 7 | Retirar del conjunto activo sin borrar historial ni recompensas, con autorización y operación idempotente del servidor | Pendiente, requiere transacción server especial y pruebas negativas |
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
