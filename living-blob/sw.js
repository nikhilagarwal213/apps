// Keeps Living Blob on the device, so it also opens without internet. With a connection, the newest version always wins.
const BOX = "living-blob", PAGE = ["./", "manifest.webmanifest", "icon-180.png", "icon-192.png", "icon-512.png"];
const LETTERING = "https://fonts.googleapis.com/css2?family=Bagel+Fat+One&family=Nunito:wght@600..900&display=swap";
self.addEventListener("install", (e) => { self.skipWaiting(); e.waitUntil(caches.open(BOX).then((box) => Promise.all([box.addAll(PAGE), lettering(box).catch(() => {})]))); });
async function lettering(box) { // the list names many files, but only those with the Latin alphabet are needed
  const list = await fetch(LETTERING), files = [...(await list.clone().text()).matchAll(/url\((https:[^)]+)\)[^}]*U\+0000-00FF/g)].map((m) => m[1]);
  await Promise.all([box.put(LETTERING, list), box.addAll([...new Set(files)])]);
}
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
