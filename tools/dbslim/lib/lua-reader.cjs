// Restricted generated-Lua reader shared by offline audits; no Lua execution.
const fs=require('node:fs'),path=require('node:path');
function literal(s){
 let i=0;
 const ws=()=>{while(/\s/.test(s[i]||'')&&i<s.length)i++;};
 function value(){ws();let c=s[i];
  if(c==='"'){let out='';i++;while(i<s.length){c=s[i++];if(c==='"')return out;if(c==='\\'){c=s[i++];const escapes={n:'\n',r:'\r',t:'\t','\\':'\\','"':'"'};if(c in escapes)out+=escapes[c];else if(/[0-9]/.test(c)){let digits=c;while(digits.length<3&&/[0-9]/.test(s[i]||''))digits+=s[i++];out+=String.fromCharCode(+digits);}else throw Error('Unknown string escape');}else out+=c;}throw Error('Unclosed string');}
  if(c==='{'){i++;const out=Object.create(null);let index=1;ws();while(s[i]!=='}'){
    let k;ws();if(s[i]==='['){i++;k=value();ws();if(s[i++]!==']')throw Error('Key close');ws();if(s[i++]!=='=')throw Error('Key assign');}
    else {const m=/^([A-Za-z_][A-Za-z0-9_]*)\s*=/.exec(s.slice(i));if(m){k=m[1];i+=m[0].length;}}
    if(k===undefined)k=index++;
    if(Object.hasOwn(out,k))throw Error('Duplicate literal key '+k);
    out[k]=value();ws();if(s[i]===','||s[i]===';'){i++;ws();}else if(s[i]!=='}')throw Error('Table separator '+s.slice(i,i+30));
   }i++;return out;}
  const m=/^(?:-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|true\b|false\b|nil\b)/.exec(s.slice(i));
  if(!m)throw Error('Nonliteral '+s.slice(i,i+50));i+=m[0].length;return m[0]==='nil'?null:m[0]==='true'?true:m[0]==='false'?false:Number(m[0]);
 }
 const result=value();ws();if(i!==s.length)throw Error('Trailing nonliteral '+s.slice(i));return result;
}
const wanted=new Set(['meta','item','npc','obj','drop','odrop','idrop','skin','vend','spw','spm','spz','src','umap','umaa','area','sobj','oskill','ctype','seen','rew','quest','smake','dis','fish']);
function readFolder(folder, selectedTables=wanted){const rows={};let meta,bytes=0;
 for(const file of fs.readdirSync(folder).filter(f=>f.endsWith('.lua')).sort()){const source=fs.readFileSync(path.join(folder,file),'utf8');bytes+=Buffer.byteLength(source);let table;
  for(const line of source.split(/\r?\n/)){
   if(line.startsWith('D.meta = ')){meta=literal(line.slice(9));continue;}
   const header=/local t = D\.(\w+)/.exec(line);if(header){table=header[1];continue;}
   if(!selectedTables.has(table))continue;
   const m=/^t\[("(?:\\.|[^"\\])*"|\d+)\]=(.*)$/.exec(line);
   if(m){const key=String(literal(m[1])),target=rows[table]??=new Map();if(target.has(key))throw Error('Duplicate source record '+table+'/'+key);target.set(key,m[2]);}
   else if(line.startsWith('t['))throw Error('Unsupported generated record '+table);
  }
 }return {rows,meta,bytes,get(t,id){const raw=rows[t]?.get(String(id));return raw===undefined?undefined:literal(raw);}};
}

module.exports={literal,readFolder};
