// Run against the production worker's decoders. This oracle doesn't use Swift
// code or a second copy of the terrain algorithm. No game server or GPU needed.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gunzipSync } from 'node:zlib';
import { createHash } from 'node:crypto';
import { unpack as unshuffle } from '../../web/gpu/runtime/unpack.js';
import { unpack, bilinear, District } from '../../web/gpu/runtime/land.js';
import { heights, read } from '../../web/gpu/runtime/keys.js';

const root = process.argv[2];
const manifest = name => JSON.parse(readFileSync(join(root, name + '.json')));
function load({size, chunks, steps}) {
  if (!Number.isSafeInteger(size) || size < 1 || size > 8388608) throw Error('Unexpected height block size');
  const bytes = new Uint8Array(size);
  let cursor = 0;
  for (const [i, [path, offset, n, width, packed, digest]] of chunks.entries()) {
    if (!/^pages\/[a-f0-9]{24}\.bin$/.test(path) || offset !== cursor || n*width > size - offset)
      throw Error('Unexpected terrain page ' + path);
    const file = readFileSync(join(root, path));
    if (file.length !== packed || createHash('sha256').update(file).digest('hex') !== digest)
      throw Error('Damaged terrain page ' + path);
    unshuffle(gunzipSync(file, { maxOutputLength: n*width }), bytes, offset, n, width, steps?.[i]);
    cursor += n*width;
  }
  if (cursor !== size) throw Error('Incomplete terrain page');
  return bytes;
}

const result = {};
function probe(key, grid, x0, z0, step, sample) {
  const {q, c, cover, land, width} = grid;
  const hash = createHash('sha256').update(q);
  for (const channel of [c, cover, land]) if (channel) hash.update(channel);
  const lastX = width - 1, lastZ = q.length / width - 1;
  // Include both sides of row boundaries, the centre and non-grid positions.
  const samples = [[0,0],[lastX-0.125,0.625],[0.875,lastZ-0.375],
                   [lastX/2,lastZ/2],[lastX*0.35123,lastZ*0.62813]].map(([u,v]) => {
    const x = x0 + u*step, z = z0 + v*step;
    return [x,z,sample ? sample(x,z) : bilinear(q,width,u,v)];
  });
  result[key] = {digest:hash.digest('hex'), samples};
}
for (const code of ['JOTR','OLYM','YOSE']) {
  const meta = manifest(code + '-region');
  const [x0,z0,width] = meta.bounds;
  const base = unpack(load(meta.files.ridges), width/meta.coarse+1);
  probe(code+'.ridges',base,x0,z0,meta.coarse,(x,z) => District.prototype.baseY.call({base,x0,z0},x,z));
  for (const [kind,step] of [['cells',8],['horizon',32]]) {
    const columns = width/(256*step);
    for (const [index, spec] of Object.entries(meta[kind])) {
      const x = x0 + index%columns * 256*step, z = z0 + Math.floor(index/columns) * 256*step;
      probe(code+'.'+kind+'.'+index,unpack(load(spec),257),x,z,step);
    }
  }
  for (const spec of manifest(code+'-kit').heights) {
    const grid = heights(spec,load(spec.files));
    probe(code+'.'+spec.name,grid,spec.x,spec.z,spec.step,(x,z) => read(grid,x,z));
  }
}
process.stdout.write(JSON.stringify(result));
