// Independent codec fixtures. Run with node apple/Tests/reference-pages.mjs.
import { readFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { load } from '../../web/gpu/build/world-sample.mjs'

for (const name of ['JOTR-skull','JOTR-region','JOTR-kit']) {
  const bytes=readFileSync(new URL('../../web/gpu/bundles/'+name+'.json', import.meta.url))
  const source=createHash('sha256').update(bytes).digest('hex')
  const decoded=createHash('sha256')
  function visit(value) {
    if (Array.isArray(value)) value.forEach(visit)
    else if (value && typeof value === 'object') {
      if ('size' in value && 'chunks' in value) decoded.update(load(value))
      else Object.keys(value).sort().forEach(k=>visit(value[k]))
    }
  }
  visit(JSON.parse(bytes))
  console.log('        "'+source+'": "'+decoded.digest('hex')+'",')
}
