import path from 'node:path';import{compile,writeBuild,checkBuild,root}from'./lib/compile.mjs';
const args=process.argv.slice(2).filter(a=>a!=='--spots');let maps='all',out,check=false;
for(let i=0;i<args.length;i++){
 const a=args[i];if(a==='--zones'){const value=args[++i];if(value==='all')maps='all';else if(value==='representative')maps=[1411,1412,1413,1417,1429,1438,2521];else{if(!/^\d+(,\d+)*$/.test(value||''))throw Error('Expected all, representative or comma-separated map IDs');maps=value.split(',').map(Number);}}
 else if(a==='--out'){out=args[++i];if(!out)throw Error('Missing output path');}else if(a==='--check')check=true;else if(a==='--help'){console.log('node addons/tools/resource-map-index/build.mjs [--zones all|representative|1413,1411] [--out PATH] [--check]\nBuilds indexes/payloads/audit only; never installs. --check regenerates in memory and requires exact file/byte equality.');process.exit(0);}else throw Error('Unknown argument '+a);
}
if(check&&!out)throw Error('--check requires --out');
const result=compile({maps,spots:process.argv.includes('--spots')});out=out||path.join(root,'builds',result.index.revision);
if(check)checkBuild(result,out);else writeBuild(result,out);
console.log(JSON.stringify({operation:check?'verified':'built',output:path.resolve(out),revision:result.index.revision,...result.report.totals,skipped:result.report.skipped},null,2));
