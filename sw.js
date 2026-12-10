// Service Worker — التطبيق يفتح ويشتغل من غير نت
// ملفات التطبيق بتتخزن على الجهاز، وطلبات قاعدة البيانات بتروح الشبكة على طول
const CACHE = "elghamry-clinic-v103";
const SHELL = ["./", "./index.html", "./config.js", "./manifest.json", "./icon.svg"];
const CDN = [
  "https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2",
  "https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700;800&display=swap"
];

self.addEventListener("install", (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE);
    await cache.addAll(SHELL).catch(() => {});
    // مكتبة Supabase والخطوط: نحاول نخزنهم، ولو الشبكة رفضت نكمل عادي
    await Promise.all(CDN.map(async (url) => {
      try {
        const res = await fetch(url, { mode: "cors", cache: "reload" });
        if (res && (res.ok || res.type === "opaque")) await cache.put(url, res.clone());
      } catch (e) { /* أول تثبيت من غير نت */ }
    }));
  })());
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k)));
    await self.clients.claim();
  })());
});

async function networkFirstNavigation(request) {
  const cache = await caches.open(CACHE);
  try {
    const fresh = await Promise.race([
      fetch(request),
      new Promise((_, rej) => setTimeout(() => rej(new Error("timeout")), 10000))
    ]);
    if (fresh && fresh.status === 200) {
      cache.put("./index.html", fresh.clone());
      return fresh;
    }
    throw new Error("bad status");
  } catch (e) {
    const cached = await cache.match("./index.html") || await cache.match("./");
    if (cached) return cached;
    return new Response("التطبيق مش متخزن على الجهاز لسه — افتحه مرة والنت شغال.", {
      status: 200, headers: { "Content-Type": "text/html; charset=utf-8" }
    });
  }
}

self.addEventListener("fetch", (event) => {
  const req = event.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);

  // طلبات قاعدة البيانات والصور الموقعة: شبكة بس
  if (url.hostname.endsWith("supabase.co")) return;

  // فتح التطبيق نفسه
  if (req.mode === "navigate") {
    event.respondWith(networkFirstNavigation(req));
    return;
  }

  // ملفات نفس الموقع: من الكاش الأول وبعدين الشبكة
  if (url.origin === self.location.origin) {
    event.respondWith((async () => {
      const cache = await caches.open(CACHE);
      const cached = await cache.match(req);
      if (cached) {
        fetch(req).then((res) => { if (res && res.status === 200) cache.put(req, res.clone()); }).catch(() => {});
        return cached;
      }
      try {
        const res = await fetch(req);
        if (res && res.status === 200) cache.put(req, res.clone());
        return res;
      } catch (e) {
        const fallback = await cache.match("./index.html");
        if (fallback) return fallback;
        return new Response("", { status: 504 });
      }
    })());
    return;
  }

  // خطوط ومكتبات خارجية: من الكاش ولو مفيش نروح الشبكة
  event.respondWith((async () => {
    const cache = await caches.open(CACHE);
    const cached = await cache.match(req);
    if (cached) {
      fetch(req).then((res) => { if (res && (res.ok || res.type === "opaque")) cache.put(req, res.clone()); }).catch(() => {});
      return cached;
    }
    try {
      const res = await fetch(req);
      if (res && (res.ok || res.type === "opaque")) cache.put(req, res.clone());
      return res;
    } catch (e) {
      return new Response("", { status: 504 });
    }
  })());
});
