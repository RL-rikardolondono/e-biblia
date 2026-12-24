// e-Biblia: guarda la app y los textos que se van abriendo para leer sin señal. Las cuentas y pagos siempre van a la base.
const V = 'eb-play-6', BASE = ['./', './index.html', './manifest.webmanifest', './icons/icon-192.png', './icons/icon-512.png', './config.js', './data/rv1909.json'];
self.addEventListener('install', e => { self.skipWaiting(); e.waitUntil(caches.open(V).then(c => Promise.allSettled(BASE.map(u => c.add(u))))); });
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(k => Promise.all(k.filter(x => x !== V && x !== 'eb-datos').map(x => caches.delete(x)))).then(() => self.clients.claim())));
self.addEventListener('fetch', e => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.search.includes('token') || u.search.includes('bold-order-id')) return;
  const propio = u.origin === location.origin;
  // datos y librerías
  if ((propio && (u.pathname.includes('/data/') || u.pathname.includes('/lib/'))) || u.host === 'cdnjs.cloudflare.com' || u.host === 'esm.sh') {
    // lo guardado sale de una vez y, por detrás, se trae la versión nueva para la próxima vez
    e.respondWith(caches.open('eb-datos').then(c => c.match(e.request).then(r => { const n = fetch(e.request).then(x => { if (x.ok) c.put(e.request, x.clone()); return x; }); if (r) { n.catch(() => {}); return r; } return n; })));
    return;
  }
  if (!propio) return;
  // la página: primero internet (para tener siempre la última versión), sin señal lo guardado
  e.respondWith(fetch(e.request).then(r => { if (r.ok) { const c = r.clone(); caches.open(V).then(x => x.put(e.request, c)); } return r; })
    .catch(() => caches.match(e.request).then(r => r || caches.match('./index.html'))));
});
