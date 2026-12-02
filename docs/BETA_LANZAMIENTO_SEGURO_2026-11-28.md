# Healthy Habit · Preparación de beta cerrada y sustitución segura de Firebase

**Corte:** 28 de noviembre de 2026 (revisión de código).  
**Rama de trabajo:** `main`; todos los cambios se registran mediante commits en español.  
**Proyecto objetivo:** `cloud-firestore-d8c61`.  
**Base Firestore utilizada por Flutter y Functions:** la base **nombrada** `default`, que NO es la base especial `(default)`.  
**Distribución acordada:** beta Android cerrada para **15–20 participantes mediante APK firmado descargado a través de un código QR**, sin publicar la app en Google Play ni otras tiendas. El QR abre un enlace de descarga; no instala automáticamente ni concede permisos.

**Decisión:** NO ejecutar despliegues a producción hasta completar los pasos de aceptación de este documento. Los archivos preparados **no cambian las reglas activas** de Firebase Console.

## 1. Vulnerabilidad confirmada de las reglas actuales

Las reglas activas que proporcionó el propietario autorizan cualquier lectura y escritura por cualquier usuario con sesión iniciada mediante `match /{document=**}`. En Firebase, las reglas coincidentes se combinan por OR: una regla amplia deja sin efecto la restricción de otra ruta. Bajo esas reglas es posible falsificar XP, monedas, inventarios, registros, desafíos y datos de otras cuentas. Los datos emitidos durante ese período **no se convierten en confiables** por el mero hecho de cerrar las reglas.

**No debe mantenerse ni redeplegarse el permiso universal**. Reemplazarlo solo al final de una revisión sin probar el cliente tampoco es seguro, porque deshabilitaría sus escrituras económicas heredadas.

## 2. Archivos preparados en main

| Archivo | Función |
|---|---|
| `firestore.beta.rules` | Firestore: dueño lee perfil, ajustes validados y chat; el cliente NO escribe XP, monedas, rachas, intentos, inventario, logros, premios o constancias. Privacidad social por UID. |
| `storage.beta.rules` | Foto de perfil JPEG propia; evidencia de hábitos solo mediante Functions y reglas de Storage sin acceso directo. |
| `firebase.beta.emulator.json` | Emulador Auth, Firestore, Functions y Storage en proyecto aislado `demo-healthy-habit`, base nombrada `default`. |
| `firebase.beta.json` | Configuración separada para despliegue futuro **sólo tras autorización** y revisión de base/ambientes. |
| `functions/profile_title_transaction.js` | Títulos equipados por transacción de servidor y constancias oficiales en caso de insignias. |
| `tools/firestore-tests/beta_rules.test.mjs` | Casos negativos de escalación de permisos y casos positivos de perfiles y chats. |
| `.github/workflows/beta_security_emulator.yml` | Gate de emuladores en CI: reglas, cliente real simulado, Storage y catálogo de tienda. |
| `android/app/build.gradle.kts` y `android/key.properties.example` | Firma de release privada y rechazo de builds de distribución firmados con llave debug. |

Los flujos condicionados de beta `activateOfficialHabitBeta`, `cancelOfficialHabitBeta`, `registerOfficialHabitBeta`, `purchaseOfficialShopBeta`, `changeShopAppearanceBeta` y `claimVerifiedChallengeBeta` ya existían en el proyecto; se reutilizan, no se les conceden permisos globales. Se añadió `selectProfileTitleBeta` y la integración de foto de perfil elimina accesorios mediante Functions.

El cliente beta se activa **únicamente** con `--dart-define=HH_BETA_HABITS_CLIENT=true`, que habilita App Check. En release se rechaza el cliente antiguo sin esa bandera. El servidor tiene las comprobaciones independientes `HH_BETA_HABITS_ENABLED=true`, `HH_BETA_RULES_VERIFIED=true`, `HH_BETA_TEST_UIDS`, usuario autenticado y App Check. No declarar esas variables verdaderas hasta comprobar su significado con evidencia real.

### Economía y funcionalidades

- **Hábitos:** 38 identificadores del catálogo oficial, activación, registro y cancelación por transacciones idempotentes de servidor. En beta no escribir progreso desde Flutter.
- **Tienda:** compra y equipamiento por Functions, y fecha comercial obligatoria para ofertas de beta; nunca se aceptan importes del cliente. Una operación antigua procesada se recupera con el mismo `operationId`.
- **Títulos:** premios por nivel basados en el nivel del servidor. Los títulos especiales requieren constancia independiente de `system/title_attestations`. Sin emisor de constancias, permanecen bloqueados.
- **Desafíos:** se permite la simulación sin cobro, pero el pago verificado NO se habilita sin un emisor fiable de `system/challenge_attestations`. Se prohíbe confiar en documentos históricos con `progressVerified: true`.
- **Racha y recompensas:** la repetición de registros y la manipulación de fechas nunca deben incrementar premios. La reclamación diaria demo no es una función pública de beta.
- **Fotos de evidencia:** cliente desactivado por defecto; su activación exige cuota, consentimiento, Storage privado, `HH_BETA_EVIDENCE_ENABLED=true` y `HH_BETA_EVIDENCE_CLEANUP_ENABLED=true` con purga programada efectivamente comprobada. Una foto compatible no acredita consumo ni XP adicional.
- **Perfil, amigos, ranking, chat:** lectura pública de campos publicados, sin acceso a documentos privados de otros usuarios. La proyección pública de XP, racha, título y cosméticos tiene que corresponder al documento privado; publicar un perfil NO crea progresos oficiales.

## 3. Comprobaciones automáticas reproducibles

Desde un clon actualizado de `main`:

```bash
git fetch origin main
git pull --ff-only origin main
flutter pub get
flutter analyze --no-fatal-infos lib
flutter test
npm ci --prefix functions
npm --prefix functions test
npm install --prefix tools/firestore-tests --ignore-scripts
npx --yes firebase-tools@15.34.1 emulators:exec \
  --config firebase.beta.emulator.json \
  --only auth,firestore,functions,storage \
  --project demo-healthy-habit \
  "npm --prefix tools/firestore-tests run test:beta && npm --prefix tools/firestore-tests run test:cliente-integral && npm --prefix tools/firestore-tests run test:evidencias-storage && node --test functions/tests-emulator/shop_catalog.integration.js"
```

**El emulador es obligatorio para estos comandos**: no modificar `GCLOUD_PROJECT` a un proyecto real ni conectar las pruebas a un servicio de producción.

### Criterios negativos obligatorios

Se debe rechazar a cualquier cliente:

1. Lectura/escritura de perfiles privados ajenos, incluso con sesión válida.
2. Alteración de `xp`, `currentXp`, `level`, `habitCoins`, `shopInventory`, `shopEquipped`, racha y conteos de hábitos.
3. Creación/alteración de intentos, registros y logros de otros usuarios o del propio desde un SDK no privilegiado.
4. Fabricación de constancias en `system/**`, premios diarios, `activity_events` o recibos internos.
5. Compras duplicadas, cancelación dos veces, operaciones de UID distinto o descuentos tras vencer fecha.
6. Subida, descarga o eliminación de fotografías de evidencia sin permiso del servidor.

También deben pasar los recorridos positivos reales: registro, compra, equipamiento, favoritos, perfil, amistades, invitaciones, chat, lectura de reportes y fotos de perfil. El estado de CI debe corresponder al **último commit** y a las reglas exactas de despliegue.

### Auditoría histórica de solo lectura

Se incluye `functions/tools/auditar_legado_beta.js`, que cuenta documentos históricos y detecta anomalías sin imprimir UID, nombre ni correo. Necesita credenciales administrativas **solo para leer**; es recomendable ejecutarla con una identidad IAM autorizada únicamente a consultas, tras conocer la fecha UTC exacta del corte de reglas. No conceder permisos de escritura al operador. Revisar el coste de lectura y usar `--limit` de 1 a 1000 para evitar un escaneo accidental.

```bash
# Requiere estar autenticado en GCP con acceso de lectura y haber
# comprobado que las reglas restrictivas están activas en la base default.
cd functions
node tools/auditar_legado_beta.js \
  --project=cloud-firestore-d8c61 --database=default \
  --cutover-utc=YYYY-MM-DDTHH:MM:SSZ \
  --limit=300 --read-only-confirm
```

El valor `YYYY-MM-DDTHH:MM:SSZ` debe sustituirse por la fecha **real y verificada** del despliegue, no una fecha supuesta. Si se llega al límite, el reporte marca `truncated`, por lo que no se debe interpretar como auditoría global. Los perfiles previos y sus recompensas siguen sin certificar aunque no muestren anomalías.

## 4. Pasos manuales bloqueantes antes de publicar

Estos pasos requieren credenciales del propietario y **no se pueden certificar mediante commits GitHub**:

- [ ] **Respaldo de datos y permisos:** exportar snapshot y el ruleset ACTIVO de la base nombrada `default`; guardar la versión de Storage; habilitar registros de auditoría. No publicar secretos ni tokens.
- [ ] **Datos históricos no confiables:** no reutilizar saldos, logros, propiedades, progreso, constancias o amistades del período de reglas abiertas. Empezar la beta con **cuentas tester nuevas creadas después del cierre**, o una migración administrativa con procedencia verificable; nunca tratar `shopInventory` o `progressVerified` antiguos como certificados.
- [ ] **Prueba de seguridad en staging real:** probar operaciones de dos UIDs autorizados y un UID no autorizado sobre el mismo esquema y la misma base nombrada; consultar el ruleset ACTIVO tras desplegar.
- [ ] **App Check para APK externo:** registrar paquete y SHA-256 de la clave final de firma; configurar el proveedor Play Integrity para distribución **exclusivamente fuera de Google Play**: `PLAY_RECOGNIZED` **no requerido**, `LICENSED` **no requerido**, nivel mínimo **Device integrity** (`MEETS_DEVICE_INTEGRITY`). Google recomienda explícitamente estos parámetros para APK externos (https://firebase.google.com/docs/app-check/android/play-integrity-provider). Comprobar en teléfonos físicos que la atestación funciona antes de exigir App Check a todos. Registrar la aplicación/activar Play Integrity API si lo exige la configuración de Google Cloud/Play Console, pero **sin publicar** la app en una tienda. No distribuir tokens de depuración.
- [ ] **Firma Android:** crear archivo privado `android/key.properties` desde el ejemplo y una clave propia `.jks`; registrar huella SHA en Firebase. El APK de release **no** usa la firma debug y la compilación falla sin credenciales.
- [ ] **Privacidad y cumplimiento:** comprobar consentimiento, eliminación de fotos, retención, política de datos, tratamiento de cuentas, URLs de fotos de perfil y métricas mínimas de diagnóstico.
- [ ] **Pruebas en Android:** inicio y cierre de sesión, 38 hábitos, registrar/cancelar, rachas, monedas, compras, Armario/UFO, perfiles, búsqueda, invitaciones, desafíos de demostración, chat, redes lentas, reconexión, reintentos y múltiples cuentas. Probar accesibilidad y escala de texto.
- [ ] **Firebase Rules activas:** contrastar en Console (no solo CI) que la base nombrada `default` recibió las reglas restrictivas; comprobar ausencia de cualquier wildcard abierto y que `/system` no es escribible.
- [ ] **Allowlist y activación coordinada:** solo después de verificar todo, configurar las variables backend con UIDs nuevos de tester autorizados. Todas las demás cuentas deben recibir `permission-denied`.
- [ ] **Monitoreo:** errores `permission-denied` de accesos legítimos, fallos de Functions, retención Storage, uso Cloud Vision, presupuesto/coste y respuesta ante incidencias.

### Distribución privada mediante QR (15–20 personas; sin tiendas)

- [ ] Generar un **solo APK release firmado**, nunca un APK debug, con `--dart-define=HH_BETA_HABITS_CLIENT=true`; verificar su paquete y huella SHA-256.
- [ ] Subir el APK a una ubicación **HTTPS** controlada, idealmente con descargas limitadas o accesos gestionados; comprobar que el enlace abre el binario y no una página de autenticación difícil de usar en móviles.
- [ ] Crear un **QR que codifique la URL HTTPS del APK o de una página de instalación**. Un código QR no se crea con la ruta local del archivo; hace falta la URL definitiva. Probar el QR con las cámaras de al menos dos dispositivos.
- [ ] En la página de instalación incluir el nombre Healthy Habit, número de versión, tamaño, huella SHA-256, responsable de la prueba, contacto de soporte e instrucciones para autorizar **solo al navegador** a instalar aplicaciones desconocidas. Recomendar desactivar esa autorización al terminar.
- [ ] Registrar de forma privada los **15–20 UID** del grupo en la lista del servidor `HH_BETA_TEST_UIDS`. No confiar en el QR como contraseña; terceros pueden fotografiarlo, copiarlo o reenviar el enlace. La lista del servidor protege operaciones de beta; **no sustituye revisar lectura y registro de usuarios no autorizados**.
- [ ] Validar con un tester permitido y uno no permitido: descargar, instalar, autenticarse, consultar perfil, registrar hábito, comprar, equipar cosméticos y enviar comentarios. Comprobar expresamente las rutas que quedan públicas a cualquier cuenta autenticada.
- [ ] Conservar siempre la misma **clave de firma y applicationId** en versiones posteriores; incrementar `versionCode` para que Android permita la actualización sin desinstalar. Entregar actualizaciones mediante un QR/enlace nuevo, no mediante APK no firmado.
- [ ] Garantizar que el enlace no sea público en buscadores y que pueda revocarse; eliminar APK antiguos y el acceso de testers cuando finalice la evaluación. Un enlace privado reduce la difusión casual pero no puede impedir completamente que alguien reenvíe el archivo.

**No utilizar Google Play Internal Testing** para este piloto. La documentación de Firebase sobre Play Integrity para **instalaciones exclusivamente externas** indica `PLAY_RECOGNIZED: Not required`, `LICENSED: Not required` y nivel de dispositivo `Device integrity`: https://firebase.google.com/docs/app-check/android/play-integrity-provider. Android permite distribuir APK mediante sitios web y exige consentimiento para instalar desde el navegador: https://developer.android.com/distribute/marketing-tools/alternative-distribution.

## 5. Orden seguro de despliegue (NO EJECUTAR SIN LISTA ANTERIOR)

1. Confirmar CI verde, snapshot de reglas y respaldo de datos. Documentar quién aprueba el cambio.
2. Coordinar una ventana de mantenimiento: las versiones antiguas que escriben XP y monedas desde Flutter **dejarán de funcionar** bajo las reglas nuevas. No dejar versiones antiguas abiertas ni restaurar la regla global insegura para solucionarlo.
3. Desplegar y **verificar** rules de la base nombrada `default` y Storage usando exclusivamente `firebase.beta.json`. Verificar el ruleset remoto con Console o API; una respuesta exitosa del CLI no demuestra por sí sola que se actualizó la base correcta.
4. Desplegar Functions aprobadas con `firebase.json` y comprobar App Check en la región `us-central1`. Mantener las flags de beta apagadas hasta revisar el backend y datos.
5. Habilitar un grupo reducido de UIDs nuevos mediante configuración backend, activar el cliente de beta y comprobar un flujo completo.
6. Monitorizar; ante fallo grave, suspender las funciones de beta y acceso a testers. **No restaurar reglas abiertas** como solución de emergencia.

Para el operador autorizado, **solo después de aprobar todos los puntos**:

```bash
# Ejemplos controlados; revisar destino y Firebase CLI antes de usar.
firebase use cloud-firestore-d8c61
firebase deploy --only firestore:default --config firebase.beta.json --project cloud-firestore-d8c61
firebase deploy --only storage --config firebase.beta.json --project cloud-firestore-d8c61
firebase deploy --only functions --config firebase.json --project cloud-firestore-d8c61
```

**Atención:** la configuración `database: "default"` es un ID de base nombrada. No cambiarlo a `(default)`; el SDK Flutter usa expresamente `databaseId: 'default'`. Verificar en CLI y Console que la implementación incluye realmente esa base; las reglas se despliegan por base de datos. Para Firebase Storage, revisar el bucket objetivo del proyecto. Si el CLI informa reglas sin cambios, confirmar manualmente el ruleset remoto.

Compilación de release, cuando haya firma propia y App Check listo:

```bash
flutter build apk --release --dart-define=HH_BETA_HABITS_CLIENT=true
```

Para probar evidencia real tras certificar purga y consentimiento, añadir `--dart-define=HH_BETA_EVIDENCE_CLIENT=true`. Mantenerla apagada en la primera beta si no se ha cerrado su auditoría. No habilitar el premio Titán secreto hasta finalizar el mismo proceso.

## 6. Límites del estado actual

**El QR todavía no puede emitirse** mientras no exista una URL HTTPS verificada del APK release firmado. **Código preparado no significa beta distribuida.** La consola real y sus reglas siguen sin cambios desde este repositorio, la clave privada de firma no está disponible, App Check exige registro externo y las cuentas históricas pudieron falsificar datos. No activar variables backend ni distribuir APK de producción basándose solo en una ejecución verde del emulador.

Fuentes: documentación oficial de Firebase sobre [reglas de bases nombradas](https://firebase.google.com/docs/firestore/security/rules-structure), [despliegue de reglas](https://firebase.google.com/docs/rules/manage-deploy) y [CLI](https://firebase.google.com/docs/cli).

## 7. Experiencia del piloto y comprobaciones en Android

Funciones añadidas para el grupo de 15–20 testers (sin notificación remota, sin publicación en tiendas):

- **Buzón:** Perfil → Configuración → Información y soporte → Comentarios y dudas. Envío privado a `users/{uid}/feedback`, categoría `Duda`, `Comentario` o `Error`, 15–1200 caracteres. Cada usuario consulta únicamente sus envíos; solo Admin SDK podrá actualizar el estado. La consola Firebase permite revisar los tickets manualmente.
- **Primera entrada:** Mr. Healthy pregunta áreas de interés y dificultad. Se registra `users/{uid}.settings.interesesConfigurados=true` en Firestore. «Ahora no» deja la encuesta pendiente para el siguiente inicio de sesión. Las categorías pueden modificarse desde Configuración; el proceso es por UID.
- **Dificultad:** `Fácil` se interpreta como el nivel oficial `Sencillo`. La preferencia pondera las recomendaciones junto con categorías e historial, pero **no** rebaja requisitos, premia más XP ni muta el catálogo validado por Functions.
- **UFO:** desplazamiento a 1,8 veces la distancia del gesto, respetando bordes de pantalla. Tras 6 minutos de uso en primer plano, puede proponer una acción con enlace directo a Rutinas, Hábitos, Catálogo, Chat o Tienda. Se impone separación local de 45 minutos entre avisos y la burbuja se oculta después de 22 segundos; no se muestran consejos si hay otra ruta modal o una guía abierta.
- **Notificaciones locales:** con `permitirRecordatorios` habilitado, Android programa sugerencias de descubrimiento a las 11:00 y 18:30, alternando tipos según el día; también conserva el sistema existente de avisos de hábitos pendientes, rachas y desafíos. Ajustes independientes: `recordatorioExploracion`, `recordatorioAsistente`, `recordatorioCatalogo`, `recordatorioTienda` y `descansoSemanal`. Android puede retrasar la entrega por batería y no se promete actualización en tiempo real de ofertas.
- **Seguridad:** `firestore.beta.rules` permite crear un comentario solo dentro del UID autenticado con formato estricto; la configuración nueva se limita a preferencias. Las reglas beta **siguen sin estar desplegadas** automáticamente.

Prueba manual en dispositivos Android:

1. Instalar una versión debug para desarrollo. Abrir una cuenta de prueba nueva; comprobar aparición de la encuesta, aceptar dos categorías y dificultad Fácil, cerrar sesión y volver a iniciar. Debe persistir sin volver a preguntar.
2. Entrar en Hábitos y comprobar el nuevo orden de recomendaciones; volver a Configuración, elegir «Difícil», regresar a Hábitos y verificar que el orden responde al cambio, sin alterar recompensas.
3. Arrastrar el UFO hacia las cuatro esquinas; el radar debe seguir el dedo sin escapar de pantalla. Con la aplicación abierta, observar una sugerencia después de seis minutos, pulsar «Explorar» y comprobar el destino.
4. Enviar un mensaje desde Comentarios y dudas; verificarlo en el historial y en Firebase Console. Otro tester no debe poder leer ni editar su contenido.
5. Habilitar recordatorios y aceptar permiso de Android 13+. Usar «Enviar notificación de prueba» y la prueba programada desde Notificaciones; consultar los avisos pendientes. Desactivar categorías y confirmar que la programación se reconstruye.
6. Cerrar sesión y confirmar cancelación de avisos del usuario anterior. Revisar resultados de `beta_quality_gate.yml` y `beta_security_emulator.yml` antes de activar reglas reales.

**La programación del dispositivo es orientativa.** Para campañas remotas, mensajes urgentes o verdaderos avisos sobre nuevas ofertas se requerirán más adelante FCM, lógica de backend y consentimiento específico. No simular estos eventos con avisos predefinidos.

## 8. Revisión de cierre — 30 de noviembre de 2026

**Fuente:** revisión directa de `main`, sin conexión administrativa a Firebase ni despliegue.

### Alcance seguro de la primera beta privada

- **Objetivo:** distribuir un APK Android release firmado a un máximo de 20 participantes autorizados, sin tienda pública. El código QR facilita la instalación, pero no concede acceso.
- **Hábitos:** el catálogo ahora incluye 38 identificadores (36 generales y 2 de destreza mental). El backend tiene políticas y pruebas para los 38; la capa de claves de recuperación de beta se actualizó para admitir `ment_001` y `ment_002`. La resolución real del juego sigue siendo una declaración local; no anunciarla como prueba criptográfica.
- **Pareja:** invitación y registro propio disponibles; **finalización conjunta verificable aún no implementada**. No comunicar «ambos completaron» ni conceder premios de pareja a partir de estados editables por Flutter. La interfaz debe mantener visible esta limitación.
- **Mr. Healthy:** el comando `busca` ofrece búsquedas explícitas en Wikipedia en español, no búsqueda web general. Su callable debe estar desplegada y su cuota verificada en entorno de prueba; no garantizar disponibilidad de internet por el código cliente.
- **Evidencias fotográficas y premios experimentales:** mantener apagados hasta auditar Storage, consentimiento, purga e integridad del otorgamiento.
- **Datos históricos:** utilizar cuentas nuevas para el piloto o una migración auditada; no certificar automáticamente XP, monedas, compras o amistades heredadas de reglas previas.

### Puerta de salida obligatoria

1. Confirmar `main` actualizado y CI del **último** commit. Ejecutar `flutter analyze --no-fatal-infos lib`, `flutter test`, `npm --prefix functions test`, pruebas de emulador de reglas y operaciones, y las pruebas del cliente para 38 hábitos.
2. Verificar en consola el **ruleset activo** de Firestore `default`, la política activa de Storage, los servicios Functions desplegados y App Check del APK firmado. Los archivos locales por sí solos no acreditan configuración remota.
3. Realizar pruebas con **dos cuentas autorizadas y una no autorizada**, incluyendo inscripción por código, cierre de sesión, pérdida de conexión, reintentos idempotentes, compras, XP, amistad, privacidad de otros usuarios y recuperación de contraseña.
4. Validar en Android real la navegación compacta, contraste, teclado, Mr. Healthy, los dos desafíos mentales, el registro individual desde la pantalla dividida de pareja y las rutas que todavía muestran funciones pendientes.
5. Verificar clave de firma, `applicationId`, `versionCode` y SHA-256 de la APK release; comprobar que una versión previa puede actualizarse sin perder datos.
6. Solo tras aprobación, habilitar funciones y reglas correspondientes, distribuir el APK por HTTPS con QR y preparar un mecanismo de revocación de testers y del enlace.

**Decisión a la fecha de esta revisión: NO DISTRIBUIR.** La revisión estática no demuestra aprobación de CI del commit actual, cierre de pruebas en dos dispositivos, estado remoto de inscripción/App Check ni un APK firmado y probado. No usar permisos abiertos para sortear `permission-denied`.

**Operación local:** conservar los cambios del propietario; trabajar únicamente en `main` y en la carpeta existente. No usar `git reset --hard`, `git clean`, worktrees ni duplicaciones de proyecto.


## Registro de hábitos difíciles y reconocimiento visual — 1 diciembre 2026

- **12 hábitos difíciles** del catálogo oficial (sufijos `_007`, `_008` y
  `_009` en las cuatro categorías) requieren una fotografía en cada registro.
  Los dos retos mentales siguen sujetos a sus juegos, no a una fotografía.
- En Flutter, el formulario muestra la fotografía de forma obligatoria e
  inicia el reconocimiento local tras seleccionarla. No permite registrar
  hasta que el detector devuelva etiquetas; no se fía de una nota de texto.
- En Functions, el registro oficial exige una **reserva subida y vigente**,
  vinculada al mismo UID, ID de hábito, intento y operación. La comparación
  es transaccional y ocurre antes de acreditar XP; una petición sin reserva
  recibe `failed-precondition`.
- El análisis local y la fotografía **no prueban consumo, autoría ni
  cumplimiento físico**. La asociación definitiva al log se realiza
  mediante el servicio existente de evidencia tras el registro. No conceder
  premios extra por clasificación visual.
- La beta real **sigue bloqueada** hasta comprobar las reglas efectivas de
  Firestore (`default`) y Storage, App Check, Functions y su tarea de borrado.
  **No activar aún** `HH_BETA_EVIDENCE_ENABLED`,
  `HH_BETA_EVIDENCE_CLEANUP_ENABLED`, `HH_BETA_EVIDENCE_CLIENT` ni
  `HH_BETA_VISION_CLIENT` en un proyecto real.
- El usuario verá el motivo de bloqueo si el servicio de subida privada no
  está disponible. Los hábitos sencillos y moderados mantienen su registro
  sin fotografía. No se sustituye el requisito por un registro falso.
- Pruebas recomendadas: `flutter analyze --no-fatal-infos lib`,
  `flutter test test/habit_default_tool_policy_test.dart`,
  `flutter test test/healthy_local_vision_stability_test.dart`,
  `npm --prefix functions test`, y los emuladores Auth, Functions,
  Firestore y Storage con un caso positivo y otro sin fotografía.


## Auditoría adicional del flujo fotográfico — diciembre de 2026

Se reforzó la suite de `firestore.beta.rules` para intentar leer,
crear, editar y eliminar, como propietario, como otro UID y sin sesión:
`habit_evidence_reservations`,
`habit_evidence_assessments`,
`habit_evidence_daily_limits`,
`habit_evidence_vision_limits` y `registration_operations`.
**Todos estos recibos deben ser exclusivamente administrados por Functions.**

El workflow de evidencias ahora ejecuta tanto
`habit_evidence_flow.integration.js` (incluido el hábito difícil
`bien_007`) como `habit_evidence_cleanup.integration.js` en el
proyecto ficticio `demo-healthy-habit`. Ambos deben aprobar con
Auth, Firestore, Functions y Storage Emulator, sin credenciales
productivas ni imágenes de usuarios.

**Para declarar lista la beta real falta evidencia externa al repositorio:**
- Exportación o comprobación independiente de reglas **efectivamente
  publicadas** en Firestore `default` y Storage, comparadas con
  `firestore.beta.rules` y `storage.beta.rules`.
- Confirmar App Check en Android físico para Functions y protección
  correcta de UID e inscripción en la beta.
- Comprobar el despliegue y la ejecución efectiva del Scheduler de
  borrado, sin fotografías retenidas fuera del plazo establecido.
- Validar en Android una imagen con coincidencia, otra no relacionada,
  una foto corrupta, una operación repetida y la recuperación tras fallo.
- Verificar que el usuario recibe una explicación clara del procesamiento
  y retención de fotografías. El análisis local clasifica objetos y **no
  certifica la realización del hábito**.

**No confundir una prueba verde de reglas candidatas con una auditoría
del proyecto Firebase real.** No activar las banderas de evidencia ni
desplegar reglas desde el pipeline de emuladores.


## Auditoría efectiva de reglas publicadas — solo lectura

Para evitar habilitar evidencias con reglas locales distintas a las reales,
existe `tools/auditar_reglas_firebase_reales.mjs`. El programa:

1. Usa una sesión existente de `gcloud auth login` y consulta la Firebase
   Rules REST API con operaciones **GET** exclusivamente.
2. Exige el proyecto fijo `cloud-firestore-d8c61`, la base Firestore
   `(default)` y el bucket `cloud-firestore-d8c61.firebasestorage.app`.
3. Compara el texto publicado con `firestore.beta.rules` y
   `storage.beta.rules`, tolerando solamente CRLF y saltos finales.
4. Muestra SHA-256 y resultado coincidente/diferente, **nunca** el token ni
   el contenido privado. Falla con código distinto de cero ante ausencia
   de permisos, reglas o coincidencia.

Desde la raíz del repositorio, con `gcloud` instalado y la cuenta del
proyecto autenticada:

```bash
gcloud auth login
node tools/auditar_reglas_firebase_reales.mjs
```

**No usar `firebase deploy` ni `gcloud ... update` como alternativa
ante una discrepancia.** Solicitar primero revisión de seguridad y
coordinar cualquier despliegue con el resto de escrituras de economía.

Una coincidencia exacta es condición necesaria, no suficiente: además
debe comprobarse App Check real, cuenta beta autorizada, Functions
desplegadas, ejecución de Scheduler y retención/limpieza de imágenes.
El programa no sustituye ninguna de estas verificaciones y no activa flags.


## Comprobación previa al despliegue exclusivo de reglas (diciembre de 2026)

Resultado aportado por la ejecución local con `firebase.beta.emulator.json`:
**35 pruebas de Firestore beta aprobadas, 0 fallidas**. Esto incluye
privacidad e inmutabilidad de `achievement_shelf/current` y bloqueo
de recibos de evidencias. Los `PERMISSION_DENIED` observados son
rechazos esperados por pruebas negativas, no fallos de la suite.

La auditoría de reglas remotas mostró que `storage.beta.rules`
coincide con Storage real, mientras que el único bloque agregado a
`firestore.beta.rules` es la lectura privada y pública controlada del
expositor de insignias `achievement_shelf/current`. El documento
continúa siendo de escritura exclusiva del servidor.

Ejecutar desde el mismo `main` y la raíz del proyecto:

```bash
git fetch origin main
git merge --ff-only origin/main
node --check tools/auditar_reglas_firebase_reales.mjs
node tools/auditar_reglas_firebase_reales.mjs --preflight
```

`--preflight` consulta los rulesets reales **solo con GET**, exige
Storage idéntico y verifica que el Firestore publicado sea exactamente
el candidato menos el único bloque esperado del expositor. No
modifica proyectos, reglas, claims, flags ni archivos del usuario.
Su aprobación **no autoriza** despliegue ni la beta real.

**Aprobación explícita necesaria antes de publicar:** confirmar que no
hubo otros cambios en producción, revisar el alcance de lectura del
expositor, confirmar un respaldo o capacidad de reversión del ruleset
anterior, y comprobar que el resto de la aplicación soporta estas
reglas. Firebase CLI publica reemplazando el ruleset activo; no es una
operación incremental. Una futura orden limitada a Firestore deberá
usar únicamente el proyecto fijo y la configuración candidata; no
incluir Storage, Functions, Auth ni otros productos. Tras publicar,
volver a ejecutar el auditor sin argumentos y validar la aplicación.

Advertencia del laboratorio: Functions Emulator detectó Application
Default Credentials. Mantener el entorno demo y aislar credenciales
reales en pruebas futuras; los servicios que no estén emulados pueden
usar esas credenciales. No usar los emuladores como prueba de IAM de
producción.

**Las fotografías y la beta permanecen bloqueadas:** todavía falta
verificar App Check del APK, Functions realmente desplegadas, ejecución
del Scheduler de limpieza, retención y pruebas Android con cuentas
distintas. No activar las banderas del servicio de evidencias.


## Inscripción automática para beta por código + QR (diciembre 2026)

La implementación existente evita registrar UID por UID: `enrollBetaTester`
permite a cuentas nuevas con correo verificado y App Check obtener el custom
claim `hhBetaTester=true` mediante un **código privado**. Los 20 cupos
se asignan mediante transacción Firestore en
`system/beta_invitation`; el código no se guarda allí. La allowlist
`HH_BETA_TEST_UIDS` sigue autorizando UIDs previos de manera
independiente y **no** reduce automáticamente los 20 cupos.

**Separar claramente:** el QR es exclusivamente para descargar el APK;
el código se comunica a los testers por un canal aparte. No incorporar
el secreto en el QR, APK, documentos públicos, repositorio ni enlace.

### Comprobaciones antes de habilitar nuevos participantes

1. Desde `main`, ejecutar y comprobar `npm --prefix functions test`,
   la suite de reglas beta, `flutter analyze --no-fatal-infos lib` y
   la compilación del APK **actual** firmado. La compilación anterior
   no contiene los cambios posteriores.
2. Ejecutar `node tools/auditar_reglas_firebase_reales.mjs --preflight`
   para garantizar que las reglas reales no variaron durante la revisión.
   Guardar la referencia del ruleset anterior para posible reversión.
   Después de cualquier despliegue controlado de reglas, verificar
   `node tools/auditar_reglas_firebase_reales.mjs` (sin flags).
3. Confirmar registro del APK firmado bajo Firebase App Check/Play Integrity
   y comprobar un token real desde el celular. Para APK distribuido
   exclusivamente fuera de Play, comprobar en Firebase que las etiquetas
   `PLAY_RECOGNIZED` y `LICENSED` no se exijan.
4. Comprobar las Functions realmente presentes con
   `firebase functions:list --project cloud-firestore-d8c61`.
   El emulador no prueba si `enrollBetaTester` o el resto del backend
   están desplegados.
5. El generador `node tools/generar_codigo_invitacion_beta.mjs`
   entrega un código aleatorio de 32 dígitos hexadecimales y su hash
   SHA-256 **solo en pantalla**. Guardar el código fuera de Git
   y compartirlo por separado con los testers. El hash sirve
   exclusivamente para configurar `HH_BETA_INVITE_HASH`.
6. Las variables `HH_BETA_HABITS_ENABLED`, `HH_BETA_RULES_VERIFIED`,
   `HH_BETA_ENROLLMENT_ENABLED` y `HH_BETA_INVITE_HASH`
   deben configurarse en el servidor, solo al confirmar su condición
   respectiva. Actualmente el backend utiliza `process.env`.
   Firebase Functions admite `functions/.env.<projectId>` para variables
   de entorno no confidenciales, pero **el código/clave de invitación
   es sensible**: evaluar migrarlo a Secret Manager antes de una
   distribución amplia. El archivo privado local está ignorado por Git,
   pero no reemplaza un gestor de secretos. Nunca compartirlo aquí.
7. Desplegar únicamente componentes previamente auditados y verificar
   que los nuevos despliegues cargan la configuración correcta. Habilitar
   `HH_BETA_ENROLLMENT_ENABLED` solo al abrir inscripciones;
   desactivarlo al cerrar nuevas plazas. Revocar un tester existente
   requiere retirar explícitamente su custom claim
   `hhBetaTester` y controlar sus sesiones: cerrar inscripciones
   **no** revoca claims emitidos.

### Prueba de aceptación con dos cuentas

- Cuenta A, nueva y correo verificado, sin claim: ve el aviso de beta
  y el botón «Ingresar código» en el encabezado persistente.
- Código incorrecto: denegado, sin ocupar plaza; cinco intentos
  incorrectos bloquean durante una hora.
- Código correcto: Function emite claim, Flutter fuerza renovación del
  ID token y el aviso desaparece; la cuenta realiza una operación beta
  autorizada y confirmada por el servidor.
- Nuevo inicio de sesión de A: conserva la autorización sin volver
  a introducir código; no consume una nueva plaza.
- Cuenta B, autenticada pero sin código: no puede llamar a operaciones
  oficiales ni modificar XP o recibos. Un intento directo de alterar
  el saldo desde Firestore debe ser rechazado.
- Cuenta con correo no verificado o App Check no válido:
  no puede consumir una plaza.
- A partir del participante 21 (sin contar excepciones manuales):
  inscripción rechazada y ningún claim nuevo.

**No abrir el QR público antes de completar estas pruebas**. La
distribución del archivo no demuestra que la versión instalada pueda
registrarse en el backend. La funcionalidad de fotografías reales
continúa cerrada, independiente del acceso por invitación.


## Accesibilidad, guía UFO, tienda y premios mentales (diciembre 2026)

Código actualizado exclusivamente en `main`; **no se ha desplegado** la
nueva Function ni se ha generado un APK con estos cambios desde este
entorno. Mantener el circuito de acceso por invitación ya aprobado.

- **Accesibilidad:** nuevo control local de alto contraste persistente
  desde Login y Configuración, aplicado al esquema de los controles
  Material; etiquetas del login y ayuda para activar TalkBack desde los
  ajustes del dispositivo. El sistema activa TalkBack, no Flutter.
  Revisar también las pantallas personalizadas y contrastes no Material
  en un teléfono con lector de pantalla.
- **UFO:** explicaciones nuevas para Configuración, Destreza mental,
  Desafíos, Progreso y Ranking; botones para consultar ayuda en
  Configuración, Entrenamiento mental, Desafíos y Mi progreso. Requiere
  QA de cobertura por pantalla y elementos que utilizan dibujos.
- **Tienda:** insignias `OFERTA −20 %` visibles solo cuando la
  rotación y el precio autorizado aplican el descuento. El backend
  conserva el cálculo del precio y la compra; se añade etiqueta
  semántica con precio anterior/actual, no descuentos arbitrarios.
- **Mental:** Sudoku y Sopa de letras siguen siendo uno por día y
  cuenta en el progreso local. La Function nueva
  `claimMentalDailyRewardBeta` recibe una solución reproducible del
  día de beta (UTC-06:00), valida los datos enviados y dentro de una
  transacción suma **100 Habit Coins por juego**, como máximo una vez
  por UID, fecha y juego. Recibos
  `users/{uid}/mental_daily_rewards/{date}_{game}` son privados y
  solo Admin SDK escribe; un reintento retorna 0 monedas adicionales.
  No modifica XP. La solución pública no demuestra autoría humana ni
  impide que un cliente modificado automatice la resolución; mantener
  App Check, cupo beta, control de abuso y monitoreo. En ausencia de
  Function, la interfaz solo conserva el progreso local y ofrece
  reintentar cuando esté disponible.
- **Puzzles:** generación determinista idéntica en Flutter y JS,
  con una nueva semilla si alguna cuadrícula no admite las siete
  palabras. Comprobación de diez años de fechas en el motor JS, sin
  errores de generación, y pruebas de tablero fijo para ambos
  lenguajes. Esto no sustituye pruebas de integración en Android.
- **Espera entre hábitos:** el servidor conserva su contador
  transaccional `registration_periods` para los límites del catálogo
  (diarios y semanales), y comprueba `availableAgainAt` antes de
  reactivar intentos. `ment_001` y `ment_002` tienen
  `registrationsPerPeriod=1` por día y pruebas explícitas;
  las monedas del minijuego siguen un recibo independiente, también
  diario. No imponer 24 horas arbitrarias a hábitos definidos por
  calendario sin modificar la política del catálogo.

### Puerta de publicación adicional

Desde el `main` actualizado y la misma carpeta local:

```bash
git fetch origin main
git merge --ff-only origin/main
npm --prefix functions test
flutter analyze --no-fatal-infos lib
flutter test test/mental_daily_puzzles_test.dart
flutter test test/mental_training_widget_test.dart
flutter test
```

**No cambiar todavía los precios del catálogo ni las reglas publicadas**:
las reglas beta actuales prohíben que Flutter escriba los recibos de
premios, y la nueva Function usa Admin SDK. Después de validar JS,
Flutter y un entorno de pruebas con App Check, desplegar exclusivamente:

```bash
firebase deploy --only functions:claimMentalDailyRewardBeta --project cloud-firestore-d8c61
```

Una vez validada la callable con una cuenta de beta real, recompilar un
APK release **nuevo**, con la misma clave de firma y
`--dart-define=HH_BETA_HABITS_CLIENT=true`. Un APK ya creado no contiene
estas modificaciones. Probar dos juegos el mismo día (+200 en total),
un segundo cobro (0), solución incorrecta (0), UID no autorizado (0),
cambio de día, modo offline y regreso a conexión, además de TalkBack
y descuentos en pantalla pequeña. No activar fotografías por estos
cambios: su despliegue, privacidad y limpieza siguen separados.
