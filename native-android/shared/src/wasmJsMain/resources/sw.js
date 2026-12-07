const CACHE = 'ft-cmp-v2';
const ASSETS = [
  './',
  './index.html',
  './fitnesstrainer.js',
  './data/exercises.seed.json',
  './data/styles.json',
  './data/splits.json',
  './data/equipment.json',
  './data/benchmarks.json',
  './data/landmarks.json',
  './data/mobility-flows.json',
  './data/static_programs.json'
];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll(ASSETS)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (e) => {
  e.waitUntil(self.clients.claim());
});

self.addEventListener('fetch', (e) => {
  e.respondWith(caches.match(e.request).then((hit) => hit || fetch(e.request)));
});
