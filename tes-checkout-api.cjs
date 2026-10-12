require('dotenv').config();
const { spawn } = require('child_process');

const server = spawn('node_modules\\.bin\\tsx.cmd', ['src/index.ts'], {
  shell: true,
  env: { ...process.env },
  stdio: ['ignore', 'pipe', 'pipe'],
});
let out = '';
server.stdout.on('data', (d) => { out += d.toString(); });
server.stderr.on('data', (d) => { out += d.toString(); });

async function waitForServer() {
  for (let i = 0; i < 40; i++) {
    try {
      const r = await fetch('http://localhost:3000/');
      if (r.ok) return true;
    } catch { /* retry */ }
    await new Promise((r) => setTimeout(r, 500));
  }
  return false;
}

async function main() {
  const up = await waitForServer();
  if (!up) {
    console.error('SERVER TIDAK NAIK:\n' + out);
    server.kill();
    process.exit(1);
  }

  const loginRes = await fetch('http://localhost:3000/api/v1/auth/login', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: 'siti@mail.com', password: 'rahasia123' }),
  });
  const loginJson = await loginRes.json();
  console.log('LOGIN:' + loginRes.status + ' ' + JSON.stringify(loginJson).slice(0, 200));
  const token = loginJson.data && loginJson.data.token;
  if (!token) {
    console.error('LOGIN GAGAL, hentikan tes');
    server.kill();
    process.exit(1);
  }

  const cases = [
    { name: 'valid (alat 1 x1)', body: { barang: [{ alat_id: 1, jumlah: 1 }] } },
    { name: 'stok kurang (alat 7, stok 0)', body: { barang: [{ alat_id: 7, jumlah: 1 }] } },
    { name: 'alat tidak ada (999)', body: { barang: [{ alat_id: 999, jumlah: 1 }] } },
  ];
  for (const c of cases) {
    const r = await fetch('http://localhost:3000/api/v1/pembelian', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + token },
      body: JSON.stringify(c.body),
    });
    const j = await r.json();
    console.log(c.name + ' -> ' + r.status + ' ' + JSON.stringify(j));
  }

  server.kill();
  process.exit(0);
}

main().catch((e) => { console.error('FATAL:' + e.message); server.kill(); process.exit(1); });
