'use strict';
// Offline extraction/validation. Runtime consumers must validate once when loading.
const assert=require('node:assert/strict');
const {sha,json}=require('./common.cjs');
const registry=require('./source-kinds.json');
const RATE_METHODS={drop:'drop',skinning:'skin',object:'odrop',container:'idrop'};
const OBJECT_KINDS=['mining','herbalism','fishing','chest'];
const CLASSIFICATION_REVISION=sha(json(registry));
function sourceRates(db,method,itemID){
 const values=Object.values(db.get(RATE_METHODS[method],itemID)||{}),rates=new Map();
 assert.equal(values.length%2,0,'Odd rate row');
 for(let i=0;i<values.length;i+=2){const id=values[i],rate=values[i+1];
  assert(Number.isSafeInteger(id)&&id>0,'Invalid source ID');
  assert(Number.isInteger(rate)&&rate>=0&&rate<=10000,'Invalid rate');
  assert(!rates.has(id),'Duplicate item/method/source rate');rates.set(id,rate);
 }return rates;
}
function compatible(summary,e){
 assert(summary?.meta?.schema===2&&summary.meta.datasetID==='GatherNext_DBslim','Unsupported parent schema');
 const m=e?.meta;assert(m&&m.schema===1&&m.datasetID==='GatherNext_DBslim_Enrichment'&&m.rateScale===10000&&m.unknownRate===0&&m.revision,'Unsupported enrichment schema');
 for(const [field,parent] of [['parentRevision','revision'],['parentSchema','schema'],['countingRevision','countingRevision'],['foreverDataHash','foreverDataHash'],['inputManifest','inputManifest'],['locale','locale']])assert.equal(m[field],summary.meta[parent],'Enrichment parent mismatch: '+field);
}
function buildEnrichment(summary,db){
 assert.equal(db.meta.hash,summary.meta.foreverDataHash,'Enrichment input differs from summary');
 const rates={},objectKinds={},classificationMisses=[];
 const counts={materials:0,methodRows:0,relationships:0,known:0,unknown:0,classifiedObjects:0,kinds:{},unclassifiedObjects:0};
 for(const [key,s] of Object.entries(summary.sources))if(s.type==='object'){
  const reviewed=registry.entries[s.id];
  if(reviewed&&reviewed.name===s.name){assert(OBJECT_KINDS.includes(reviewed.kind));objectKinds[key]=reviewed.kind;counts.classifiedObjects++;counts.kinds[reviewed.kind]=(counts.kinds[reviewed.kind]||0)+1;}
  else{counts.unclassifiedObjects++;classificationMisses.push({sourceKey:key,name:s.name,reason:reviewed?'reviewed_identity_changed':'not_reviewed'});}
 }
 for(const [id,item] of Object.entries(summary.items))for(const [method,row] of Object.entries(item.methods))if(RATE_METHODS[method]){
  const upstream=sourceRates(db,method,id),values=[];
  for(const key of row.sourceKeys){const source=summary.sources[key];assert(source,'Missing source');assert(upstream.has(source.id),'Missing rate relationship: '+id+'/'+method+'/'+key);const rate=upstream.get(source.id);values.push(rate);counts.relationships++;if(rate===0)counts.unknown++;else counts.known++;}
  (rates[id]??={})[method]=values;counts.methodRows++;
 }
 counts.materials=Object.keys(rates).length;
 const e={meta:{schema:1,datasetID:'GatherNext_DBslim_Enrichment',parentSchema:2,parentRevision:summary.meta.revision,countingRevision:summary.meta.countingRevision,foreverDataHash:summary.meta.foreverDataHash,inputManifest:summary.meta.inputManifest,locale:summary.meta.locale,classificationRevision:CLASSIFICATION_REVISION,rateScale:10000,unknownRate:0,rateEvidence:'foreverdb_relationship',classificationEvidence:'reviewed_source_identity',reviewOnly:true},rates,objectKinds};
 e.meta.revision=sha(json(e));
 return {enrichment:e,report:{...counts,classificationMisses,rateMeaning:'Recorded chance per 10000; zero = unknown, not zero probability. No sample sizes or confidence exported.',classificationMeaning:'Exact reviewed object ID AND name only; unlisted objects remain other_object. Fishing means reviewed pools, not general fishing.',ranking:'Unchanged; no rate/population score chosen.'}};
}
function validateEnrichment(e,summary,db){
 compatible(summary,e);assert.equal(e.meta.classificationRevision,CLASSIFICATION_REVISION,'Unknown classification revision');
 const copy={...e,meta:{...e.meta}};delete copy.meta.revision;assert.equal(e.meta.revision,sha(json(copy)),'Enrichment content hash mismatch');
 const expected={};
 for(const [id,item] of Object.entries(summary.items))for(const [method,row] of Object.entries(item.methods))if(RATE_METHODS[method]){
  const values=e.rates[id]?.[method];assert(Array.isArray(values),'Missing rate array');assert.equal(values.length,row.sourceKeys.length,'Rate/source alignment length');
  const upstream=db?sourceRates(db,method,id):null;
  row.sourceKeys.forEach((key,i)=>{assert(Object.hasOwn(values,i)&&Number.isInteger(values[i])&&values[i]>=0&&values[i]<=10000,'Invalid aligned rate');if(upstream)assert.equal(values[i],upstream.get(summary.sources[key].id),'Wrong rate/source alignment');});
  (expected[id]??=[]).push(method);
 }
 assert.deepEqual(Object.keys(e.rates).sort(),Object.keys(expected).sort(),'Extra/missing material rates');
 for(const [id,methods] of Object.entries(expected))assert.deepEqual(Object.keys(e.rates[id]).sort(),methods.sort(),'Extra/missing method rates');
 const expectedKinds={};for(const [key,s] of Object.entries(summary.sources)){const r=registry.entries[s.id];if(s.type==='object'&&r?.name===s.name)expectedKinds[key]=r.kind;}
 assert.deepEqual(e.objectKinds,expectedKinds,'Classification identity mismatch');return true;
}
function kindFor(sourceKey,method,e){return method==='object'?(e.objectKinds[sourceKey]||'other_object'):method;}
module.exports={buildEnrichment,validateEnrichment,compatible,kindFor,RATE_METHODS,OBJECT_KINDS,CLASSIFICATION_REVISION};
