// Erst das Netz, damit Neues ankommt. Ohne Netz das zuletzt Geladene.
const LAGER = 'strichfit';
addEventListener('install', () => skipWaiting());
addEventListener('activate', (e) => e.waitUntil(clients.claim()));
addEventListener('fetch', (e) => {
  const r = e.request;
  if (r.method !== 'GET' || new URL(r.url).origin !== location.origin || r.headers.has('range')) return;
  e.respondWith((async () => {
    const lager = await caches.open(LAGER);
    try {
      const a = await fetch(r);
      if (a.status === 200) e.waitUntil(lager.put(r, a.clone()));
      return a;
    } catch (fehler) {
      const alt = await lager.match(r, { ignoreSearch: true });
      if (alt) return alt;
      throw fehler;
    }
  })());
});
