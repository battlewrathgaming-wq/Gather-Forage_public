// Native adapter over compiled artifacts. Never rebuilds groups or installs files.
import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {root, sha, json, lit, validatePayload, writeBuild, checkBuild} from './lib/compile.mjs';
const require=createRequire(import.meta.url);
const {readFolder}=require('../dbslim/lib/lua-reader.cjs');
let version='0.4.0';
const study=path.resolve(root,'../../research/resource-map-overview/2026-12-11/native-expanded');
let input=path.join(root,'builds/all'),out=path.join(study,'release'),source=path.join(study,'addons/GatherNext_ResourceMapLab'),check=false;
const args=process.argv.slice(2);
for(let i=0;i<args.length;i++){
  if(args[i]==='--input'&&args[i+1])input=path.resolve(args[++i]);
  else if(args[i]==='--out'&&args[i+1])out=path.resolve(args[++i]);
  else if(args[i]==='--source'&&args[i+1])source=path.resolve(args[++i]);
  else if(args[i]==='--version'&&args[i+1])version=args[++i];
  else if(args[i]==='--check')check=true;
  else throw Error('Usage: node package.mjs [--input compiled-directory] [--out new-directory] [--source addon-source] [--version version] [--check]');
}
assert(/^\d+\.\d+\.\d+$/.test(version),'Invalid package version');
assert(fs.readFileSync(path.join(source,'GatherNext_ResourceMapLab.toc'),'utf8').includes('## Version: '+version),'Source/package version mismatch');
const read=file=>JSON.parse(fs.readFileSync(path.join(input,file)));
const manifest=read('manifest.json');
const safe=(base,file)=>{const target=path.resolve(base,file);assert(target.startsWith(path.resolve(base)+path.sep),'Unsafe path');return target;};
for(const entry of manifest.files)assert.equal(sha(fs.readFileSync(safe(input,entry.file))),entry.sha256,'Changed compiled artifact: '+entry.file);
const index=read('index.json'),report=read('report.json');
assert.equal(index.revision,manifest.revision);assert.equal(index.revision,report.revision);
assert.equal(index.cell,.16,'Native cell-size contract changed');
assert.equal(index.grid.reveal,'clockwise-square-spiral-from-centre-v1');
const dbRoot=path.resolve(root,'../dbslim');
// Verify the source files before reading item names/icon IDs, using the compiler's provenance.
for(const entry of report.dataInputs)assert.equal(sha(fs.readFileSync(safe(dbRoot,entry.path))),entry.sha256,'Changed source: '+entry.path);
const db=readFolder(path.join(dbRoot,'inputs/forever-71139-20261208/forever/ForeverDB'),new Set(['item']));
const byName=new Map();
for(const id of db.rows.item.keys()){
  const item=db.get('item',id),rows=byName.get(item[1])||[];
  rows.push({itemID:Number(id),name:item[1],icon:item[8]});byName.set(item[1],rows);
}
const artwork=JSON.parse(fs.readFileSync(path.join(root,'artwork.json')));
assert.equal(artwork.schema,1);
const files=new Map(),packages=[],zones={},artProof=new Map(),folderNames=new Set();
for(const zone of index.zones){
  // Explicitly accepted city exclusions, even if a future compiler gains boundaries.
  if(zone.id===1455||zone.id===1458)continue;
  const resources=[];
  for(const r of zone.resources){
    const itemName=r.kind==='herbalism'?r.name:artwork.mining[r.name];
    assert(itemName,'Unmapped resource artwork: '+r.name);
    const matches=(byName.get(itemName)||[]).filter(item=>!artwork.itemIDs[r.name]||item.itemID===artwork.itemIDs[r.name]);assert.equal(matches.length,1,'Ambiguous/missing artwork item: '+itemName);
    const item=matches[0];assert(Number.isInteger(item.icon)&&item.icon>0&&item.icon!==134400,'Missing item icon: '+itemName);
    artProof.set(r.id,{resource:r.name,kind:r.kind,itemName,...item});
    const body=fs.readFileSync(safe(input,r.payload));assert.equal(sha(body),r.sha256);
    const payload=JSON.parse(body);validatePayload(payload);
    assert.equal(payload.key,r.key);assert.equal(payload.revision,index.revision);assert.equal(payload.groupRevision,index.groupRevision);
    assert.equal(payload.points.length,r.count);assert.equal(payload.groups.length,r.groups);
    const name=`GatherNext_RML_${zone.id}_${sha(r.id).slice(0,10)}`;
    assert(!folderNames.has(name),'Addon name collision');folderNames.add(name);
    const lua='-- Generated delivered groups. No runtime clustering.\nGatherNextResourceMapLab.payloads['+lit(r.key)+']='+lit(payload)+'\n';
    files.set(`addons/${name}/Data.lua`,lua);
    files.set(`addons/${name}/${name}.toc`,`## Interface: 16001\n## Title: Resource Map Lab data - ${zone.name} / ${r.name}\n## Notes: Optional coordinates and pre-baked groups.\n## Version: ${version}\n## Dependencies: GatherNext_ResourceMapLab\n## LoadOnDemand: 1\nData.lua\n`);
    resources.push({id:r.id,key:r.key,name:r.name,kind:r.kind,count:r.count,itemID:item.itemID,sourceIDs:r.sourceIDs,addon:name,icon:item.icon});
    packages.push({name,key:r.key,count:r.count,groups:r.groups,itemID:item.itemID,bytes:Buffer.byteLength(lua),sha256:sha(lua)});
  }
  zones[zone.id]={name:zone.name,resources,order:zone.order};
}
// Map IDs are numeric Lua keys, not JSON object-key strings.
const zoneTable='{'+Object.entries(zones).map(([id,z])=>'['+Number(id)+']='+lit(z)).join(',')+'}';
const nativeIndex='-- Generated metadata only; exact coordinates remain in optional payloads.\nlocal _,N=...\nN.payloads={}\nN.index={revision='+lit(index.revision)+',groupRevision='+lit(index.groupRevision)+',zones='+zoneTable+'}\n';
function copy(dir,prefix,skip=new Set()){
  for(const name of fs.readdirSync(dir).sort()){
    if(skip.has(name))continue;const file=path.join(dir,name);
    if(fs.statSync(file).isDirectory())copy(file,prefix+'/'+name);
    else files.set(prefix+'/'+name,fs.readFileSync(file));
  }
}
copy(source,'addons/GatherNext_ResourceMapLab',new Set(['Index.lua','notices']));
files.set('addons/GatherNext_ResourceMapLab/Index.lua',nativeIndex);
copy(path.join(input,'notices'),'addons/GatherNext_ResourceMapLab/notices');
files.set('artwork-report.json',json({sourceRevision:index.sourceRevision,mappingSHA256:sha(fs.readFileSync(path.join(root,'artwork.json'))),items:[...artProof.values()]}));
const result={version,addonRoot:'addons',revision:index.revision,groupRevision:index.groupRevision,points:packages.reduce((n,p)=>n+p.count,0),groups:packages.reduce((n,p)=>n+p.groups,0),zones:Object.keys(zones).length,indexBytes:Buffer.byteLength(nativeIndex),packages};
files.set('native-manifest.json',json(result));
files.set('package-manifest.json',json({version,inputRevision:index.revision,files:[...files].map(([file,body])=>({file,bytes:Buffer.byteLength(body),sha256:sha(body)}))}));
if(check)checkBuild({files},out);else writeBuild({files},out);
console.log(json({version,out,zones:result.zones,resources:packages.length,points:result.points,groups:result.groups,indexBytes:result.indexBytes,artworkKinds:artProof.size}));
