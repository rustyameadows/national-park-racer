// Use the original sampled Region rather than porting calculations into the test.
import { world, sample } from '../../web/gpu/build/world-sample.mjs'
import { readFileSync } from 'node:fs'
const w = world('JOTR')
const {stops} = JSON.parse(readFileSync(process.argv[2]))
if (stops.length !== 25) throw Error('Need all 25 regional starts')
const extra = [[14431,3037.5],[14623.25,2818.75],[33265.99,29767.91],
  [9264.04,1703.54],[10607.96,1800],[10608.04,1800],[12391.49,-7024.88],
  [12741.7,-6489.5],[34579,36630],[768,-64],[1152,-304]]
const sites = stops.concat(extra.map(([x,z],i)=>({x,z,i:i+25,name:'Seam or structure '+i,heading:0})))
const rows = []
for (const {x,z,i,name,heading} of sites) {
  await w.prepare(x,z)
  const points = []
  for (let a=-7;a<=7;a++) for (let b=-7;b<=7;b++) {
    const u=x+1.31*a, v=z+1.47*b
    const s = sample(w.region,u,v)
    if (s.source.endsWith('-walk')) continue
    s.cx = w.region.push(u,v,.42,s.y+.12,.05)
    s.cz = w.region.clipZ
    points.push(s)
  }
  rows.push({x,z,i,name,heading,points})
}
process.stdout.write(JSON.stringify(rows))
