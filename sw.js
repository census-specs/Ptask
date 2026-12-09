/* Ptask — service worker
   - pré-charge l'application pour un usage 100 % hors ligne
   - ne supprime QUE ses propres caches (« ptask-… ») : sans danger si tes autres apps sont sur le même domaine
   - réseau d'abord (tu reçois toujours la dernière version), cache en secours
   Pour forcer une mise à jour chez tous les utilisateurs : change le numéro de VERSION. */
const VERSION = "ptask-v1.6.1";
const SHELL = [
  "./", "index.html", "manifest.webmanifest",
  "icons/icon-192.png", "icons/icon-512.png", "icons/icon-maskable-512.png",
  "icons/apple-touch-icon.png", "icons/favicon-32.png", "icons/favicon.svg",
  "vendor/supabase.js", "vendor/qr.js", "p.html"
];

self.addEventListener("install", e => {
  /* v1.6.1 : l'installation ne peut plus échouer en bloc si un fichier manque
     (avant : addAll() tout-ou-rien — c'est ce qui bloquait les appareils sur la v1.4).
     « cache: reload » force le téléchargement depuis le réseau, pas depuis le cache HTTP. */
  e.waitUntil(
    caches.open(VERSION)
      .then(c => Promise.allSettled(SHELL.map(u => c.add(new Request(u, { cache: "reload" })))))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", e => {
  e.waitUntil(
    caches.keys()
      .then(keys => Promise.all(keys.filter(k => k.startsWith("ptask-") && k !== VERSION).map(k => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", e => {
  const req = e.request;
  if (req.method !== "GET" || new URL(req.url).origin !== self.location.origin) return;
  e.respondWith(
    fetch(req)
      .then(res => {
        if (res && res.ok){ const copy = res.clone(); caches.open(VERSION).then(c => c.put(req, copy)); }
        return res;
      })
      .catch(() => caches.match(req, { ignoreSearch: true }).then(m => m || caches.match("index.html")))
  );
});

/* Notifications push (app fermée) : iOS exige d'afficher TOUJOURS une notification à la réception */
self.addEventListener("push", e => {
  let d = {};
  try { d = e.data ? e.data.json() : {}; } catch(err){ d = { body: e.data ? e.data.text() : "" }; }
  e.waitUntil(self.registration.showNotification(d.title || "Ptask", {
    body: d.body || "", icon: "icons/icon-192.png", badge: "icons/favicon-32.png", data: { url: d.url || "./" }
  }));
});

/* Toucher une notification ouvre (ou ramène au premier plan) l'application, directement sur le bon écran */
self.addEventListener("notificationclick", e => {
  e.notification.close();
  const url = (e.notification.data && e.notification.data.url) || "./";
  const go = (url.match(/[?&]go=(\w+)/) || [])[1];
  e.waitUntil(
    self.clients.matchAll({ type: "window", includeUncontrolled: true }).then(list => {
      for (const c of list){
        if ("focus" in c){ if (go) c.postMessage({ go }); return c.focus(); }
      }
      return self.clients.openWindow(url);
    })
  );
});
