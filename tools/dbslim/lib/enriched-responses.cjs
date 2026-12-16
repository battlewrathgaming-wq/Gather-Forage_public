'use strict';
// Summary-only query adapter; no provider, file, coordinate or network reads.
const {lookup,compatible:baseCompatible}=require('./responses.cjs');
const {compatible,kindFor,RATE_METHODS}=require('./enrichment.cjs');
const {aggregate,METHOD_DEFS}=require('./projection.cjs');
function enrichedLookup(c,s,e,itemID,options={}){
 baseCompatible(c,s);compatible(s,e);
 const entry=s.items[itemID],sourceKind=options.sourceKind||null;
 let view=s;
 if(entry&&sourceKind){
  const methods={};for(const [method,row] of Object.entries(entry.methods))methods[method]={...row,...aggregate(row.sourceKeys.filter(k=>kindFor(k,method,e)===sourceKind),s.sources)};
  const all=aggregate(Object.values(methods).flatMap(r=>r.sourceKeys),s.sources),collection=aggregate(Object.entries(methods).filter(([m])=>METHOD_DEFS[m].collectionCandidate).flatMap(([,r])=>r.sourceKeys),s.sources);
  view={...s,items:{[itemID]:{...entry,methods,all,collection}}};
 }
 const result=lookup(c,view,itemID,options);
 const availableSourceKinds=entry?[...new Set(Object.entries(entry.methods).flatMap(([m,r])=>r.sourceKeys.map(k=>kindFor(k,m,e))))].sort():[];
 const indices={};if(entry)for(const [m,row] of Object.entries(entry.methods))indices[m]=new Map(row.sourceKeys.map((k,i)=>[k,i]));
 function decorate(source){const acquisition=source.methods.map(method=>{
   const raw=RATE_METHODS[method]?e.rates[itemID]?.[method]?.[indices[method].get(source.sourceKey)]:undefined;
   return {method,sourceKind:kindFor(source.sourceKey,method,e),rateStatus:!RATE_METHODS[method]?'not_applicable':raw>0?'recorded':'unknown',ratePer10000:raw>0?raw:null,percent:raw>0?raw/100:null,evidence:RATE_METHODS[method]?'foreverdb_relationship':null};
  });return {...source,acquisition};}
 return {...result,sourceKind,availableSourceKinds,enrichmentRevision:e.meta.revision,...(result.sources?{sources:result.sources.map(decorate)}:{}),...(result.unlocatedSources?{unlocatedSources:result.unlocatedSources.map(decorate)}:{})};
}
module.exports={enrichedLookup};
