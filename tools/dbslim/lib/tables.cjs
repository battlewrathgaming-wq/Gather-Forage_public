'use strict';
const fs=require('node:fs'),path=require('node:path');
function csv(text){
  text=text.replace(/^\uFEFF/,'');const rows=[];let row=[],field='',quoted=false,closed=false;
  for(let i=0;i<text.length;i++){
    const c=text[i];
    if(quoted){if(c==='"'){if(text[i+1]==='"'){field+='"';i++;}else{quoted=false;closed=true;}}else field+=c;continue;}
    if(c==='"'){if(field||closed)throw Error('CSV quote in unquoted field');quoted=true;continue;}
    if(c===','||c==='\n'||c==='\r'){
      row.push(field);field='';closed=false;
      if(c!==','){if(c==='\r'&&text[i+1]==='\n')i++;if(row.some(x=>x!==''))rows.push(row);row=[];}continue;
    }
    if(closed)throw Error('Text after CSV closing quote');field+=c;
  }
  if(quoted)throw Error('Unclosed CSV quote');
  if(field||row.length){row.push(field);rows.push(row);}
  const columns=rows.shift();if(!columns?.includes('ID')||new Set(columns).size!==columns.length)throw Error('Invalid CSV columns');
  const records=new Map();
  for(const values of rows){if(values.length!==columns.length)throw Error('CSV column count mismatch');const r=Object.fromEntries(columns.map((k,i)=>[k,values[i]]));const id=integer(r.ID,'record ID',1);if(records.has(id))throw Error('Duplicate CSV record '+id);records.set(id,r);}
  return {columns,records};
}
function integer(value,label,min=0){if(value===''||value===null||value===undefined||!Number.isSafeInteger(Number(value))||Number(value)<min)throw Error('Invalid '+label+': '+value);return Number(value);}
function overlay(base,hotfixes,build,table){
  const records=new Map(base.records),groups=new Map(),report={inputRows:base.records.size,hotfixRows:hotfixes.length,added:0,replaced:0,deleted:0,localeFallback:0,unavailable:[]};
  for(const h of hotfixes){
    if(String(h.build)!==String(build)||h.table_name?.toLowerCase()!==table.toLowerCase())throw Error('Hotfix build/table mismatch');
    const id=integer(h.record_id,'hotfix record ID',1);integer(h.push_id,'push ID',1);
    if(![0,1,2,3,4].includes(h.status))throw Error('Unsupported hotfix status '+h.status);
    const g=groups.get(id)||[];g.push(h);groups.set(id,g);
  }
  for(const [id,group] of groups){
    group.sort((a,b)=>b.push_id-a.push_id||Number(b.locale==='enUS')-Number(a.locale==='enUS')||b.id-a.id);
    const latest=group.filter(h=>h.push_id===group[0].push_id),publicRows=latest.filter(h=>h.status===1||h.status===2);
    if(!publicRows.length){report.unavailable.push({recordID:id,statuses:[...new Set(latest.map(h=>h.status))].sort(),baselineSpellID:Number(base.records.get(id)?.SpellID||base.records.get(id)?.Spell||0)||null});records.delete(id);continue;}
    const chosen=publicRows[0];
    if(publicRows.some(h=>h.status!==chosen.status))throw Error('Conflicting hotfix statuses '+id);
    if(chosen.status===2){records.delete(id);report.deleted++;continue;}
    const flatten=h=>{if(!Array.isArray(h.data))throw Error('Missing hotfix payload');const vals=h.data.flat(Infinity);if(vals.length!==base.columns.length)throw Error(table+' hotfix column mismatch '+id+': '+vals.length+' vs '+base.columns.length);const r=Object.fromEntries(base.columns.map((k,i)=>[k,vals[i]==null?'':String(vals[i])]));if(Number(r.ID)!==id)throw Error('Hotfix envelope/payload ID mismatch');return r;};
    const row=flatten(chosen),english=group.find(h=>h.status===1&&h.locale==='enUS');
    const en=english?flatten(english):base.records.get(id);
    if(chosen.locale!=='enUS')for(const c of base.columns.filter(c=>c.endsWith('_lang'))){row[c]=en?.[c]||'';report.localeFallback++;}
    for(const other of group.filter(h=>h.push_id===chosen.push_id&&h.status===1)){const r=flatten(other);for(const c of base.columns.filter(c=>!c.endsWith('_lang')))if(r[c]!==row[c])throw Error('Conflicting hotfix data '+table+'/'+id+'/'+c);}
    records.has(id)?report.replaced++:report.added++;records.set(id,row);
  }
  return {columns:base.columns,records,report};
}
function load(root,table,build,required){
  const base=csv(fs.readFileSync(path.join(root,'client',table+'.csv'),'utf8'));
  for(const column of required)if(!base.columns.includes(column))throw Error(table+' missing column '+column);
  const hotfix=JSON.parse(fs.readFileSync(path.join(root,'hotfix',table+'.json'),'utf8'));
  return overlay(base,hotfix,build.split('.').at(-1),table);
}
module.exports={csv,integer,overlay,load};
