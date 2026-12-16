'use strict';
const {sortObject,sha}=require('./common.cjs');
function lua(v){
  if(v===null||v===undefined)return 'nil';
  if(typeof v==='boolean')return String(v);
  if(typeof v==='number'){if(!Number.isFinite(v))throw Error('Nonfinite Lua value');return String(v);}
  if(typeof v==='string')return '"'+v.replace(/\\/g,'\\\\').replace(/"/g,'\\"').replace(/[\x00-\x1f\x7f]/g,c=>'\\'+String(c.charCodeAt(0)).padStart(3,'0'))+'"';
  if(Array.isArray(v))return '{'+v.map(lua).join(',')+'}';
  return '{'+Object.entries(sortObject(v)).filter(([,value])=>value!==null&&value!==undefined).map(([key,value])=>'['+(/^\d+$/.test(key)?key:lua(key))+']='+lua(value)).join(',')+'}';
}
function moduleLua(data){
  let text='-- OFFLINE REVIEW CANDIDATE. Not installed or approved for release.\nlocal D = {}\n';
  for(const [section,rows] of Object.entries(sortObject(data))){
    const key='['+lua(section)+']';
    if(!rows||typeof rows!=='object'||Array.isArray(rows)){text+='D'+key+' = '+lua(rows)+'\n';continue;}
    text+='D'+key+' = {}\n';let batch=[],bytes=0;
    const flush=()=>{if(batch.length)text+=';(function() local T = D'+key+'\n'+batch.join('')+'end)()\n';batch=[];bytes=0;};
    for(const [id,value] of Object.entries(sortObject(rows))){
      const line='T['+(/^\d+$/.test(id)?id:lua(id))+']='+lua(value)+'\n';
      if(batch.length>=150||bytes+Buffer.byteLength(line)>48000)flush();
      if(Buffer.byteLength(line)>200000)throw Error('Oversized individual Lua record '+section+'/'+id);
      batch.push(line);bytes+=Buffer.byteLength(line);
    }
    flush();
  }
  return text+'return D\n';
}
function validate(data,recipes){
  for(const [id,item] of Object.entries(data.items)){
    if(!Number.isSafeInteger(+id)||+id<=0)throw Error('Bad item ID');
    for(const refs of Object.values(item.methods))for(const ref of refs)if(!data.sources[ref])throw Error('Dangling source '+ref);
    for(const spell of item.craftedBy)if(!recipes[spell]?.outputItemIDs.includes(+id))throw Error('Dangling crafting relationship');
  }
  for(const [key,s] of Object.entries(data.sources)){
    if(key!==s.type+':'+s.id)throw Error('Mismatched source identity');
    for(const [map,coords] of Object.entries(s.locations)){if(!data.zones[map]||coords.length%2)throw Error('Invalid map references');if(coords.some(x=>!Number.isFinite(x)||x<0||x>1000))throw Error('Bad coordinate');}
  }
  for(const r of Object.values(recipes))for(const i of r.ingredients)if(!data.items[i.itemID])throw Error('Dangling ingredient');
}
function craftingCycles(items,recipes){
  const state=new Map(),stack=[],cycles=[];
  function visit(id){if(state.get(id)===2)return;if(state.get(id)===1){cycles.push([...stack.slice(stack.indexOf(id)),id]);return;}state.set(id,1);stack.push(id);const neighbours=new Set((items[id]?.craftedBy||[]).flatMap(spell=>recipes[spell].ingredients.map(i=>i.itemID)));for(const next of [...neighbours].sort((a,b)=>a-b))visit(next);stack.pop();state.set(id,2);}
  for(const id of Object.keys(items).map(Number).sort((a,b)=>a-b))visit(id);return cycles;
}
function diff(previous,current){
  const report={};for(const section of [...new Set([...Object.keys(previous||{}),...Object.keys(current)])].filter(k=>k!=='meta')){const old=previous?.[section]||{},now=current[section]||{};report[section]={added:Object.keys(now).filter(k=>!Object.hasOwn(old,k)),removed:Object.keys(old).filter(k=>!Object.hasOwn(now,k)),changed:Object.keys(now).filter(k=>Object.hasOwn(old,k)&&sha(JSON.stringify(sortObject(old[k])))!==sha(JSON.stringify(sortObject(now[k]))))};}return report;
}
module.exports={lua,moduleLua,validate,craftingCycles,diff};
