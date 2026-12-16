'use strict';
const assert=require('node:assert/strict');
const {sha,json}=require('./common.cjs');
const materials=require('./materials.cjs');
const {PROFESSIONS}=require('./recipes.cjs');

const SCHEMA=2,COUNTING='exact-source-map-v1';
const METHOD_DEFS={
  drop:{sourceType:'npc',collectionCandidate:true,requiredCapability:'creature_visits'},
  skinning:{sourceType:'npc',collectionCandidate:true,requiredCapability:'skinning_visits'},
  object:{sourceType:'object',collectionCandidate:true,requiredCapability:'object_visits'},
  vendor:{sourceType:'npc',collectionCandidate:false,reason:'purchasing_excluded'},
  container:{sourceType:'item',collectionCandidate:false,reason:'container_path_required'},
};
const ISSUE_DEFS={
  source_unknown:{field:'acquisition',status:'unknown',messageKey:'DBSLIM_SOURCE_UNKNOWN'},
  location_unknown:{field:'location',status:'unknown',messageKey:'DBSLIM_LOCATION_UNKNOWN'},
  location_partial:{field:'location',status:'partial',messageKey:'DBSLIM_LOCATION_PARTIAL'},
  identity_unknown:{field:'identity',status:'unknown',messageKey:'DBSLIM_IDENTITY_UNKNOWN'},
  availability_unconfirmed:{field:'availability',status:'unconfirmed',messageKey:'DBSLIM_AVAILABILITY_UNCONFIRMED'},
  primary_gathering_unclassified:{field:'primaryGathering',status:'unknown',messageKey:'DBSLIM_PRIMARY_UNKNOWN'},
  quest_rewards_unsupported:{field:'acquisition',status:'unsupported',messageKey:'DBSLIM_REWARDS_UNSUPPORTED'},
  production_partial:{field:'production',status:'partial',messageKey:'DBSLIM_PRODUCTION_PARTIAL'},
  production_cycle:{field:'production',status:'partial',messageKey:'DBSLIM_PRODUCTION_CYCLE'},
};
const uniq=a=>[...new Set(a)].sort((a,b)=>typeof a==='number'?a-b:String(a).localeCompare(String(b),'en',{numeric:true}));
const ref=(kind,id)=>({kind,id:+id});
function reference(kind,id){return ['item','npc','object'].includes(kind)&&Number.isSafeInteger(+id)&&+id>0?ref(kind,id):null;}

// Build only directly evidenced item-use outputs; no guessing from spell/item names.
function operations(data,tables,db){
  const result={},byItem={},identities={};
  const remember=id=>{if(!identities[id])identities[id]={name:data.items[id]?.name||db.get('item',id)?.[1]||tables.ItemSparse.records.get(+id)?.Display_lang||null,reference:ref('item',id),indexedMaterial:!!data.items[id]};};
  const add=(key,op)=>{
    result[key]=op;
    for(const id of op.outputItemIDs){remember(id);if(data.items[id])(byItem[id]??=[]).push(key);}
    for(const i of op.inputs||[])remember(i.itemID);
    for(const tool of op.toolItemIDs||[])remember(tool);
  };
  const needed=uniq(Object.values(data.items).flatMap(i=>i.craftedBy));
  for(const spell of needed){const r=data.recipes[spell];add('craft:'+spell,{kind:'crafting',spellID:spell,name:r.name,professionIDs:r.professionIDs,inputs:r.ingredients,outputItemIDs:r.outputItemIDs,inputCoverage:'recorded',outputQuantityStatus:'unknown',evidence:'client_recipe',availability:r.availability,collectionCandidate:false});}
  const direct=new Map();
  for(const id of db.keys('ieff'))for(const e of Object.values(db.get('ieff',id)||{}))if(e[2]===0&&e[1]>0){const a=direct.get(e[1])||[];a.push(+id);direct.set(e[1],a);}
  const outputs=new Map();
  for(const r of tables.SpellEffect.records.values())if(+r.DifficultyID===0&&+r.Effect===24&&+r.EffectItemType>0&&direct.has(+r.SpellID)){const a=outputs.get(+r.SpellID)||[];a.push(+r.EffectItemType);outputs.set(+r.SpellID,a);}
  const reagents=new Map();
  for(const r of tables.SpellReagents.records.values()){
    const pairs={};for(let i=0;i<8;i++){const id=+r['Reagent_'+i],q=+r['ReagentCount_'+i];if(id>0&&q>0){assert(Number.isSafeInteger(id)&&Number.isSafeInteger(q));pairs[id]=(pairs[id]||0)+q;}}
    const a=reagents.get(+r.SpellID)||[];a.push(Object.entries(pairs).map(([itemID,quantity])=>({itemID:+itemID,quantity})).sort((a,b)=>a.itemID-b.itemID));reagents.set(+r.SpellID,a);
  }
  for(const [spell,ids] of [...outputs].sort((a,b)=>a[0]-b[0]))if(ids.some(id=>data.items[id])){
    const variants=reagents.get(spell)||[],distinct=uniq(variants.map(json));
    add('use:'+spell,{kind:'item_use',spellID:spell,name:tables.SpellName.records.get(spell)?.Name_lang||null,toolItemIDs:uniq(direct.get(spell)),inputs:distinct.length===1?variants[0]:[],inputCoverage:distinct.length===1?'recorded':'unknown',outputItemIDs:uniq(ids),outputQuantityStatus:'unknown',evidence:'foreverdb_item_effect_client_output',availability:'upstream_recorded',collectionCandidate:false});
  }
  const cycles=[],state=new Map(),stack=[];
  function visit(id){if(state.get(id)===2)return;if(state.get(id)===1){cycles.push([...stack.slice(stack.indexOf(id)),id]);return;}state.set(id,1);stack.push(id);for(const input of uniq((byItem[id]||[]).flatMap(k=>(result[k].inputs||[]).map(i=>i.itemID))))visit(input);stack.pop();state.set(id,2);}
  for(const id of Object.keys(byItem).map(Number).sort((a,b)=>a-b))visit(id);
  return {operations:result,byItem,identities,cycles};
}

function aggregate(keys,sources){
  const sourceKeys=uniq(keys),zones={},missing=[];
  let partial=false;
  for(const key of sourceKeys){const s=sources[key];assert(s,'Missing source '+key);const maps=Object.entries(s.zones);
    if(!maps.length)missing.push(key);
    if(s.coverage.location!=='recorded')partial=true;
    for(const [map,count] of maps){const z=zones[map]??={sourceCount:0,positionCount:0};z.sourceCount++;z.positionCount+=count;}
  }
  return {sourceKeys,zones,sourceCount:sourceKeys.length,locatedSourceCount:sourceKeys.length-missing.length,unlocatedSourceKeys:missing,locationCoverage:!sourceKeys.length?'not_applicable':!Object.keys(zones).length?'unknown':partial?'partial':'recorded'};
}

function project(data,tables,db){
  const ops=operations(data,tables,db);
  const sources={},locations={};
  for(const [key,s] of Object.entries(data.sources)){
    const zones=Object.fromEntries(Object.entries(s.locations).map(([map,points])=>[map,points.length/2]));
    const issueCodes=uniq(s.locationIssues||[]);
    sources[key]={type:s.type,id:s.id,name:s.name,reference:reference(s.type,s.id),zones,locationKey:key,
      coverage:{identity:s.name?'recorded':'unknown',location:Object.keys(zones).length?(issueCodes.length?'partial':'recorded'):'unknown'},
      omissionCodes:issueCodes,positionStatus:s.positionStatus,evidence:'foreverdb'};
    locations[key]=s.locations;
  }
  const catalogue={items:{},itemsByProfession:{},itemsByMaterialTag:{},itemsByAcquisitionMethod:{},tagDefinitions:Object.fromEntries(Object.entries(materials.definitions).map(([id,label])=>[id,{labelKey:'DBSLIM_TAG_'+id.toUpperCase(),labelEnUS:label}])),professions:PROFESSIONS};
  const summary={items:{},sources,zones:data.zones,operations:ops.operations,operationItems:ops.identities,methodDefinitions:METHOD_DEFS,issueDefinitions:ISSUE_DEFS,
    limits:{unsupportedMethods:['fishing','disenchanting','quest_rewards','recursive_containers'],primaryGathering:'unclassified',upstreamAuthority:'ForeverDB',rates:'not_exported'},
    capabilities:{DBslim:{identity:true,summary:true,locations:true,external:false},ForeverDB:{external:true,requiresOptIn:true,availability:'runtime_check',adapter:'not_implemented'}}};
  const cyclic=new Set(ops.cycles.flat());
  const addIndex=(index,key,id)=>{(index[key]??=[]).push(+id);};
  for(const [id,item] of Object.entries(data.items)){
    const classification=materials.classify(id,item),methods={};
    for(const [method,keys] of Object.entries(item.methods)){
      assert(METHOD_DEFS[method],'Unknown method '+method);
      for(const key of keys)assert.equal(sources[key].type,METHOD_DEFS[method].sourceType,'Wrong method/source type');
      methods[method]={...aggregate(keys,sources),acquisitionCoverage:'recorded',evidence:'foreverdb'};
      addIndex(catalogue.itemsByAcquisitionMethod,method,id);
    }
    const all=aggregate(Object.values(item.methods).flat(),sources),collection=aggregate(Object.entries(item.methods).filter(([m])=>METHOD_DEFS[m].collectionCandidate).flatMap(([,keys])=>keys),sources);
    const operationKeys=ops.byItem[id]||[],issues=[];
    const hasAcquisition=all.sourceCount>0||operationKeys.length>0;
    if(!hasAcquisition)issues.push('source_unknown');
    if(all.locationCoverage==='unknown')issues.push('location_unknown');
    if(all.locationCoverage==='partial')issues.push('location_partial');
    if(!item.name||all.sourceKeys.some(k=>!sources[k].name))issues.push('identity_unknown');
    const availability=/deprecated|unused|test item/i.test(item.name||'')?'unconfirmed':'upstream_recorded';
    if(availability==='unconfirmed')issues.push('availability_unconfirmed');
    const primaryUnknown=classification.tags.includes('plants')||classification.tags.includes('ore');
    if(primaryUnknown)issues.push('primary_gathering_unclassified');
    if(item.coverage.otherMethods?.questRewards==='present_not_extracted')issues.push('quest_rewards_unsupported');
    if(operationKeys.some(k=>ops.operations[k].inputCoverage!=='recorded'))issues.push('production_partial');
    if(cyclic.has(+id))issues.push('production_cycle');
    const coverage={identity:item.name?'recorded':'unknown',acquisition:hasAcquisition?'recorded':'unknown',location:all.locationCoverage,availability,
      primaryGathering:primaryUnknown?'unknown':'not_classified',scope:'recorded_subset'};
    summary.items[id]={methods,all,collection,operationKeys,coverage,issueCodes:uniq(issues),reference:reference('item',id)};
    catalogue.items[id]={name:item.name,usedByProfessionIDs:item.professionIDs,materialTags:classification.tags,tagEvidence:classification.evidence,
      acquisitionMethods:Object.keys(methods).sort(),hasProduction:operationKeys.length>0,collectionCandidate:collection.sourceCount>0,coverage,issueCodes:uniq(issues),reference:reference('item',id)};
    for(const profession of item.professionIDs)addIndex(catalogue.itemsByProfession,profession,id);
    for(const tag of classification.tags)addIndex(catalogue.itemsByMaterialTag,tag,id);
  }
  const revision=sha(json({catalogue,summary,locations,input:data.meta.inputManifest,schema:SCHEMA,counting:COUNTING,tags:materials.revision}));
  const meta={...data.meta,schema:SCHEMA,datasetID:'GatherNext_DBslim',revision,countingRevision:COUNTING,tagRevision:materials.revision,locale:'enUS',baseline:'ForeverDB'};
  catalogue.meta=summary.meta=meta;
  const detail={meta,locations};
  const report={schema:SCHEMA,revision,materialTags:Object.fromEntries(Object.entries(catalogue.itemsByMaterialTag).map(([k,v])=>[k,v.length])),
    issueCounts:Object.fromEntries(Object.keys(ISSUE_DEFS).map(code=>[code,Object.values(summary.items).filter(i=>i.issueCodes.includes(code)).length])),
    materialCount:Object.keys(catalogue.items).length,operationCount:Object.keys(ops.operations).length,itemUseOperations:Object.entries(ops.operations).filter(([,o])=>o.kind==='item_use').map(([key])=>key),
    productionCycles:ops.cycles,collectionMaterialCount:Object.values(catalogue.items).filter(i=>i.collectionCandidate).length,countsAre:'recorded source/map positions; not spawn or drop probabilities'};
  return {catalogue,summary,detail,report};
}

// Independent rollup checks against coordinates, not the projection's aggregate routine.
function validateProjection(p,data){
  const {catalogue:c,summary:s,detail:d}=p;
  assert.equal(c.meta.schema,SCHEMA);assert.deepEqual(c.meta,s.meta);assert.deepEqual(c.meta,d.meta);assert.equal(c.meta.countingRevision,COUNTING);
  assert.deepEqual(Object.keys(c.items).sort(),Object.keys(data.items).sort());
  assert.deepEqual(Object.keys(s.items).sort(),Object.keys(data.items).sort());
  assert.deepEqual(Object.keys(d.locations).sort(),Object.keys(data.sources).sort());
  assert.deepEqual(Object.keys(s.sources).sort(),Object.keys(data.sources).sort());
  function checkRollup(row,expected){
    assert.deepEqual(row.sourceKeys,uniq(expected));const maps={};let unlocated=[];
    for(const key of row.sourceKeys){const positions=d.locations[key];assert(positions);if(!Object.keys(positions).length)unlocated.push(key);
      for(const [map,points] of Object.entries(positions)){assert(data.zones[map]);const distinct=new Set();for(let i=0;i<points.length;i+=2)distinct.add(points[i]+':'+points[i+1]);assert.equal(distinct.size,points.length/2);const r=maps[map]??={sourceCount:0,positionCount:0};r.sourceCount++;r.positionCount+=distinct.size;}}
    assert.deepEqual(row.zones,maps);assert.equal(row.sourceCount,row.sourceKeys.length);assert.equal(row.locatedSourceCount,row.sourceCount-unlocated.length);assert.deepEqual(row.unlocatedSourceKeys,unlocated);
  }
  for(const [key,source] of Object.entries(s.sources)){assert.deepEqual(d.locations[key],data.sources[key].locations);assert.deepEqual(source.zones,Object.fromEntries(Object.entries(d.locations[key]).map(([m,p])=>[m,p.length/2])));}
  for(const [id,item] of Object.entries(s.items)){
    const n=data.items[id];for(const [m,row] of Object.entries(item.methods)){assert(METHOD_DEFS[m]);checkRollup(row,n.methods[m]);}
    assert.deepEqual(Object.keys(item.methods).sort(),Object.keys(n.methods).sort());
    checkRollup(item.all,Object.values(n.methods).flat());checkRollup(item.collection,Object.entries(n.methods).filter(([m])=>METHOD_DEFS[m].collectionCandidate).flatMap(([,v])=>v));
    for(const issue of item.issueCodes)assert(ISSUE_DEFS[issue]);
    assert.deepEqual(item.coverage,c.items[id].coverage);
    if(!item.all.sourceCount&&!item.operationKeys.length)assert.equal(item.coverage.acquisition,'unknown');
    if(item.all.sourceCount&&!Object.keys(item.all.zones).length)assert.equal(item.coverage.location,'unknown');
    for(const k of item.operationKeys)assert(s.operations[k]?.outputItemIDs.includes(+id));
  }
  for(const op of Object.values(s.operations)){assert.equal(op.collectionCandidate,false);for(const i of op.inputs){assert(s.operationItems[i.itemID]);assert(Number.isSafeInteger(i.quantity)&&i.quantity>0);}for(const id of [...op.outputItemIDs,...(op.toolItemIDs||[])])assert(s.operationItems[id]);}
  for(const [index,field] of [['itemsByProfession','usedByProfessionIDs'],['itemsByMaterialTag','materialTags'],['itemsByAcquisitionMethod','acquisitionMethods']]){
    const expected={};for(const [id,item] of Object.entries(c.items))for(const key of item[field])(expected[key]??=[]).push(+id);
    assert.deepEqual(c[index],expected);
  }
  assert.equal(METHOD_DEFS.vendor.collectionCandidate,false);
  return true;
}
module.exports={project,operations,aggregate,validateProjection,SCHEMA,COUNTING,METHOD_DEFS,ISSUE_DEFS,reference};
