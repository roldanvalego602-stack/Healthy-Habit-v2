#!/usr/bin/env node
// Genera un código de beta criptográficamente aleatorio.
// Solo lo imprime en la terminal; no crea archivos ni contacta Firebase.
// Ejecutar localmente por la persona responsable del lanzamiento.
import {randomBytes, createHash} from 'node:crypto';

if (process.argv.length !== 2) {
  console.error('Uso: node tools/generar_codigo_invitacion_beta.mjs');
  process.exitCode = 1;
} else {
  const code = randomBytes(16).toString('hex');
  const hash = createHash('sha256').update(code).digest('hex');
  console.log('CÓDIGO DE INVITACIÓN (entregar solo a testers):');
  console.log(code);
  console.log('');
  console.log('HH_BETA_INVITE_HASH (configuración privada del backend):');
  console.log(hash);
  console.log('');
  console.log('Guarda el código fuera de Git. Solo se conserva su hash en');
  console.log('functions/.env.cloud-firestore-d8c61, archivo ignorado por Git.');
  console.log('No compartas aquí el código ni el archivo de variables.');
}
