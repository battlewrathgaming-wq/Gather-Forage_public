'use strict'
// Only create test packages under the caller's fresh staging directory.
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const generate = require('../generate.cjs')
const {literal} = generate
const {readJSON,sha,ROOT} = require('../../../dbslim/lib/common.cjs')
const {readFolder} = require('../../../dbslim/lib/lua-reader.cjs')

function encode(zone,points) {
  // No executable expressions or escaping rules. Reject unfamiliar field shapes.
  const keys = Object.keys(zone.sources)
  const ids = new Map(keys.map((k,i)=>[k,i+1]))
  const ref = key => {
    assert(ids.has(key))
    return ids.get(key)
  }
  const rate = value => value === null ? -1 : value
  const sources = keys.map(k=>{
    const s = zone.sources[k]
    assert(/^(npc|object):\d+$/.test(k) && k.startsWith(s.kind+':'))
    assert(!/[|;#]/.test(s.name))
    return [k,s.name,s.seen,points[k].join(',')].join('|')
  })
  const items = Object.entries(zone.items).map(([id,item])=>{
    const links = item.links.map(l=>[ref(l.key),l.method,rate(l.rate)].join(','))
    const methods = Object.entries(item.methods).map(([name,m])=>{
      assert(/^[a-z_]+$/.test(name))
      return [name,m.sources,m.positions,m.locations,rate(m.highest)].join(',')
    })
    const nodes = item.nodes.map(n=>{
      assert(!/[|;#~,]/.test(n.name+n.family+n.method))
      return [n.family,n.name,n.method,n.seen,n.keys.map(ref).join(':')].join(',')
    })
    return [id,links.join('~'),methods.join('~'),nodes.join('~')].join('|')
  })
  return sources.join(';')+'#'+items.join(';')
}

// Partition adjacent maps into contiguous bands. Minimize largest payload by bytes.
function partition(entries,count) {
  const sums = [0]
  for (const e of entries) sums.push(sums.at(-1)+Buffer.byteLength(e.text))
  const costs = Array.from({length:count+1},()=>Array(entries.length+1).fill(Infinity))
  const cuts = costs.map(()=>[])
  costs[0][0] = 0
  for (let k=1;k<=count;k++) {
    for (let j=k;j<=entries.length;j++) {
      for (let i=k-1;i<j;i++) {
        const size = Math.max(costs[k-1][i],sums[j]-sums[i])
        if (size<costs[k][j]) {
          costs[k][j]=size
          cuts[k][j]=i
        }
      }
    }
  }
  const groups=[]
  let end=entries.length
  for (let k=count;k>0;k--) {
    const i=cuts[k][end]
    groups.unshift(entries.slice(i,end))
    end=i
  }
  assert.equal(end,0)
  return groups
}

function regions(root,entries) {
  const files = readJSON(path.join(root,'manifest.json')).inputs.filter(f=>f.path.includes('/ForeverDB/'))
  for (const f of files) assert.equal(sha(fs.readFileSync(path.join(ROOT,f.path))),f.sha256)
  const base = readFolder(path.dirname(path.join(ROOT,files[0].path)),new Set(['umaa','umap']))
  const areas = [...base.rows.umaa.keys()].map(k=>base.get('umaa',k))
  const continents = [1414,1415].map(parent=>entries.filter(e=>base.get('umap',e.id)[2]===parent))
  const island = entries.filter(e=>base.get('umap',e.id)[2]===947)
  assert.deepEqual(island.map(e=>e.id),[2521])
  const latitude = e=>{
    const a = areas.find(x=>x[1]===e.id)
    return a[8]+a[11]
  }
  for (const group of continents) group.sort((a,b)=>latitude(b)-latitude(a)||a.id-b.id)
  const bytes = group=>group.reduce((n,e)=>n+Buffer.byteLength(e.text),0)
  return count=>{
    if (count===1) return [entries]
    if (count===entries.length) return entries.map(e=>[e])
    const groups = continents.flatMap(group=>partition(group,count/2))
    // Zephras Isle has only a world parent. Packaging never changes map identity.
    groups.reduce((a,b)=>bytes(a)<=bytes(b)?a:b).push(...island)
    assert.deepEqual(groups.flat().map(e=>e.id).sort((a,b)=>a-b),entries.map(e=>e.id))
    return groups
  }
}

module.exports = function build(dir,root=path.resolve(__dirname,'../../builds/forever-001')) {
  const {revision} = generate(dir,root) // verifies frozen input and prepares the reference tables
  const index = readJSON(path.join(root,'index.json'))
  const entries = Object.keys(index.zones).map(Number).sort((a,b)=>a-b).map(id=>{
    const z = readJSON(path.join(root,'zones',id+'.json'))
    const {points} = readJSON(path.join(root,'positions',id+'.json'))
    const direct = fs.readFileSync(path.join(dir,'packed'+id+'.lua'),'utf8').slice('return '.length).trim()
    return {id, direct, text:literal(encode(z,points))}
  })
  const variants = {}, byRegion = regions(root,entries)
  for (const [layout,n] of Object.entries({direct:48,tables:4,one:1,two:2,four:4,eight:8})) {
    const compact = layout !== 'direct' && layout !== 'tables'
    const groups = byRegion(n)
    const owners = {}, sizes = []
    const folder = path.join(dir,layout)
    fs.mkdirSync(folder)
    for (const [i,group] of groups.entries()) {
      const name = 'GatherNext_BenchZones'+(i+1)
      const addon = path.join(folder,name)
      fs.mkdirSync(addon)
      const maps = group.map(e=>{
        owners[e.id] = name
        return '['+e.id+']='+(compact?e.text:e.direct)
      }).join(',\n')
      const src = 'local name = ...\n_G[name.."_Data"]={revision="'+revision+'",maps={\n'+maps+'\n}}\n'
      fs.writeFileSync(path.join(addon,'Data.lua'),src)
      fs.writeFileSync(path.join(addon,name+'.toc'),
        '## Interface: 16001\n## Title: Forager packaging test '+(i+1)+'\n## LoadOnDemand: 1\nData.lua\n')
      sizes.push(Buffer.byteLength(src))
    }
    const config = {revision,owners,compact,zones:index.zones,count:n}
    fs.writeFileSync(path.join(folder,'config.lua'),'return '+literal(config)+'\n')
    variants[layout] = {sizes,groups:groups.map(g=>g.map(e=>e.id))}
  }
  return {revision,variants}
}
