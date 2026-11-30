/* Healthy Habit: caché PWA únicamente de recursos estáticos públicos.
 * No intercepta llamadas ni datos de Firebase. No sustituye autenticación.
 * Un navegador debe abrir la aplicación al menos una vez con conexión.
 */
const CACHE_NAME = 'healthy-habit-static-v1';
const PRELOAD = [
  './',
  './index.html',
  './manifest.json',
  './flutter_bootstrap.js',
  './main.dart.js',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => Promise.allSettled(
        PRELOAD.map((path) => cache.add(path))
      ))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((key) =>
          key.startsWith('healthy-habit-static-') && key !== CACHE_NAME
        ).map((key) => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  );
});

function isStaticResource(url) {
  const path = url.pathname;
  // No cachear endpoints dinámicos, consultas ni respuestas de usuario.
  if (url.searchParams.has('token') || path.includes('/__/')) return false;
  return path.endsWith('/') ||
    /\/(index\.html|manifest\.json|flutter_bootstrap\.js|main\.dart\.js)$/.test(path) ||
    /\/(assets|canvaskit|icons)\//.test(path) ||
    /\.(wasm|png|webp|svg|woff2?|ttf|otf)$/.test(path);
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin || !isStaticResource(url)) {
    return;
  }
  event.respondWith(
    fetch(request).then((response) => {
      if (response.ok && response.type === 'basic') {
        const copy = response.clone();
        event.waitUntil(caches.open(CACHE_NAME)
          .then((cache) => cache.put(request, copy)));
      }
      return response;
    }).catch(async () => {
      const cached = await caches.match(request);
      if (cached) return cached;
      // Navegación profunda instalada: volver al shell ya visitado.
      if (request.mode === 'navigate') {
        const shell = await caches.match('./index.html');
        if (shell) return shell;
      }
      return Response.error();
    })
  );
});
