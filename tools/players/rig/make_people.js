// Turns people_shapes.json into Blockbench projects and .glb files, in the
// web version of Blockbench run by a browser without a window.
//
//   node tools/players/rig/make_people.js            build both from the shapes
//   node tools/players/rig/make_people.js --export   only export the .glb files
//       again from the .bbmodel files, after they were changed by hand
//
// Needs Playwright with Chromium and web.blockbench.net. The projects are
// tools/players/rig/people_*.bbmodel, the models the game loads are
// assets/models/people/people_*.glb. A project opens in Blockbench as it is:
// every layer is a mesh on the armature "people", only the body and the first
// clothes shown.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const HERE = __dirname;
const ROOT = path.resolve(HERE, '../../..');
const OUT = path.join(ROOT, 'assets/models/people');
const SHEET = path.join(ROOT, 'assets/textures/player/player_sheet.png');
const SHOWN = ['body', 'loincloth', 'bra', 'tunic_fibre', 'tie_cord', 'leggings_fibre', 'wraps_fibre', 'head_average', 'nose_straight', 'brow_straight', 'hair_short'];
// How each slot is tinted in Blockbench, so the layers can be told apart
// there. The game puts its own materials on by the slot's name.
const TINTS = {
	skin: [240, 190, 150], face: [240, 190, 150], hair: [110, 78, 52], stubble: [150, 116, 90], cloth: [200, 184, 140], trim: [160, 146, 112],
	cord: [205, 170, 115], knot: [110, 74, 44], braid: [140, 92, 56], lace: [120, 82, 54], band: [130, 92, 62], hide: [170, 118, 78],
	dark: [120, 82, 54], thong: [120, 82, 54], fur: [190, 182, 168], bone: [225, 214, 184], cape: [190, 178, 112], edge: [120, 84, 54], over: [140, 98, 66],
};

const PAINTED = ['skin', 'face', 'cloth', 'hide', 'over'];

// Runs in the page: the shapes as an armature with one mesh a piece.
async function build({ shape, name, sheet, tints, painted, shown, size }) {
	let s = 1;   // the same names every time, so a rebuilt file changes only where the shapes did
	for (const c of name) s = (s * 31 + c.charCodeAt(0)) >>> 0;
	Math.random = () => { s = (s + 0x6D2B79F5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
	newProject(Formats.free);
	Project.name = name;
	Project.texture_width = Project.texture_height = size;
	const img = new Image();
	await new Promise((ok, bad) => { img.onload = ok; img.onerror = bad; img.src = sheet; });
	const slots = {};
	for (const slot of new Set(shape.pieces.flatMap(p => p.faces.map(f => f[0])))) {
		// The painted sheet at half size where a slot has paint, else a plain tint.
		const c = document.createElement('canvas');
		c.width = c.height = painted.includes(slot) ? size / 2 : 16;
		const g = c.getContext('2d');
		if (painted.includes(slot)) g.drawImage(img, 0, 0, c.width, c.height);
		else { g.fillStyle = '#fff'; g.fillRect(0, 0, 16, 16); }
		g.globalCompositeOperation = 'multiply';
		g.fillStyle = `rgb(${tints[slot] || [200, 200, 200]})`;
		g.fillRect(0, 0, size, size);
		const t = new Texture({ name: slot }).fromDataURL(c.toDataURL());
		t.uv_width = t.uv_height = size;
		t.add(false);
		slots[slot] = t.uuid;
	}
	const arm = new Armature({ name: 'people' }).addTo().init();
	const bones = {};
	for (const [n, parent, at, turn] of shape.bones)
		bones[n] = new ArmatureBone({ name: n, origin: at.map(v => v * 16), rotation: turn, length: 2, width: 1, connected: false }).addTo(parent ? bones[parent] : arm).init();
	for (const p of shape.pieces) {
		const m = new Mesh({ name: p.name, vertices: {} });
		m.shading = 'flat';
		const keys = m.addVertices(...p.verts.map(v => v[0].map(k => k * 16)));
		for (const [slot, ids, uvs] of p.faces) {
			// Blockbench winds a face the other way round from these shapes.
			const order = ids.map((_, i) => ids.length - 1 - i);
			const uv = {};
			order.forEach(i => { uv[keys[ids[i]]] = uvs[i]; });
			m.addFaces(new MeshFace(m, { vertices: order.map(i => keys[ids[i]]), uv, texture: slots[slot] }));
		}
		m.addTo(arm).init();
		p.verts.forEach((v, i) => { for (const b in v[1]) bones[b].setVertexWeight(m, keys[i], v[1][b]); });
		m.visibility = shown.includes(p.name);
	}
	Canvas.updateAll();
	const project = Codecs.project.compile({});
	return typeof project === 'string' ? project : JSON.stringify(project);
}

// Runs in the page: the open project as .glb, base64.
async function exportGlb() {
	const out = await Codecs.gltf.compile({ encoding: 'binary', scale: 16, embed_textures: true, armature: false, animations: false });
	const bytes = new Uint8Array(out);
	let s = '';
	for (let i = 0; i < bytes.length; i += 32768) s += String.fromCharCode(...bytes.subarray(i, i + 32768));
	return btoa(s);
}

// The exporter leaves materials without names and stores every picture. The
// game needs only the slot's name, which is the picture's, so name the
// materials and leave the pictures and their bytes out.
function slim(glb) {
	const jn = glb.readUInt32LE(12);
	const doc = JSON.parse(glb.subarray(20, 20 + jn).toString());
	const bin = glb.subarray(28 + jn);
	doc.materials.forEach(m => {
		const tex = doc.textures[m.pbrMetallicRoughness.baseColorTexture.index];
		m.name = tex.name || doc.images[tex.source].name;
		delete m.pbrMetallicRoughness.baseColorTexture;
		m.alphaMode = 'OPAQUE';
		delete m.alphaCutoff;
		m.doubleSided = false;
	});
	// One material a slot, however many meshes use it.
	const first = {}, to = doc.materials.map((m, i) => (first[m.name] = first[m.name] ?? i));
	const kept = Object.values(first);
	doc.meshes.forEach(m => m.primitives.forEach(p => { p.material = kept.indexOf(to[p.material]); }));
	doc.materials = kept.map(i => doc.materials[i]);
	delete doc.textures; delete doc.images; delete doc.samplers;
	const used = new Set(doc.accessors.map(a => a.bufferView));
	const views = [], map = {}, parts = [];
	let at = 0;
	doc.bufferViews.forEach((v, i) => {
		if (!used.has(i)) return;
		const b = bin.subarray(v.byteOffset || 0, (v.byteOffset || 0) + v.byteLength);
		const pad = (4 - (b.length % 4)) % 4;
		map[i] = views.length;
		views.push({ ...v, byteOffset: at });
		parts.push(b, Buffer.alloc(pad));
		at += b.length + pad;
	});
	doc.accessors.forEach(a => { a.bufferView = map[a.bufferView]; });
	doc.bufferViews = views;
	doc.buffers = [{ byteLength: at }];
	let text = Buffer.from(JSON.stringify(doc));
	text = Buffer.concat([text, Buffer.alloc((4 - (text.length % 4)) % 4, 0x20)]);
	const head = Buffer.alloc(20), mid = Buffer.alloc(8);
	head.write('glTF'); head.writeUInt32LE(2, 4); head.writeUInt32LE(28 + text.length + at, 8);
	head.writeUInt32LE(text.length, 12); head.write('JSON', 16);
	mid.writeUInt32LE(at, 0); mid.write('BIN\0', 4);
	return Buffer.concat([head, text, mid, ...parts]);
}

(async () => {
	const only = process.argv.includes('--export');
	fs.mkdirSync(OUT, { recursive: true });
	const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
	const shapes = only ? null : JSON.parse(fs.readFileSync(path.join(HERE, 'people_shapes.json')));
	const size = JSON.parse(fs.readFileSync(path.join(ROOT, 'data/player_sheet.json'))).size;
	const sheet = 'data:image/png;base64,' + fs.readFileSync(SHEET).toString('base64');
	for (const name of ['people_male', 'people_female']) {
		const page = await browser.newPage();
		page.on('pageerror', e => console.log(name, 'page error', String(e).slice(0, 300)));
		await page.goto('https://web.blockbench.net/', { waitUntil: 'domcontentloaded', timeout: 60000 });
		await page.waitForFunction(() => window.Codecs && Codecs.gltf && window.Formats && Formats.free && window.ArmatureBone, { timeout: 60000 });
		const file = path.join(HERE, name + '.bbmodel');
		if (only)
			await page.evaluate(t => { newProject(Formats.free); Codecs.project.parse(JSON.parse(t), 'people.bbmodel'); }, fs.readFileSync(file, 'utf8'));
		else
			fs.writeFileSync(file, await page.evaluate(build, { shape: shapes[name], name, sheet, tints: TINTS, painted: PAINTED, shown: SHOWN, size }));
		const glb = slim(Buffer.from(await page.evaluate(exportGlb), 'base64'));
		fs.writeFileSync(path.join(OUT, name + '.glb'), glb);
		console.log(name, (fs.statSync(file).size / 1024).toFixed(0), 'KB project,', (glb.length / 1024).toFixed(0), 'KB glb');
		await page.close();
	}
	await browser.close();
})().catch(e => { console.log('failed:', String(e).slice(0, 900)); process.exit(1); });
