import http from 'node:http';

const durationSeconds = Number(process.argv[2] ?? 120);
const concurrency = Number(process.argv[3] ?? 32);
const target = new URL(process.env.ZENTRA_LOAD_URL ?? 'http://127.0.0.1:8080/');

if (!Number.isInteger(durationSeconds) || durationSeconds < 10 || durationSeconds > 180) {
  throw new Error('La duración debe ser un entero entre 10 y 180 segundos.');
}
if (!Number.isInteger(concurrency) || concurrency < 1 || concurrency > 64) {
  throw new Error('La concurrencia debe ser un entero entre 1 y 64.');
}
if (target.protocol !== 'http:' || !['localhost', '127.0.0.1'].includes(target.hostname)) {
  throw new Error('Esta prueba está limitada a la demo HTTP en localhost.');
}

const preflight = await fetch(target);
if (!preflight.ok || !(await preflight.text()).includes('Catálogo de zapatillas')) {
  throw new Error('La dirección no responde con el catálogo de Zentra. No se iniciará la carga.');
}

const agent = new http.Agent({ keepAlive: true, maxSockets: concurrency });
const started = Date.now();
const deadline = started + durationSeconds * 1000;
let successful = 0;
let failed = 0;

function requestOnce() {
  return new Promise((resolve) => {
    let settled = false;
    const finish = (ok) => {
      if (settled) return;
      settled = true;
      if (ok) successful += 1;
      else failed += 1;
      resolve();
    };
    const request = http.get(target, { agent }, (response) => {
      response.resume();
      response.once('end', () => finish(response.statusCode === 200));
      response.once('error', () => finish(false));
    });
    request.setTimeout(5000, () => request.destroy(new Error('Tiempo de espera agotado')));
    request.once('error', () => finish(false));
  });
}

console.log(JSON.stringify({ target: target.href, durationSeconds, concurrency }));
const progress = setInterval(() => {
  console.log(JSON.stringify({ elapsedSeconds: Math.round((Date.now() - started) / 1000), successful, failed }));
}, 10000);

try {
  await Promise.all(Array.from({ length: concurrency }, async () => {
    while (Date.now() < deadline) await requestOnce();
  }));
} finally {
  clearInterval(progress);
  agent.destroy();
}

console.log(JSON.stringify({ completed: true, successful, failed, elapsedSeconds: Math.round((Date.now() - started) / 1000) }));
if (failed > 0) process.exitCode = 1;
