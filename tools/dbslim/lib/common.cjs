'use strict';
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const ROOT=path.resolve(__dirname,'..');
const sha=data=>crypto.createHash('sha256').update(data).digest('hex');
function sortObject(v){
  if(Array.isArray(v))return v.map(sortObject);
  if(v&&typeof v==='object')return Object.fromEntries(Object.keys(v).sort((a,b)=>a.localeCompare(b,'en',{numeric:true})).map(k=>[k,sortObject(v[k])]));
  return v;
}
const json=v=>JSON.stringify(sortObject(v),null,2)+'\n';
function safe(root,relative){
  if(typeof relative!=='string'||path.isAbsolute(relative))throw Error('Expected relative artifact path');
  const resolved=path.resolve(root,relative),rel=path.relative(root,resolved);
  if(!rel||rel==='..'||rel.startsWith('..'+path.sep))throw Error('Path escapes artifact directory: '+relative);
  return resolved;
}
function readJSON(file){return JSON.parse(fs.readFileSync(file,'utf8').replace(/^\uFEFF/,''));}
function write(root,name,data){const file=safe(root,name);fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,data);}
function inventory(root){
  const result=[];
  function walk(dir){
    for(const e of fs.readdirSync(dir,{withFileTypes:true}).sort((a,b)=>a.name.localeCompare(b.name))){
      const full=path.join(dir,e.name);
      if(e.isSymbolicLink())throw Error('Symlink not allowed: '+full);
      if(e.isDirectory())walk(full);
      else{const bytes=fs.readFileSync(full);result.push({path:path.relative(root,full).replace(/\\/g,'/'),bytes:bytes.length,sha256:sha(bytes)});}
    }
  }
  walk(root);return result;
}
function verify(root,manifest){
  if(manifest.schema!==1||!Array.isArray(manifest.files))throw Error('Unsupported input manifest');
  const actual=inventory(root).filter(f=>f.path!=='manifest.json');
  const expected=new Set();
  for(const f of manifest.files){if(expected.has(f.path))throw Error('Duplicate manifest file');expected.add(f.path);const file=safe(root,f.path),bytes=fs.readFileSync(file);if(bytes.length!==f.bytes||sha(bytes)!==f.sha256)throw Error('Input hash mismatch: '+f.path);}
  if(actual.some(f=>!expected.has(f.path)))throw Error('Unmanifested snapshot input');
}
function stage(area,label){
  if(!/^[a-zA-Z0-9][a-zA-Z0-9._-]*$/.test(label))throw Error('Unsafe build/snapshot label');
  const parent=path.join(ROOT,area);fs.mkdirSync(parent,{recursive:true});
  const final=safe(parent,label);if(fs.existsSync(final))throw Error('Refusing to overwrite existing artifact: '+final);
  const temporary=fs.mkdtempSync(path.join(parent,'.pending-'));
  return {temporary,final,commit(){fs.renameSync(temporary,final);}};
}
function args(argv){const out={};for(let i=0;i<argv.length;i+=2){if(!argv[i].startsWith('--')||!argv[i+1]||argv[i+1].startsWith('--'))throw Error('Expected --option value');out[argv[i].slice(2)]=argv[i+1];}return out;}
module.exports={ROOT,sha,json,safe,readJSON,write,inventory,verify,stage,args,sortObject};
