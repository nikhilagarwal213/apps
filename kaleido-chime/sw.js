// Keeps the start page of Kaleido Chime on the device, so it opens at once. With a connection, the newest version always wins. The app in here stays locked.
const BOX = "kaleido-chime", PAGE = ["./", "locked.bin", "manifest.webmanifest", "icon-180.png", "icon-192.png", "icon-512.png"];
self.addEventListener("install", (e) => { self.skipWaiting(); e.waitUntil(caches.open(BOX).then((box) => box.addAll(PAGE))); });
self.addEventListener("activate", (e) => e.waitUntil(self.clients.claim()));
self.addEventListener("fetch", (e) => {
  const own = e.request.url.startsWith(self.registration.scope), letters = /^https:\/\/fonts\.(googleapis|gstatic)\.com\//.test(e.request.url);
  if (e.request.method === "GET" && (own || letters)) e.respondWith(answer(e, own));
});
async function answer(e, own) {
  const box = await caches.open(BOX), kept = await box.match(e.request, { ignoreSearch: own, ignoreVary: true });
  if (kept && !own) return kept; // lettering never changes
  let put; const fresh = fetch(e.request).then((r) => { if (r.ok || r.type === "opaque") put = box.put(e.request, r.clone()); return r; });
  e.waitUntil(fresh.then(() => put).catch(() => {}));
  if (!kept) return fresh;
  return (await Promise.race([fresh.catch(() => null), new Promise((go) => setTimeout(go, 2500))])) || kept;
}
