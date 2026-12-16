'use strict';
// Executable offline contract for the future frontend. No file, provider or network access.
const {SCHEMA,COUNTING,METHOD_DEFS}=require('./projection.cjs');
function compatible(...parts){
  if(!parts.length||parts.some(p=>!p?.meta||p.meta.schema!==SCHEMA||p.meta.countingRevision!==COUNTING||!p.meta.revision))throw Error('Unsupported DBslim schema/counting revision');
  if(parts.some(p=>p.meta.revision!==parts[0].meta.revision||p.meta.datasetID!==parts[0].meta.datasetID||p.meta.locale!==parts[0].meta.locale))throw Error('DBslim revision mismatch');
}
function wowhead(kind,id){return ['item','npc','object'].includes(kind)&&Number.isSafeInteger(+id)&&+id>0?'https://www.wowhead.com/forever/'+kind+'='+id:null;}
function search(c,{text='',professionIDs=[],materialTags=[]}={}){
  compatible(c);let ids=Object.keys(c.items).map(Number);
  for(const [selected,index] of [[professionIDs,c.itemsByProfession],[materialTags,c.itemsByMaterialTag]])if(selected.length){const allowed=new Set(selected.flatMap(k=>index[k]||[]));ids=ids.filter(id=>allowed.has(id));}
  const term=text.trim().toLocaleLowerCase('en-US');
  return ids.filter(id=>!term||String(id)===term||(c.items[id].name||'').toLocaleLowerCase('en-US').includes(term)).map(id=>({itemID:id,...c.items[id]})).sort((a,b)=>(a.name||'').localeCompare(b.name||'','en')||a.itemID-b.itemID);
}
function lookup(c,s,itemID,{method=null,zoneID=null,collectionOnly=false}={}){
  compatible(c,s);
  if(!Number.isSafeInteger(+itemID)||+itemID<=0)return {status:'invalid_item',referenceURL:null};
  itemID=+itemID;
  const base={itemID,dataset:s.meta.datasetID,revision:s.meta.revision,referenceURL:wowhead('item',itemID)};
  if(!c.items[itemID]||!s.items[itemID])return {...base,status:'not_covered',messageKey:'DBSLIM_NOT_COVERED'};
  const info=c.items[itemID],entry=s.items[itemID];
  const result={...base,name:info.name,status:'recorded',coverage:entry.coverage,issueCodes:entry.issueCodes,methods:Object.keys(entry.methods).sort(),operationKeys:entry.operationKeys};
  if(!method)return {...result,status:entry.coverage.acquisition==='unknown'?'unknown':'recorded',messageKey:entry.coverage.acquisition==='unknown'?'DBSLIM_SOURCE_UNKNOWN':null};
  if(collectionOnly&&method!=='all'&&!METHOD_DEFS[method]?.collectionCandidate)return {...result,status:'excluded_scope',method,zones:[],sources:[],messageKey:'DBSLIM_NOT_COLLECTION'};
  const row=method==='all'?(collectionOnly?entry.collection:entry.all):entry.methods[method];
  if(!row||!row.sourceCount)return {...result,status:'unknown',method,zones:[],sources:[],messageKey:'DBSLIM_SOURCE_UNKNOWN'};
  const zones=Object.entries(row.zones).map(([id,counts])=>({zoneID:+id,name:s.zones[id].name,mapType:s.zones[id].mapType,...counts,score:s.zones[id].mapType===3?Math.sqrt(counts.sourceCount*counts.positionCount):null})).sort((a,b)=>(a.mapType===3?0:1)-(b.mapType===3?0:1)||(b.score||0)-(a.score||0)||a.zoneID-b.zoneID);
  const makeSource=key=>{
    const source=s.sources[key],methods=Object.entries(entry.methods).filter(([m,v])=>(method==='all'||m===method)&&(!collectionOnly||METHOD_DEFS[m].collectionCandidate)&&v.sourceKeys.includes(key)).map(([m])=>m).sort();
    const sourceRef=source.reference;
    return {sourceKey:key,name:source.name,methods,positionCount:zoneID===null?null:source.zones[zoneID]??null,coverage:source.coverage,locationKey:source.locationKey,referenceURL:sourceRef?wowhead(sourceRef.kind,sourceRef.id):base.referenceURL};
  };
  const sources=row.sourceKeys.filter(key=>zoneID===null||s.sources[key].zones[zoneID]!==undefined).map(makeSource).sort((a,b)=>(b.positionCount||0)-(a.positionCount||0)||a.sourceKey.localeCompare(b.sourceKey));
  const missing=row.unlocatedSourceKeys.map(makeSource);
  return {...result,method,zones,sources,unlocatedSources:zoneID===null?[]:missing,locationCoverage:row.locationCoverage,
    status:row.locationCoverage==='unknown'?'partial':'recorded',messageKey:row.locationCoverage==='unknown'?'DBSLIM_LOCATION_UNKNOWN':row.locationCoverage==='partial'?'DBSLIM_LOCATION_PARTIAL':null};
}
function points(s,d,sourceKey,mapID){compatible(s,d);const source=s.sources[sourceKey];if(!source)return {status:'not_covered',points:[]};const p=d.locations[source.locationKey]?.[mapID];return {status:p?'recorded':'unknown',points:p||[],coordinateScale:d.meta.coordinateScale};}
module.exports={compatible,wowhead,search,lookup,points};
