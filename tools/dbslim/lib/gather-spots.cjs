'use strict'
// Optional, bench-only snapshot. Refresh registered gathering locations without
// updating loot links, rates, NPCs or any game-managed data.
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
const {ROOT,sha,readJSON}=require('./common.cjs')
const {readFolder}=require('./lua-reader.cjs')
const relative='inputs/gather-20261214.json'
const filename=path.join(ROOT,relative)
const hash='4be05bbccdc3a78f'
const bench=name=>readJSON(path.join(ROOT,'builds/enrichment-001',name+'.json'))
const gathering=k=>k==='mining'||k==='herbalism'

function pairs(row){
  const xy=Object.values(row||{})
  assert.equal(xy.length%2,0)
  assert(xy.every(n=>Number.isInteger(n)&&n>=0&&n<=1000))
  const result=new Set()
  for(let i=0;i<xy.length;i+=2)result.add(xy[i]*1001+xy[i+1])
  return [...result].sort((a,b)=>a-b)
}
const unpack=n=>[Math.floor(n/1001),n%1001]

function capture(folder){
  const base=readFolder(path.join(folder,'ForeverDB'),new Set(['obj','spm','umaa','umap','zbord']))
  const full=readFolder(path.join(folder,'ForeverDB_Full'),new Set(['spz','agrid','zbord']))
  assert.equal(base.meta.hash,hash)
  assert.equal(full.meta.hash,hash)
  const {build,classify}=require('../../resource-map-index/lib/projection.cjs')
  const {report,sourceRevision}=build({maps:'all'})
  const {sources}=bench('summary'), {locations}=bench('details'), {objectKinds}=bench('enrichment')
  const assignments=[...base.rows.umaa.keys()].map(i=>base.get('umaa',i))
  const old=readFolder(path.join(ROOT,'inputs/forever-71139-20261208/forever/ForeverDB'),new Set(['umaa']))
  const rows=[]
  for(const {id,area,name} of report.zones){
    const matches=assignments.filter(a=>a[1]===id)
    assert.equal(matches.length,1)
    const a=matches[0]
    assert.equal(a[3],area)
    assert.equal(base.get('umap',id)[1],name)
    assert.deepEqual(a,[...old.rows.umaa.keys()].map(k=>old.get('umaa',k)).find(v=>v[1]===id))
    const grid=full.get('agrid',a[2]),border=full.get('zbord',area)||base.get('zbord',area)
    assert.equal(border.ui,id)
    assert.equal(border.c,a[2])
    for(const [key,kind] of Object.entries(objectKinds)){
      if(!gathering(kind))continue
      const s=sources[key],ref='o'+s.id
      assert.equal(base.get('obj',s.id)[1],s.name)
      const before=pairs(locations[s.locationKey][id])
      const zone=pairs(full.get('spz',ref)?.[id])
      const extra=pairs(base.get('spm',ref)?.[id]).filter(n=>!zone.includes(n))
      if(!extra.length&&before.join()===zone.join()) continue
      assert(zone.length>=before.length,'Review reduced coverage '+key+'/'+id)
      const status=[...zone,...extra].map(n=>{
        const [rawX,rawY]=unpack(n)
        return classify({rawX,rawY,x:rawX/1000,y:rawY/1000},a,grid,border).status
      })
      rows.push({id,key,zone,extra,status})
    }
  }
  return JSON.stringify({hash,build:base.meta.build,sourceRevision,rows})+'\n'
}

// Called on a private copy of the checked source by both compilers.
function apply(summary,details,enrichment,inputs,classify,geometry){
  const bytes=fs.readFileSync(filename),snapshot=JSON.parse(bytes)
  assert.equal(sha(bytes),'1a36ef5760a22eeceaf3bf1baa8793352a9427d2a9a8e35fa5d52abc71474a04')
  assert.equal(snapshot.hash,hash)
  assert.equal(snapshot.sourceRevision,summary.meta.revision)
  inputs.push({path:relative,sha256:sha(bytes)})
  const audit=[],seen=new Set()
  const family=s=>enrichment.objectKinds['object:'+s.id]+'/'+s.name
  const sources=Object.entries(enrichment.objectKinds).filter(([,k])=>gathering(k)).map(([key])=>summary.sources[key])
  const locations=s=>details.locations[s.locationKey]
  const point=n=>{const [rawX,rawY]=unpack(n);return {rawX,rawY,x:rawX/1000,y:rawY/1000}}
  // First replace changed zone rows. Combining two editions double-counts moved spawns.
  for(const {id,key,zone,extra,status} of snapshot.rows){
    const s=summary.sources[key]
    assert(gathering(enrichment.objectKinds[key])&&s.locationKey===key)
    assert(!seen.has(id+'/'+key));seen.add(id+'/'+key)
    const geo=geometry(id)
    assert.deepEqual([...zone,...extra].map(n=>classify(point(n),...geo).status),status,'Changed terrain '+id+'/'+key)
    locations(s)[id]=zone.flatMap(unpack)
    s.zones[id]=zone.length
  }
  // Compare only physically retained points of the same named resource. Never
  // thin spz itself or let an excluded neighbour veto an in-zone observation.
  for(const {id,key,extra} of snapshot.rows){
    if(!extra.length)continue
    const s=summary.sources[key],geo=geometry(id),[a]=geo
    const existing=sources.filter(r=>family(r)===family(s)).flatMap(r=>pairs(locations(r)[id]))
      .map(point).filter(p=>classify(p,...geo).status==='retained')
    for(const n of extra){
      const p=point(n),c=classify(p,...geo)
      let result=c.status
      if(result==='retained'){
        const distance=q=>Math.hypot((p.rawX-q.rawX)*(a[12]-a[9])/1000,(p.rawY-q.rawY)*(a[11]-a[8])/1000)
        if(existing.some(q=>distance(q)<=40))result='near'
        else {
          existing.push(p)
          locations(s)[id].push(p.rawX,p.rawY)
          s.zones[id]++
        }
      }
      audit.push({id,key,x:p.rawX,y:p.rawY,result})
    }
  }
  return {hash,radiusYards:40,audit}
}
module.exports={apply}
if(require.main===module){
  assert(process.argv[2],'Supply the AddOns directory with both ForeverDB folders')
  const data=capture(process.argv[2])
  if(fs.existsSync(filename))assert.equal(sha(fs.readFileSync(filename)),sha(data))
  else fs.writeFileSync(filename,data,{flag:'wx'})
  console.log(relative,sha(data))
}
