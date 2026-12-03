# Auditoría de disponibilidad para la beta — 2 de diciembre de 2026

## Objetivo
Evitar que una preferencia guardada o una pantalla demostrativa se anuncie como una función operativa. Se revisaron rutas principales de Inicio, Hábitos, Tienda, Catálogo, Perfil/Configuración, desafíos y acciones sociales. Esta revisión es de código y pruebas automatizadas; no equivale a una auditoría exhaustiva de todas las rutas ni a una prueba de hardware.

## Avisos añadidos
| Ruta | Limitación confirmada | Comportamiento |
| --- | --- | --- |
| Configuración → Frecuencia general | No modifica el cálculo de períodos de cada hábito | Aviso de beta; no escribe un ajuste inerte |
| Configuración → Invitaciones a desafíos | `desafiosDe` no tiene filtro de aplicación en el sistema de invitaciones | Aviso de beta; no promete restringir a otros usuarios |
| Configuración → Administrar bloqueados | No existe una lista de bloqueos operativa conectada a AmigosServicio | Aviso de beta; no finge bloquear cuentas |
| Configuración → Recalcular recomendaciones | La acción anterior solo mostraba un mensaje; las recomendaciones se recalculan al visitar Hábitos | Aviso explicativo |
| Desafíos → Reclamar recompensa | Sin `BetaHabitGateway.enabled`, no existe validación oficial para entregar la recompensa | Aviso de beta sin realizar reclamación |
| Tienda → Pase premium / demostración | No hay pagos integrados, ni recompensa real por tocar el botón | Aviso de beta y aclaración de que no se cobra ni entrega nada |

Los avisos reutilizan `HealthyNotice.beta`, con entrada animada y respeto al movimiento reducido. No otorgan monedas, XP, inventario, permisos ni acceso a otras cuentas.

## Funciones que **no** deben bloquearse con el aviso
- Vibración: existe mediante `HealthyHaptics` y ajustes de cuenta, pero puede ser imperceptible si Android o el hardware la desactivan. Se añadió prueba manual en Configuración.
- Tamaño de texto: `PreferenciasApp` aplica `tamanoTexto` al constructor principal.
- Visibilidad pública de logros y racha: existen consumidores en el perfil público.
- Reacciones sociales: `InteractionService` consulta preferencias y valida la amistad; los resultados requieren la confirmación del servidor.
- Recordatorios locales: pueden necesitar permiso del dispositivo o restricciones de batería; no confundir con ausencia de implementación.
- Catálogo y reconocimiento local de imágenes: la demostración visual no prueba consumo ni concede recompensas.
- Acceso al chatbot: las tarjetas ahora usan `HealthyMascotLive`, que refleja la mascota y accesorios equipados.

## Limitaciones que permanecen explícitas
- Los perfiles de profesionales son ficticios. Las aplicaciones externas solo se abren tras introducir y comprobar manualmente un contacto real.
- El lector de voz no equivale a un lector de pantalla integral; usa el motor TTS instalado.
- La verificación remota de evidencias requiere despliegue, reglas, App Check y controles de conservación verificables.
- Algunas preferencias se aplican solo en los módulos que las consultan. Antes de declarar compatibilidad global, verificar cada consumidor individualmente.
- Las pruebas de Flutter y backend no sustituyen comprobar vibración y accesibilidad en el dispositivo físico.

## Criterio para nuevos avisos
Mostrar un aviso de beta solo si la acción está incompleta, es demostrativa o se encuentra intencionalmente deshabilitada. Ante fallos de conexión, permisos, falta de sesión, ausencia de datos o hardware, mostrar un mensaje de diagnóstico específico en lugar de fingir que la función no existe.
