#!/usr/bin/env python3
"""웹 빌드(build/web)에 앱 파일을 휴대폰에 저장해 두는 서비스 워커를 넣는다.

Flutter가 만드는 flutter_service_worker.js는 아무것도 저장하지 않고 스스로 꺼진다.
Flutter가 그 이름으로 등록하므로 같은 이름의 파일을 우리 것으로 바꿔 넣는다.
- 처음 열 때: 앱을 띄우는 데 꼭 필요한 파일을 미리 받아 둔다
- 그 뒤로는: 저장해 둔 파일을 먼저 쓰고 (인터넷 없이도 열린다), 다른 파일도 한 번 받으면 저장한다
- 새 버전을 올리면: 파일 내용이 바뀌어 이 파일도 바뀌고, 다음 실행 때 새 파일로 바꿔 받는다
"""
import hashlib
import json
import os
import sys

WEB = sys.argv[1] if len(sys.argv) > 1 else 'build/web'
# 캐시 이름 앞머리. 상용과 개발판(/dev/)은 같은 주소(origin)라 캐시 저장소를 같이 쓰므로 서로 지우지 않게 다르게 준다
PREFIX = sys.argv[2] if len(sys.argv) > 2 else 'knit-one-row-'

# 저장하지 않는 것: 디버그용 기호표, 소스 지도, 라이선스 전문, 아이폰 시작 그림, APK
SKIP_EXT = ('.symbols', '.map', '.apk')
SKIP_NAMES = ('NOTICES', 'flutter_service_worker.js')

# 처음 열 때 미리 받아 둘 것 (나머지는 쓰일 때 받아서 저장)
CORE = [
    'index.html', 'flutter_bootstrap.js', 'flutter.js', 'main.dart.js', 'manifest.json', 'version.json', 'favicon.png',
    'icons/Icon-192.png', 'icons/apple-touch-icon.png',
    'assets/AssetManifest.bin', 'assets/AssetManifest.bin.json', 'assets/FontManifest.json',
    'canvaskit/canvaskit.js', 'canvaskit/canvaskit.wasm',
    'assets/packages/pdfrx/assets/pdfium.wasm', 'assets/packages/pdfrx/assets/pdfium_client.js', 'assets/packages/pdfrx/assets/pdfium_worker.js',
]

h = hashlib.sha256()
files = []
for root, _, names in os.walk(WEB):
    for n in sorted(names):
        p = os.path.join(root, n)
        rel = os.path.relpath(p, WEB).replace(os.sep, '/')
        if rel.startswith('.git/') or n in SKIP_NAMES or n.endswith(SKIP_EXT) or rel.startswith('icons/splash/'):
            continue
        files.append(rel)
for rel in sorted(files):
    with open(os.path.join(WEB, rel), 'rb') as f:
        h.update(rel.encode() + b'\0' + f.read())
version = h.hexdigest()[:12]

core = [c for c in CORE if c in files]
core += sorted(f for f in files if f.startswith('assets/assets/fonts/') or f.startswith('assets/fonts/'))
missing = [c for c in CORE if c not in files]
if missing:
    print('미리 받을 파일 중 빌드에 없는 것:', missing)

sw = """'use strict';
// 앱 파일을 휴대폰에 저장해 두고 그 파일로 연다 (branding/sw.py가 빌드 때 만든다)
const PREFIX = '%(prefix)s';
const VERSION = PREFIX + '%(version)s';
const CORE = %(core)s;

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
""" % {'prefix': PREFIX, 'version': version, 'core': json.dumps(core, ensure_ascii=False)}

with open(os.path.join(WEB, 'flutter_service_worker.js'), 'w', encoding='utf-8') as f:
    f.write(sw)
print(f'서비스 워커: {version}, 미리 받기 {len(core)}개')
