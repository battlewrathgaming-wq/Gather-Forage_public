// Bench-only physical-zone projection. Raw DBslim and the original browser fixture stay immutable.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),assert=require('node:assert/strict');
const root=__dirname,tools=path.resolve(root,'../../dbslim');
const {readFolder}=require(path.join(tools,'lib/lua-reader.cjs'));
const sha=b=>crypto.createHash('sha256').update(b).digest('hex');
const read=p=>JSON.parse(fs.readFileSync(p));
const POLICY='physical-zone-grid-outline-agreement-v1';
const MAPS=[1411,1412,1413,1417,1429,1438,2521];
function outlineContains(x,y,loops){
 let inside=false;
 for(const loop of Object.values(loops||{})){
  const a=Object.values(loop);if(a.length<6||a.length%2)throw Error('Invalid zone outline');
  for(let i=0,j=a.length-2;i<a.length;j=i,i+=2){
   const [xi,yi,xj,yj]=[a[i],a[i+1],a[j],a[j+1]];
   const cross=(x-xi)*(yj-yi)-(y-yi)*(xj-xi);
   if(Math.abs(cross)<1e-8&&x>=Math.min(xi,xj)&&x<=Math.max(xi,xj)&&y>=Math.min(yi,yj)&&y<=Math.max(yi,yj))return null;
   if((yi>y)!==(yj>y)&&x<(xj-xi)*(y-yi)/(yj-yi)+xi)inside=!inside;
  }
 }
 return inside;
}
function classify(p,a,grid,border){
 if(!a||!grid||!border||!border.m)return {status:'quarantined',reason:'missing_boundary_data'};
 if(![p.rawX,p.rawY].every(n=>Number.isInteger(n)&&n>=0&&n<=1000))throw Error('Invalid point');
 const wx=a[11]-p.y*(a[11]-a[8]),wy=a[12]-p.x*(a[12]-a[9]);
 const row=Math.floor((grid.o-wx)/grid.c),col=Math.floor((grid.o-wy)/grid.c);
 let offset=0,area=null;
 const encoded=grid.z[row];
 if(encoded)for(const segment of encoded.split(',')){
  if(!/^\d+\*\d+$/.test(segment))throw Error('Invalid terrain run');
  const [z,n]=segment.split('*').map(Number);if(n<=0)throw Error('Invalid terrain run length');
  if(col>=offset&&col<offset+n){area=z;break;}offset+=n;
 }
 if(!area)return {status:'quarantined',reason:'unknown_terrain_area',area};
 const inside=outlineContains(p.rawX,p.rawY,border.m),same=area===a[3];
 if(inside===null)return {status:'quarantined',reason:'on_outline',area};
 if(inside!==same)return {status:'quarantined',reason:'grid_outline_disagreement',area};
 return {status:same?'retained':'outside',area};
}
function build({maps=MAPS,spots=false}={}){
 const input=path.join(tools,'inputs/forever-71139-20261208'),buildDir=path.join(tools,'builds/enrichment-001');
 const inputs=[],manifest=read(path.join(buildDir,'build-manifest.json')),inputManifest=read(path.join(input,'manifest.json'));
 function checked(base,entry){const bytes=fs.readFileSync(path.join(base,entry.path));assert.equal(sha(bytes),entry.sha256,'Input hash changed: '+entry.path);inputs.push({path:path.relative(tools,path.join(base,entry.path)).replaceAll('\\','/'),sha256:entry.sha256});return bytes;}
 for(const entry of inputManifest.files.filter(e=>/^forever\/ForeverDB(?:_Full)?\/.*\.lua$/.test(e.path)))checked(input,entry);
 function json(name){return JSON.parse(checked(buildDir,manifest.files.find(e=>e.path===name)));}
 const summary=json('summary.json'),details=json('details.json'),enrichment=json('enrichment.json');
 assert.equal(summary.meta.coordinateScale,1000);assert.equal(enrichment.meta.parentRevision,summary.meta.revision);assert.deepEqual(details.meta,summary.meta);
 const registryPath=path.join(tools,'lib/source-kinds.json'),registry=read(registryPath);
 inputs.push({path:'lib/source-kinds.json',sha256:sha(fs.readFileSync(registryPath))});
 const base=readFolder(path.join(input,'forever/ForeverDB'),new Set(['umaa','umap','zbord']));
 const full=readFolder(path.join(input,'forever/ForeverDB_Full'),new Set(['agrid','zbord']));
 const assignments=[...base.rows.umaa.keys()].map(k=>base.get('umaa',k));
 const geometry=new Map();
 const supplement=spots&&require('../../dbslim/lib/gather-spots.cjs').apply(summary,details,enrichment,inputs,classify,id=>{
  if(!geometry.has(id)){
   const a=assignments.find(row=>row[1]===id);
   geometry.set(id,[a,full.get('agrid',a[2]),full.get('zbord',a[3])||base.get('zbord',a[3])]);
  }
  return geometry.get(id);
 });
 const selected=Object.entries(enrichment.objectKinds).filter(([,k])=>['mining','herbalism'].includes(k)).map(([key,kind])=>{
  const s=summary.sources[key];assert.equal(s.type,'object');assert.equal(registry.entries[s.id]?.name,s.name);assert.equal(registry.entries[s.id]?.kind,kind);return {...s,key,kind};
 }).sort((a,b)=>a.id-b.id);
 const zones=[],zoneReports=[],excluded=[],skipped=[];
 const mapIDs=maps==='all'?Object.keys(summary.zones).map(Number).filter(id=>summary.zones[id].mapType===3).sort((a,b)=>a-b):[...new Set(maps)].sort((a,b)=>a-b);
 for(const id of mapIDs){
  const skip=reason=>skipped.push({id,name:summary.zones[id]?.name||String(id),reason});
  if(summary.zones[id]?.mapType!==3){skip('not_outdoor_zone');continue;}
  const aa=assignments.filter(a=>a[1]===id);
  if(aa.length!==1){skip(aa.length?'ambiguous_map_assignment':'missing_map_assignment');continue;}
  const a=aa[0];
  if(JSON.stringify([a[4],a[5],a[6],a[7]])!=='[0,0,1,1]'||!(a[11]>a[8]&&a[12]>a[9])){skip('unsupported_map_projection');continue;}
  const grid=full.get('agrid',a[2]),border=full.get('zbord',a[3])||base.get('zbord',a[3]);
  if(!grid||!border?.m){skip('missing_boundary_data');continue;}
  if(border.ui!==id||border.c!==a[2]){skip('boundary_identity_mismatch');continue;}
  const groups=new Map();let raw=0;
  for(const s of selected){const flat=details.locations[s.locationKey]?.[id];if(!flat)continue;assert.equal(flat.length%2,0);assert.equal(flat.length/2,s.zones[id]);
   const rid=s.kind+':'+encodeURIComponent(s.name);if(!groups.has(rid))groups.set(rid,{id:rid,name:s.name,kind:s.kind,points:new Map()});const g=groups.get(rid);
   for(let i=0;i<flat.length;i+=2){raw++;const x=flat[i],y=flat[i+1],key=x+','+y;
    if(!g.points.has(key))g.points.set(key,{id:id+'/'+rid+'/'+x+'/'+y,x:x/1000,y:y/1000,rawX:x,rawY:y,sourceIDs:[],sourceKeys:[]});
    const p=g.points.get(key);p.sourceIDs.push(s.id);p.sourceKeys.push(s.key);
   }
  }
  const report={id,name:summary.zones[id].name,area:a[3],rawSourcePositions:raw,input:0,retained:0,outside:0,quarantined:0,reasons:{},resources:[]},resources=[];
  for(const g of [...groups.values()].sort((a,b)=>a.id.localeCompare(b.id,'en'))){
   const points=[...g.points.values()].sort((a,b)=>a.rawX-b.rawX||a.rawY-b.rawY),kept=[];
   const row={id:g.id,input:points.length,retained:0,outside:0,quarantined:0};report.input+=points.length;
   for(const p of points){const c=classify(p,a,grid,border);row[c.status]++;report[c.status]++;
    if(c.status==='retained')kept.push(p);else {excluded.push({map:id,resource:g.id,...p,...c});if(c.reason)report.reasons[c.reason]=(report.reasons[c.reason]||0)+1;}
   }
   report.resources.push(row);
   if(kept.length)resources.push({id:g.id,name:g.name,kind:g.kind,count:kept.length,sourceIDs:[...new Set(kept.flatMap(p=>p.sourceIDs))].sort((a,b)=>a-b),sourceKeys:[...new Set(kept.flatMap(p=>p.sourceKeys))].sort(),points:kept});
  }
  assert.equal(report.input,report.retained+report.outside+report.quarantined);zoneReports.push(report);zones.push({id,name:report.name,resources});
 }
 const revision=sha(JSON.stringify({policy:POLICY,inputs,zones}));
 const report={policy:POLICY,revision,inputs,requested:mapIDs,skipped,zones:zoneReports,totals:zoneReports.reduce((a,z)=>{for(const k of ['input','retained','outside','quarantined'])a[k]+=z[k];return a;},{input:0,retained:0,outside:0,quarantined:0}),excluded};
 if(supplement)report.supplement=supplement;
 return {zones,report,revision,sourceRevision:summary.meta.revision,credit:summary.meta.credit,notices:path.join(buildDir,'notices')};
}
module.exports={build,classify,outlineContains,POLICY,MAPS};
