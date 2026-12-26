// One tool call to the running driver.mjs; prints the reply as text.
//   node call.mjs <tool> '<json arguments>'     or     node call.mjs <tool> - < args.json
//   node call.mjs --quit                        stops the driver
// Images are not printed: take_screenshot with {"responseMode":"path_only"} prints the PNG's path.
// Wait for the reply at most WAITS seconds (default 120); MAXC caps the printed characters (default 8000).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const [tool, argText] = process.argv.slice(2);
const name = `${Date.now()}-${process.pid}.json`;
const inFile = path.join(here, 'io', 'in', name);
const outFile = path.join(here, 'io', 'out', name);
if (!fs.existsSync(path.join(here, 'io', 'ready'))) { console.error('driver.mjs is not running: start it first.'); process.exit(1); }

if (tool === '--quit') { fs.writeFileSync(inFile, JSON.stringify({ quit: true })); process.exit(0); }
let args = {};
if (argText === '-') args = JSON.parse(fs.readFileSync(0, 'utf8') || '{}');
else if (argText) args = JSON.parse(argText);

const t0 = Date.now();
fs.writeFileSync(inFile, JSON.stringify({ tool, args }));
const limit = (+process.env.WAITS || 120) * 1000;
while (!fs.existsSync(outFile) && Date.now() - t0 < limit) await new Promise(r => setTimeout(r, 100));
if (!fs.existsSync(outFile)) { console.log('No reply within the wait.'); process.exit(2); }
await new Promise(r => setTimeout(r, 50));

const r = JSON.parse(fs.readFileSync(outFile, 'utf8'));
const lines = [];
for (const c of r.result?.content ?? []) lines.push(c.type === 'text' ? c.text : `[${c.type}]`);
if (r.error) lines.push('ERROR ' + JSON.stringify(r.error));
console.log(`(${r._ms} ms${r.result?.isError ? ', the tool reported an error' : ''})`);
console.log(lines.join('\n').slice(0, +process.env.MAXC || 8000));
