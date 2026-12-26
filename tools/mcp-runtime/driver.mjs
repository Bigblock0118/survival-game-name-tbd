// Starts godot-mcp-runtime over stdio and runs the jobs that call.mjs drops in io/in/.
// Run it in the background from the folder setup.sh made:  GODOT_PATH=<godot console exe> node driver.mjs
// It answers the server's two "are you sure" prompts (launch the project, run a script) with yes,
// so run it only on the throwaway clone that setup.sh made (docs: .claude/skills/run-game-mcp).
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const inDir = path.join(here, 'io', 'in');
const outDir = path.join(here, 'io', 'out');
fs.mkdirSync(inDir, { recursive: true });
fs.mkdirSync(outDir, { recursive: true });
if (!process.env.GODOT_PATH) { console.error('Set GODOT_PATH to the Godot 4.8 console executable.'); process.exit(1); }

const server = path.join(here, 'node_modules', 'godot-mcp-runtime', 'dist', 'index.js');
const child = spawn(process.execPath, [server], { env: process.env, stdio: ['pipe', 'pipe', 'pipe'] });
const log = fs.createWriteStream(path.join(here, 'io', 'server.log'), { flags: 'a' });
child.stderr.on('data', d => log.write(d));

let buf = '';
let nextId = 0;
const pending = new Map();
child.stdout.on('data', d => {
  buf += d;
  let i;
  while ((i = buf.indexOf('\n')) >= 0) {
    const line = buf.slice(0, i).trim();
    buf = buf.slice(i + 1);
    if (!line) continue;
    let m;
    try { m = JSON.parse(line); } catch { log.write('NOT JSON: ' + line + '\n'); continue; }
    if (m.id !== undefined && pending.has(m.id) && (m.result !== undefined || m.error)) {
      pending.get(m.id)(m);
      pending.delete(m.id);
    } else if (m.method && m.id !== undefined) {
      log.write('SERVER ASKED: ' + line + '\n');
      const result = m.method === 'elicitation/create' ? { action: 'accept', content: { confirm: true } } : {};
      child.stdin.write(JSON.stringify({ jsonrpc: '2.0', id: m.id, result }) + '\n');
    } else {
      log.write('NOTE: ' + line + '\n');
    }
  }
});

const rpc = (method, params) => new Promise(resolve => {
  const id = ++nextId;
  pending.set(id, resolve);
  child.stdin.write(JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n');
});

await rpc('initialize', { protocolVersion: '2025-06-18', capabilities: { elicitation: { form: {} } }, clientInfo: { name: 'mcp-runtime-driver', version: '1' } });
child.stdin.write(JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' }) + '\n');
fs.writeFileSync(path.join(here, 'io', 'ready'), String(Date.now()));
console.log('ready');

const seen = new Set();
setInterval(async () => {
  for (const f of fs.readdirSync(inDir).sort()) {
    if (seen.has(f)) continue;
    seen.add(f);
    const job = JSON.parse(fs.readFileSync(path.join(inDir, f), 'utf8'));
    if (job.quit) { child.kill(); process.exit(0); }
    const t0 = Date.now();
    const r = job.method ? await rpc(job.method, job.params || {}) : await rpc('tools/call', { name: job.tool, arguments: job.args || {} });
    r._ms = Date.now() - t0;
    fs.writeFileSync(path.join(outDir, f), JSON.stringify(r));
  }
}, 150);
