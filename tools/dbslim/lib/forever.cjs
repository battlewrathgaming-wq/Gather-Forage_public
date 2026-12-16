'use strict';
const path=require('node:path');
const {readFolder}=require('./lua-reader.cjs');
const TABLES=new Set(['item','npc','obj','drop','skin','odrop','idrop','vend','rew','spz','spw','umap','trainer','tspell','ieff','skt','src','dis','fish']);
function open(root){
  const b=readFolder(path.join(root,'forever','ForeverDB'),TABLES),f=readFolder(path.join(root,'forever','ForeverDB_Full'),TABLES);
  if(!b.meta?.hash||b.meta.hash!==f.meta?.hash)throw Error('ForeverDB base/full hash mismatch');
  for(const table of ['drop','skin','odrop','idrop','vend','spz'])if(!f.rows[table])throw Error('Missing full table '+table);
  return {meta:b.meta,get(t,id){return f.get(t,id)??b.get(t,id);},keys(t){return [...new Set([...(b.rows[t]?.keys()||[]),...(f.rows[t]?.keys()||[])])].sort((a,b)=>a.localeCompare(b,'en',{numeric:true}));}};
}
const METHODS={drop:['npc','c',true],skinning:['npc','c',true],object:['object','o',true],container:['item','i',true],vendor:['npc','c',false]};
const TABLE={drop:'drop',skinning:'skin',object:'odrop',container:'idrop',vendor:'vend'};
function extract(normalized,db,tables){
  const sources={},items={},zones={},missingNames=[],unknownMaps=[],invalidPoints=[],worldOnly=[];
  function source(type,id,prefix){
    const key=type+':'+id;if(sources[key])return key;
    const native=type==='object'?'obj':type==='npc'?'npc':'item';
    const row=db.get(native,id),name=row?.[1]||null;
    const s={type,id,name,identityStatus:row?'recorded':'missing',locations:{},positionStatus:'not_recorded',locationIssues:[]};sources[key]=s;
    if(!name)missingNames.push(key);
    for(const [map,points] of Object.entries(db.get('spz',prefix+id)||{})){
      const info=db.get('umap',map);if(!info){unknownMaps.push({source:key,mapID:Number(map)});s.locationIssues.push('unknown_map');continue;}
      const dedup=new Map(),values=Object.values(points);if(values.length%2)throw Error('Odd coordinate list '+key+'/'+map);
      for(let i=0;i<values.length;i+=2){const x=values[i],y=values[i+1];if(!Number.isFinite(x)||!Number.isFinite(y)||x<0||y<0||x>1000||y>1000){invalidPoints.push({source:key,mapID:Number(map),x,y});s.locationIssues.push('invalid_coordinates');continue;}dedup.set(x+':'+y,[x,y]);}
      if(dedup.size){s.locations[map]=[...dedup.values()].sort((a,b)=>a[0]-b[0]||a[1]-b[1]).flat();zones[map]={name:info[1]||null,mapType:info[3]??null};}
    }
    if(Object.keys(s.locations).length)s.positionStatus='recorded';else if(db.get('spw',prefix+id)){s.positionStatus='world_only_unsupported';worldOnly.push(key);}
    return key;
  }
  const crafted=new Map();for(const r of Object.values(normalized.recipes))for(const output of r.outputItemIDs){const recipes=crafted.get(output)||[];recipes.push(r.spellID);crafted.set(output,recipes);}
  for(const [itemID,ingredient] of Object.entries(normalized.ingredients)){
    const native=db.get('item',itemID),client=tables.ItemSparse.records.get(+itemID);
    const item={name:native?.[1]||client?.Display_lang||null,itemClass:native?.[5]??null,itemSubclass:native?.[6]??null,professionIDs:ingredient.professionIDs,methods:{},craftedBy:crafted.get(+itemID)||[],coverage:{}};
    items[itemID]=item;
    for(const [method,[type,prefix,paired]] of Object.entries(METHODS)){
      const values=Object.values(db.get(TABLE[method],itemID)||{});if(paired&&values.length%2)throw Error('Odd source/rate list '+method+'/'+itemID);
      const ids=paired?values.filter((_,i)=>i%2===0):values;
      if(ids.some(id=>!Number.isSafeInteger(id)||id<=0))throw Error('Invalid source ID');
      const refs=[...new Set(ids)].sort((a,b)=>a-b).map(id=>source(type,id,prefix));if(refs.length)item.methods[method]=refs;
    }
    item.coverage.identity=item.name?'named':'missing_name';
    item.coverage.acquisition=Object.keys(item.methods).length||item.craftedBy.length?'recorded':'unresolved';
    item.coverage.primaryGathering='unclassified';
    item.coverage.otherMethods={questRewards:Object.keys(db.get('rew',itemID)||{}).length?'present_not_extracted':'not_audited',fishing:'not_audited',disenchanting:'not_audited'};
  }
  const catalogue={items:{},zones,providers:{DBslim:{capabilities:['item_identity','acquisition','source_locations'],availableData:true},ForeverDB:{capabilities:['item_identity','acquisition','source_locations'],availability:'requires_integration_check'}}};
  for(const [id,item] of Object.entries(items)){
    const methods={};for(const [method,refs] of Object.entries(item.methods)){const maps=new Set();for(const ref of refs)for(const map of Object.keys(sources[ref].locations))maps.add(+map);methods[method]={zones:[...maps].sort((a,b)=>a-b),detailProvider:'DBslim'};}
    if(item.craftedBy.length)methods.crafting={zones:[],detailProvider:'DBslim'};
    catalogue.items[id]={name:item.name,professionIDs:item.professionIDs,methods,coverage:item.coverage.acquisition};
  }
  const gaps=[];for(const [id,item] of Object.entries(items)){
    const refs=[...new Set(Object.values(item.methods).flat())];const outdoor=refs.some(ref=>Object.keys(sources[ref].locations).some(map=>zones[map].mapType===3));
    if(!outdoor||!item.name)gaps.push({itemID:+id,name:item.name,hasSource:refs.length>0,craftedBy:item.craftedBy,outdoorLocations:outdoor,coverage:item.coverage});
  }
  return {items,sources,zones,catalogue,report:{materials:Object.keys(items).length,sources:Object.keys(sources).length,positionPairs:Object.values(sources).reduce((n,s)=>n+Object.values(s.locations).reduce((m,p)=>m+p.length/2,0),0),outdoorMaterials:Object.keys(items).length-gaps.filter(g=>!g.outdoorLocations).length,missingNames,unknownMaps,invalidPoints,worldOnly,gaps,primaryGathering:'Not inferred from object names. Plant/ore mapping validation required before plant-first Finder integration.',unsupportedMethods:['fishing','disenchanting','quest_rewards','recursive_containers'],coordinateScale:1000}};
}
module.exports={open,extract,METHODS};
