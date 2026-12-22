'use strict';
// 앱 파일을 휴대폰에 저장해 두고 그 파일로 연다 (branding/sw.py가 빌드 때 만든다)
const PREFIX = 'knit-one-row-';
const VERSION = PREFIX + 'dbf3066b1ced';
const CORE = ["index.html", "flutter_bootstrap.js", "flutter.js", "main.dart.js", "manifest.json", "version.json", "favicon.png", "icons/Icon-192.png", "icons/apple-touch-icon.png", "assets/AssetManifest.bin", "assets/AssetManifest.bin.json", "assets/FontManifest.json", "canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm", "assets/packages/pdfrx/assets/pdfium.wasm", "assets/packages/pdfrx/assets/pdfium_client.js", "assets/packages/pdfrx/assets/pdfium_worker.js", "assets/assets/fonts/IBMPlexMono-SemiBold.ttf", "assets/assets/fonts/Pretendard-Bold.otf", "assets/assets/fonts/Pretendard-ExtraBold.otf", "assets/assets/fonts/Pretendard-Regular.otf", "assets/fonts/MaterialIcons-Regular.otf", "assets/fonts/fallback/Roboto-Regular.ttf"];

self.addEventListener('install', (e) => {
  e.waitUntil(
    caches.open(VERSION)
      .then((c) => c.addAll(CORE.map((u) => new Request(u, { cache: 'reload' }))))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k.startsWith(PREFIX) && k !== VERSION).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

// 저장된 파일을 먼저 쓴다. 첫 화면(index.html)은 뒤에서 새로 받아 두어 다음 실행에 쓴다
self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== location.origin || url.pathname.endsWith('.apk')) return;
  // 개발판(/dev/ 아래)은 개발판 서비스 워커가 맡는다. 상용 워커가 가로채면 상용 화면이 뜬다
  if (url.pathname.startsWith(new URL('dev/', self.registration.scope).pathname)) return;
  const nav = req.mode === 'navigate';
  e.respondWith(
    caches.open(VERSION).then(async (cache) => {
      const key = nav ? 'index.html' : req;
      const hit = await cache.match(key, { ignoreSearch: true });
      const net = fetch(req).then((res) => {
        if (res.ok && res.type === 'basic') cache.put(key, res.clone());
        return res;
      }).catch(() => null);
      if (hit) {
        if (nav) e.waitUntil(net);
        return hit;
      }
      return (await net) || new Response('오프라인입니다', { status: 503 });
    })
  );
});
