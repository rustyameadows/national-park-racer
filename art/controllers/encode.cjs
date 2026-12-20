// Keep compressed, unannotated controller drawings in sync with the masters.
const fs = require('node:fs');
const path = require('node:path');
const sharp = require('sharp');
const src = path.join(__dirname, 'masters');
const out = path.join(__dirname, '../../web/ui/art/pads');
const write = process.argv[2] === '--write';
if (process.argv.length !== (write ? 3 : 2)) throw new Error('Usage: node encode.cjs [--write]');

async function encode() {
  const names = fs.readdirSync(src).filter(name => name.endsWith('.png')).sort();
  if (!names.length) throw new Error('Controller masters are missing');
  const orphans = new Set(fs.readdirSync(out).filter(name => name.endsWith('.webp')));
  const changed = [];
  for (const file of names) {
    const name = file.slice(0, -4) + '.webp';
    orphans.delete(name);
    const dest = path.join(out, name);
    const bytes = await sharp(path.join(src, file)).greyscale()
      .webp({quality: 86, effort: 5, preset: 'drawing'}).toBuffer();
    if (fs.existsSync(dest) && bytes.equals(fs.readFileSync(dest))) continue;
    changed.push(name);
    if (write) fs.writeFileSync(dest, bytes);
  }
  console.log('Checked', names.length, 'controller illustrations using sharp', sharp.versions.sharp);
  if (changed.length) console.log(write ? 'Updated' : 'Different', changed.join(', '));
  if (orphans.size) console.error('Missing PNG source', ...orphans);
  if (orphans.size || (!write && changed.length)) process.exitCode = 1;
}
encode().catch(error => { console.error(error); process.exitCode = 1; });
