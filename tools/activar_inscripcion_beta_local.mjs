#!/usr/bin/env node
// Activación local del código de invitación, sin escribir en Firebase.
// La clave SOLO se presenta en la terminal; su hash va a un .env ignorado.
import {randomBytes, createHash} from 'node:crypto';
import {readFileSync, writeFileSync, chmodSync, statSync, existsSync} from 'node:fs';
import {resolve} from 'node:path';
import {execFileSync} from 'node:child_process';

const PROJECT = 'cloud-firestore-d8c61';
const PATH = resolve('functions/.env.' + PROJECT);
const key = 'HH_BETA_INVITE_HASH';
const gate = 'HH_BETA_ENROLLMENT_ENABLED';

function entries(input) {
  const result = new Map();
  for (const line of input.split(/\r?\n/)) {
    const match = line.match(/^\s*([A-Z][A-Z0-9_]*)\s*=\s*(.*?)\s*$/);
    if (!match) continue;
    if (result.has(match[1])) {
      throw Error('Variable duplicada: ' + match[1]);
    }
    result.set(match[1], match[2].replace(/^(['"])(.*)\1$/, '$2'));
  }
  return result;
}

function setValue(input, variable, value) {
  const pattern = new RegExp('^\\s*' + variable + '\\s*=.*$', 'gm');
  const present = pattern.test(input);
  return present
    ? input.replace(pattern, variable + '=' + value)
    : input.replace(/\s*$/, '') + '\n' + variable + '=' + value + '\n';
}

try {
  if (process.argv.length !== 2) {
    throw Error('No se admiten argumentos: ejecuta desde la raíz del proyecto.');
  }
  if (!existsSync(PATH)) {
    throw Error('No existe functions/.env.' + PROJECT +
      '. No crear uno a ciegas; revisar configuración del proyecto.');
  }
  const raw = readFileSync(PATH, 'utf8');
  const env = entries(raw);
  for (const required of ['HH_BETA_HABITS_ENABLED', 'HH_BETA_RULES_VERIFIED']) {
    if (env.get(required) !== 'true') {
      throw Error(required + ' debe estar verificada y activa.');
    }
  }
  // Verificar primero las reglas realmente publicadas, no solo la bandera.
  execFileSync(process.execPath,
    ['tools/auditar_reglas_firebase_reales.mjs'],
    {stdio: ['ignore', 'pipe', 'pipe'], timeout: 45000});
  let code = null;
  let hash = env.get(key);
  if (!/^[a-f0-9]{64}$/.test(hash || '')) {
    // No regenerar un código previamente válido al abrir/cerrar inscripción.
    if (hash && hash.length > 0) {
      throw Error('Existe un hash de invitación con formato inesperado.');
    }
    code = randomBytes(16).toString('hex');
    hash = createHash('sha256').update(code).digest('hex');
  }
  const updated = setValue(setValue(raw, key, hash), gate, 'true');
  const originalMode = statSync(PATH).mode & 0o777;
  // Reducción de permisos: solo el propietario podrá leer este archivo.
  chmodSync(PATH, 0o600);
  writeFileSync(PATH, updated, {encoding: 'utf8', mode: 0o600});
  console.log('Configuración local preparada para ' + PROJECT + '.');
  console.log('HH_BETA_ENROLLMENT_ENABLED=ACTIVA');
  console.log('HH_BETA_INVITE_HASH=CONFIGURADO');
  if (code !== null) {
    console.log('');
    console.log('CÓDIGO PRIVADO PARA TESTERS (GUARDAR AHORA):');
    console.log(code);
    console.log('Solo se muestra esta vez; no se recupera desde el hash.');
  } else {
    console.log('Se mantuvo el hash ya existente; no se cambió el código.');
  }
  console.log('');
  console.log('FALTA APLICAR AL SERVIDOR:');
  console.log('firebase deploy --only functions:enrollBetaTester ' +
    '--project ' + PROJECT);
  console.log('No incluir el código en Git, QR ni capturas públicas.');
} catch (error) {
  console.error('INSCRIPCIÓN NO CONFIGURADA: ' +
    (error?.message || String(error)).split('\n')[0]);
  process.exitCode = 1;
}
