#!/usr/bin/env node
// Auditoría de SOLO LECTURA de las reglas desplegadas de Firebase.
// Requiere gcloud autenticado con permiso para consultar Firebase Rules.
// No crea reglas, no despliega, no modifica el proyecto ni lee fotografías.
import {execFileSync, spawnSync} from 'node:child_process';
import {mkdtempSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {resolve} from 'node:path';

const PROJECT = 'cloud-firestore-d8c61';
const BUCKET = PROJECT + '.firebasestorage.app';
const API = 'https://firebaserules.googleapis.com/v1/';
const expected = {
  firestore: readFileSync(resolve('firestore.beta.rules'), 'utf8'),
  storage: readFileSync(resolve('storage.beta.rules'), 'utf8'),
};

function digest(value) {
  return createHash('sha256').update(value).digest('hex');
}
function normalized(value) {
  // Solo tolerar salto final y CRLF: no ocultar modificaciones en permisos.
  return value.replace(/\r\n/g, '\n').replace(/\n+$/, '');
}
// --diff es optativo: compara localmente los textos, sin cambiar reglas.
function showDiff(service, active, candidate) {
  const temp = mkdtempSync(join(tmpdir(), 'healthy-rules-audit-'));
  try {
    const a = join(temp, service + '-publicadas.rules');
    const b = join(temp, service + '-candidatas.rules');
    writeFileSync(a, active + '\n', {mode: 0o600});
    writeFileSync(b, candidate + '\n', {mode: 0o600});
    const result = spawnSync('git', [
      '--no-pager', 'diff', '--no-index', '--no-ext-diff',
      '--no-color', '--unified=3', '--', a, b,
    ], {encoding: 'utf8', maxBuffer: 4 * 1024 * 1024,
      timeout: 15000, env: {...process.env, GIT_CONFIG_NOSYSTEM: '1'}});
    if (result.error || ![0, 1].includes(result.status)) {
      throw Error('No pudo ejecutarse git diff localmente.');
    }
    const lines = (result.stdout ?? '').split('\n');
    const limit = 100;
    console.log('Diferencias locales de ' + service + ' (publicadas -> candidatas):');
    for (const line of lines.slice(0, limit)) {
      // Evitar exponer rutas temporales; git muestra a/ y b/ en cabecera.
      if (/^(diff --git|--- |\+\+\+ )/.test(line)) continue;
      console.log(line);
    }
    if (lines.length > limit) {
      console.log('... Diferencia truncada a ' + limit +
        ' líneas. No copiar reglas sin revisar su contenido.');
    }
  } finally {
    rmSync(temp, {recursive: true, force: true});
  }
}

// Preflight limitado a la única diferencia revisada: expositor de insignias.
// Demuestra que la publicación vigente equivale a la candidata SIN este
// bloque. No certifica el despliegue ni sustituye una revisión manual.
function expectedPreviousFirestore(candidate) {
  const startMarker =
    '      // Expositor acreditado por Cloud Functions. Nunca editable por Flutter.';
  const nextMarker =
    '      // Cronología oficial: solo Admin SDK puede crear eventos.';
  const first = candidate.indexOf(startMarker);
  const next = candidate.indexOf(nextMarker);
  if (first < 0 || next <= first ||
      candidate.indexOf(startMarker, first + 1) !== -1 ||
      candidate.indexOf(nextMarker, next + 1) !== -1) {
    throw Error('No se puede aislar de forma única el bloque del expositor.');
  }
  const block = candidate.slice(first, next);
  if (!block.includes('match /achievement_shelf/{shelfId}') ||
      !block.includes("shelfId == 'current'") ||
      !block.includes('allow list, create, update, delete: if false;')) {
    throw Error('La candidata cambió el bloque auditado del expositor.');
  }
  return candidate.slice(0, first) + candidate.slice(next);
}

// Equivalencia revisada el 02-12-2026: el ruleset activo difiere
// exclusivamente por dos skins nuevas del UFO y su ranura de equipo.
// No se permite ninguna otra diferencia, ni siquiera en espacios o precios.
function expectedBeforeNewUfoSkins(candidate) {
  const nl = String.fromCharCode(10);
  const addedPrices = [
    "        'ufo_carrot': 260,",
    "        'ufo_avocado': 330,",
    "        'ufo_sport': 350,",
    "",
  ].join(nl);
  const previousPrices = "        'ufo_carrot': 260," + nl;
  const addedSlots =
    "'ufo_carrot', 'ufo_avocado', 'ufo_sport']);";
  const previousSlots = "'ufo_carrot']);";
  if (candidate.split(addedPrices).length !== 2 ||
      candidate.split(addedSlots).length !== 2) {
    throw Error('La candidata no coincide con las dos skins revisadas.');
  }
  return candidate.replace(addedPrices, previousPrices)
    .replace(addedSlots, previousSlots);
}

function selectRelease(releases, service) {
  const suffixes = service === 'firestore'
    ? ['/releases/cloud.firestore', '/releases/cloud.firestore/(default)',
      '/releases/cloud.firestore/default']
    : ['/releases/firebase.storage/' + BUCKET];
  const matches = releases.filter((r) =>
    suffixes.some((ending) => r.name?.endsWith(ending)));
  if (matches.length !== 1) {
    const releasesFound = releases.map((r) => {
      const name = r?.name;
      if (typeof name !== 'string' ||
          !name.startsWith('projects/' + PROJECT + '/releases/')) {
        return '[identificador inesperado]';
      }
      // Solo nombres públicos de releases, nunca source de reglas.
      return name.slice(('projects/' + PROJECT + '/releases/').length);
    });
    throw Error('No se pudo identificar una publicación única de ' +
      service + ' (coincidencias: ' + matches.length +
      '; total de publicaciones visibles: ' + releases.length +
      '). Identificadores publicados: ' +
      (releasesFound.length ? releasesFound.join(', ') : '[ninguno]') +
      '. La auditoría queda bloqueada; comprueba la base (default) ' +
      'y el bucket en Firebase Console.'); 
  }
  const name = matches[0].rulesetName;
  if (typeof name !== 'string' ||
      !new RegExp('^projects/' + PROJECT + '/rulesets/[A-Za-z0-9_-]+$')
        .test(name)) {
    throw Error('Identificador de ruleset inesperado en ' + service);
  }
  return matches[0];
}
async function main() {
  const diffRequested = process.argv.length === 3 &&
    process.argv[2] === '--diff';
  const preflightRequested = process.argv.length === 3 &&
    process.argv[2] === '--preflight';
  if (process.argv.length !== 2 && !diffRequested && !preflightRequested) {
    throw Error('Opciones admitidas: --diff o --preflight. ' +
      'No se aceptan cambios de proyecto ni despliegues.');
  }
  const token = execFileSync('gcloud', ['auth', 'print-access-token'],
    {encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'],
      timeout: 15000, maxBuffer: 32 * 1024}).trim();
  if (!token) throw Error('No hay sesión gcloud válida.');
  async function get(resource) {
    const url = API + resource;
    const response = await fetch(url, {
      method: 'GET',
      headers: {Authorization: 'Bearer ' + token,
        'X-Goog-User-Project': PROJECT},
      signal: AbortSignal.timeout(15000),
    });
    if (!response.ok) {
      // Mostrar únicamente el código estructurado del error: la respuesta
      // remota puede contener detalles sensibles de la infraestructura.
      let reason = '';
      try {
        const detail = await response.json();
        const candidates = detail?.error?.details;
        const entry = Array.isArray(candidates)
          ? candidates.find((item) => typeof item?.reason === 'string')
          : null;
        reason = entry?.reason ?? detail?.error?.status ?? '';
      } catch (_) {
        // El cuerpo puede ser HTML o estar vacío.
      }
      let guidance = '';
      if (response.status === 403) {
        guidance = reason === 'USER_PROJECT_DENIED'
          ? 'Se requiere serviceusage.services.use en ' + PROJECT
            + ' (roles/serviceusage.serviceUsageConsumer).'
          : reason === 'SERVICE_DISABLED' || reason === 'API_DISABLED'
          ? 'La API puede estar deshabilitada en el proyecto de cuota '
            + 'al que Google atribuye la petición. Se especificó '
            + PROJECT + ' mediante X-Goog-User-Project.'
          : 'Comprueba los permisos firebaserules.releases.list y '
            + 'firebaserules.rulesets.get en ' + PROJECT
            + ' (roles/firebaserules.viewer).';
      } else if (response.status === 401) {
        guidance = 'La sesión de gcloud caducó o no fue aceptada.';
      }
      throw Error('Firebase Rules API respondió HTTP ' + response.status +
        (reason ? ' (' + String(reason).slice(0, 60) + ')' : '') +
        ' al consultar ' + resource.split('?')[0] +
        (guidance ? '. ' + guidance : ''));
    }
    return response.json();
  }
  let next = '';
  const releases = [];
  for (let page = 0; page < 20; page++) {
    const url = 'projects/' + PROJECT + '/releases?pageSize=100' +
      (next ? '&pageToken=' + encodeURIComponent(next) : '');
    const result = await get(url);
    releases.push(...(result.releases ?? []));
    next = result.nextPageToken ?? '';
    if (!next) break;
    if (page === 19) throw Error('Paginación de releases incompleta.');
  }
  let verified = 0;
  let preflightFirestore = false;
  let storageMatches = false;
  for (const service of ['firestore', 'storage']) {
    const release = selectRelease(releases, service);
    const ruleset = await get(release.rulesetName);
    const files = ruleset.source?.files;
    if (!Array.isArray(files) || files.length !== 1 ||
        typeof files[0].content !== 'string') {
      throw Error(service + ': el ruleset publicado utiliza múltiples ' +
        'archivos o no incluye contenido. Revisar manualmente.');
    }
    const active = normalized(files[0].content);
    const candidate = normalized(expected[service]);
    const matches = active === candidate;
    console.log(service + ': ' + (matches ? 'COINCIDE' : 'DIFERENTE'));
    console.log('  release: ' + release.name);
    console.log('  SHA-256 publicado: ' + digest(active));
    console.log('  SHA-256 candidato: ' + digest(candidate));
    if (!matches && diffRequested) showDiff(service, active, candidate);
    if (service === 'storage') storageMatches = matches;
    if (service === 'firestore' && preflightRequested) {
      const onlyShelf = active ===
        normalized(expectedPreviousFirestore(candidate));
      const onlyNewSkins = active ===
        normalized(expectedBeforeNewUfoSkins(candidate));
      preflightFirestore = onlyShelf || onlyNewSkins;
      console.log('  diferencia permitida (expositor o dos skins UFO): ' +
        (preflightFirestore ? 'CONFIRMADA' : 'NO CONFIRMADA'));
    }
    if (matches) verified++;
  }
  if (preflightRequested) {
    if (!preflightFirestore || !storageMatches) {
      throw Error('PREPARACIÓN BLOQUEADA: la diferencia excede el bloque ' +
        'revisado o Storage no coincide. No desplegar reglas.');
    }
    console.log('PREPARACIÓN DE REGLAS VALIDADA. No se ha publicado nada. ' +
      'Faltan aprobación de despliegue, App Check, Functions y Scheduler. ' +
      'No activar flags de evidencias.');
    return;
  }
  if (verified !== 2) {
    throw Error('AUDITORÍA NO APROBADA: las reglas activas no coinciden. ' +
      'No activar HH_BETA_RULES_VERIFIED ni la subida de evidencias.');
  }
  console.log('Coincidencia exacta en Firestore default y Storage. ' +
    'Esto NO verifica App Check, Scheduler, IAM ni Functions desplegadas.');
}
main().catch((error) => {
  console.error('NO HABILITAR BETA: ' + error.message);
  process.exitCode = 1;
});
