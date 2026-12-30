// Service Worker مدیریت مارکت — نسخه‌دار
const CACHE = "market-v29";
const ASSETS = [
  "./",
  "./index.html",
  "./manifest.webmanifest",
  "./logo.jpg",
  "./icon-192-v2.png",
  "./icon-512-v2.png",
  "./icon-maskable-512-v2.png",
  "./apple-touch-icon-v2.png"
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) => cache.addAll(ASSETS)).then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (event) => {
  const req = event.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);
  // فقط فایل‌های همین سایت؛ درخواست‌های Supabase و CDN مستقیم از شبکه
  if (url.origin !== self.location.origin) return;

  const isPage = req.mode === "navigate" || url.pathname.endsWith("/") || url.pathname.endsWith("index.html");
  if (isPage) {
    // network-first برای صفحه تا همیشه نسخه تازه بیاید؛ آفلاین از کش
    event.respondWith(
      fetch(req,{cache:"no-store"})
        .then((res) => {
          const copy = res.clone();
          caches.open(CACHE).then((cache) => cache.put("./index.html", copy));
          return res;
        })
        .catch(() => caches.match("./index.html"))
    );
    return;
  }
  // بقیه فایل‌های ثابت: cache-first با به‌روزرسانی پس‌زمینه
  event.respondWith(
    caches.match(req).then((cached) => {
      const network = fetch(req,{cache:"no-store"})
        .then((res) => {
          const copy = res.clone();
          caches.open(CACHE).then((cache) => cache.put(req, copy));
          return res;
        })
        .catch(() => cached);
      return cached || network;
    })
  );
});
