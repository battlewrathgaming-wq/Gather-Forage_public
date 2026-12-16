'use strict'
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const {sha, ROOT} = require('../dbslim/lib/common.cjs')
const {readFolder} = require('../dbslim/lib/lua-reader.cjs')
const {kindFor, validateEnrichment} = require('../dbslim/lib/enrichment.cjs')
const {build, classify} = require('../resource-map-index/lib/projection.cjs')
const methods = ['drop', 'skinning', 'object']
const read = p => JSON.parse(fs.readFileSync(p, 'utf8'))
const numeric = (a,b) => a-b

function inputs() {
  // Reuse the overview's checked map set, including its exclusions. Never infer
  // zone eligibility from the presence of herbs or the player's current zone.
  const {report, sourceRevision} = build({maps:'all'})
  const dir = path.join(ROOT,'builds/enrichment-001')
  const manifest = read(path.join(dir,'build-manifest.json'))
  function load(name) {
    const buf = fs.readFileSync(path.join(dir,name))
    assert.equal(sha(buf),manifest.files.find(f=>f.path===name).sha256,name)
    return JSON.parse(buf)
  }
  const summary=load('summary.json'), catalogue=load('catalogue.json')
  const details=load('details.json'), enrichment=load('enrichment.json')
  assert.equal(sourceRevision,summary.meta.revision)
  assert.deepEqual(summary.meta,catalogue.meta)
  assert.deepEqual(summary.meta,details.meta)
  validateEnrichment(enrichment,summary)
  const src = path.join(ROOT,'inputs/forever-71139-20261208/forever')
  const base = readFolder(path.join(src,'ForeverDB'), new Set(['umaa','zbord']))
  const full = readFolder(path.join(src,'ForeverDB_Full'),new Set(['agrid','zbord']))
  const assignments = [...base.rows.umaa.keys()].map(id=>base.get('umaa',id))
  const geometry = new Map()
  for (const {id,area} of report.zones) {
    const a = assignments.find(row=>row[1]===id)
    assert.equal(a[3],area)
    geometry.set(id,[a,full.get('agrid',a[2]),full.get('zbord',area)||base.get('zbord',area)])
  }
  const provenance=[...report.inputs,{path:'builds/enrichment-001/catalogue.json',
    sha256:manifest.files.find(f=>f.path==='catalogue.json').sha256}]
  return {summary,catalogue,details,enrichment,geometry,report,provenance}
}

function associations(summary,enrichment) {
  const byKey = new Map()
  for (const [id,item] of Object.entries(summary.items)) {
    for (const raw of methods) {
      const row=item.methods[raw]
      if (!row) continue
      // Rates are positional in the unfiltered source list. Bind before culling.
      const rates=enrichment.rates[id][raw]
      assert.equal(rates.length,row.sourceKeys.length)
      row.sourceKeys.forEach((key,i)=>{
        const s=summary.sources[key]
        assert.equal(key,s.type+':'+s.id)
        assert.equal(s.type,raw==='object'?'object':'npc')
        const method=kindFor(key,raw,enrichment)
        if (!byKey.has(key)) byKey.set(key,[])
        byKey.get(key).push({id:Number(id),method,rate:rates[i]||null})
      })
    }
  }
  return byKey
}

function projectMap(id, geometry, summary, details, byKey, excluded) {
  const [a,grid,border]=geometry
  const zone={id,name:summary.zones[id].name,width:a[12]-a[9],height:a[11]-a[8],sources:{},items:{}}
  const points={}, counts={input:0,retained:0,outside:0,quarantined:0}
  for (const [key,links] of byKey) {
    const source=summary.sources[key]
    const flat=details.locations[source.locationKey]?.[id] || []
    assert.equal(flat.length,2*(source.zones[id]||0),key)
    if (!flat.length) continue
    const kept=[]
    for (let i=0;i<flat.length;i+=2) {
      const rawX=flat[i],rawY=flat[i+1]
      const p={rawX,rawY,x:rawX/1000,y:rawY/1000}
      const {status,reason}=classify(p,a,grid,border)
      counts.input++
      counts[status]++
      if (status==='retained') kept.push(rawX*1001+rawY)
      else excluded.push([id,key,rawX,rawY,status,reason||'outside_zone'])
    }
    if (!kept.length) continue
    assert.equal(new Set(kept).size,kept.length,'Duplicate source point '+key)
    points[key]=kept.sort(numeric)
    zone.sources[key]={name:source.name,kind:source.type,seen:kept.length}
    for (const {id:itemID,method,rate} of links) {
      const item=zone.items[itemID] ||= {links:[]}
      item.links.push({key,method,rate})
    }
  }
  assert.equal(counts.input,counts.retained+counts.outside+counts.quarantined)
  return {zone,points,counts}
}

// A single source can have several methods and several materials. Keep all
// rate-bearing links. Only reviewed gathering identities can share a family.
function summarize(item, sources, points) {
  const keys=new Set(), pins=new Set(), typed=new Set(), nodePoints=new Set()
  const families=new Map(), groups=new Map()
  let highest=null, positions=0
  for (const {key,method,rate} of item.links) {
    const {name,kind,seen}=sources[key]
    const node=method==='mining'||method==='herbalism'
    const family=node ? method+':'+encodeURIComponent(name) : null
    if (family && !families.has(family)) families.set(family,{family,name,method,keys:[],pins:new Set()})
    if (!groups.has(method)) groups.set(method,{sources:0,positions:0,pins:new Set(),highest:null})
    const group=groups.get(method)
    group.sources++
    group.positions+=seen
    if (family) families.get(family).keys.push(key)
    if (rate!==null) {
      highest=Math.max(highest||0,rate)
      group.highest=Math.max(group.highest||0,rate)
    }
    if (!keys.has(key)) positions+=seen
    keys.add(key)
    for (const p of points[key]) {
      group.pins.add(p)
      if (family) { families.get(family).pins.add(p); nodePoints.add(p) }
      pins.add(p)
      typed.add(kind+'/'+p)
    }
  }
  item.nodes=[...families.values()].map(({pins,...row})=>({...row,seen:pins.size}))
    .sort((a,b)=>b.seen-a.seen||a.family.localeCompare(b.family,'en'))
  item.methods=Object.fromEntries([...groups].map(([k,{pins,...row}])=>[k,{...row,locations:pins.size}]))
  return {sources:keys.size,positions,locations:pins.size,sites:typed.size,highest,nodeLocations:nodePoints.size}
}

function compile({spots=false}={}) {
  const {summary,catalogue,details,enrichment,geometry,report,provenance}=inputs()
  const supplement=spots&&require('../dbslim/lib/gather-spots.cjs').apply(summary,details,enrichment,provenance,classify,id=>geometry.get(id))
  const byKey=associations(summary,enrichment)
  const files=new Map(), excluded=[], multi=[], aliases=[], used=new Set()
  const meta={schema:1,provider:'slim',sourceRevision:summary.meta.revision,
    enrichmentRevision:enrichment.meta.revision,classificationRevision:enrichment.meta.classificationRevision,
    policy:report.policy,coordinateScale:1000,rateScale:10000,locale:summary.meta.locale,credit:summary.meta.credit}
  if(supplement)meta.gathering={hash:supplement.hash,radiusYards:supplement.radiusYards,input:provenance.at(-1).sha256}
  const index={zones:{},items:{}}
  for (const [id,item] of Object.entries(catalogue.items)) {
    index.items[id]={name:item.name,zones:{},coverage:item.coverage,methods:item.acquisitionMethods}
  }
  const rawItems=new Set(), possible=new Set(), skipped=[...report.skipped]
  for (const [key,links] of byKey) for (const {id} of links) {
    possible.add(id)
    if (Object.keys(summary.sources[key].zones).length) rawItems.add(id)
  }
  for (const [id,z] of Object.entries(summary.zones)) {
    if (z.mapType!==3) skipped.push({id:Number(id),name:z.name,reason:'map_type_'+z.mapType})
  }
  const maps=[], totals={input:0,retained:0,outside:0,quarantined:0}
  const breakdown=[]
  for (const [id,geo] of geometry) {
    const {zone,points,counts}=projectMap(id,geo,summary,details,byKey,excluded)
    for (const k of Object.keys(totals)) totals[k]+=counts[k]
    const {name,width,height}=zone
    index.zones[id]={name,width,height}
    Object.keys(points).forEach(k=>used.add(k))
    for (const [itemID,item] of Object.entries(zone.items)) {
      const itemSummary=summarize(item,zone.sources,points)
      index.items[itemID].zones[id]=itemSummary
      const ref={map:id,item:Number(itemID),name:index.items[itemID].name}
      for (const [method,stats] of Object.entries(item.methods)) {
        const nodes=item.nodes.filter(n=>n.method===method)
        if (nodes.length) {
          for (const n of nodes) breakdown.push({...ref,method,family:n.name,sources:n.keys.length,
            positions:n.keys.reduce((sum,key)=>sum+points[key].length,0),locations:n.seen})
        } else breakdown.push({...ref,method,family:'',sources:stats.sources,
          positions:stats.positions,locations:stats.locations})
      }
      if (item.nodes.length>1) multi.push({...ref,nodes:item.nodes.map(n=>n.family)})
      for (const row of item.nodes) if (row.keys.length>1) aliases.push({...ref,...row})
    }
    maps.push({id,name,materials:Object.keys(zone.items).length,sources:Object.keys(points).length,...counts})
    files.set('zones/'+id+'.json', zone)
    files.set('positions/'+id+'.json', {id,points})
  }
  const gaps=[]
  for (const [key,item] of Object.entries(index.items)) {
    if (Object.keys(item.zones).length) continue
    const id=Number(key)
    const reason=!possible.has(id)?'other_methods_or_no_method':!rawItems.has(id)?'unlocated':'no_retained_map'
    gaps.push({id,name:item.name,reason})
  }
  const sizes={catalogue:Object.keys(index.items).length,materials:Object.keys(index.items).length-gaps.length,
    maps:maps.length,sources:used.size,multiFamilyPairs:multi.length,multiFamilyItems:new Set(multi.map(m=>m.item)).size}
  files.set('index.json',index)
  files.set('report.json',{sizes,totals,maps,skipped,gaps,multi,aliases})
  files.set('excluded.json',{columns:['map','source','x','y','status','reason'],rows:excluded})
  const revision=sha(JSON.stringify([meta,...files]))
  const output=new Map()
  for (const [name,data] of files) {
    const pretty=name==='report.json'
    output.set(name,JSON.stringify({revision,...data},null,pretty?2:0)+'\n')
  }
  const columns=['map','item','name','method','family','sources','positions','locations']
  const cell=value=>typeof value==='string'?'"'+value.replaceAll('"','""')+'"':value
  output.set('breakdown.csv',[columns.join(','),...breakdown.map(row=>columns.map(k=>cell(row[k])).join(','))].join('\n')+'\n')
  const entries=[...output].map(([file,data])=>({path:file,bytes:Buffer.byteLength(data),sha256:sha(data)}))
  output.set('manifest.json',JSON.stringify({...meta,revision,inputs:provenance,files:entries},null,2)+'\n')
  return output
}

module.exports={compile,associations,summarize}
