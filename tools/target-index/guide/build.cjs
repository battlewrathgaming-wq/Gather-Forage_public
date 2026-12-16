'use strict'
// Build the existing Field Guide with the full evidence reader in a private test tree.
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
const packages=require('../bench/packages/build.cjs')
const {literal}=require('../bench/generate.cjs')
const {readFolder}=require('../../dbslim/lib/lua-reader.cjs')
const root=path.resolve(__dirname,'../../..')
const guide='GatherNext_FieldGuideLab', inspection='GatherNext_MapInspectionLab'
const presentation=path.join(root,'research/presentation-scaffold/2026-12-10')
const study=path.join(root,'research/map-inspection/2026-12-11/native')
const read=p=>fs.readFileSync(p,'utf8').replace(/\r/g,'')
const pinned=[2589,2592,2318,2770,765,2447,2450]
function build(out,{guidance=false,indexName='forever-001'}={}) {
  fs.mkdirSync(out)
  const temp=fs.mkdtempSync(path.join(out,'.generate-'))
  const dest=path.join(out,guide)
  const base=path.resolve(__dirname,'../builds',indexName)
  try {
    const {revision,variants}=packages(temp,base)
    const index=JSON.parse(read(path.join(base,'index.json')))
    fs.cpSync(path.join(presentation,'addons',guide),dest,{recursive:true})
    fs.cpSync(path.join(study,'addons',inspection),path.join(out,inspection),{recursive:true})
    const names=['GatherNext_Data_Kalimdor','GatherNext_Data_EasternKingdoms']
    let config=read(path.join(temp,'two/config.lua')).slice(7)
    names.forEach((name,i)=>{
      const old='GatherNext_BenchZones'+(i+1)
      config=config.replaceAll(old,name)
      fs.mkdirSync(path.join(out,name))
      fs.copyFileSync(path.join(temp,'two',old,'Data.lua'),path.join(out,name,'Data.lua'))
      fs.writeFileSync(path.join(out,name,name+'.toc'),'## Interface: 16001\n## Title: Gather & Forage - '+name.split('_').pop()+' (Field Guide Lab)\n## Version: 0.3.13\n## LoadOnDemand: 1\nData.lua\n')
    })
    const dataFile=path.join(dest,'TargetData.lua')
    const original=read(dataFile)
    const start=original.indexOf('-- WorkBudget\n')
    assert(start>0)
    const reviewed=original.slice(0,original.indexOf('["zones"]')).split('["materials"]=')[1].trim().slice(0,-1)
    assert.equal((reviewed.match(/\["primary"\]/g)||[]).length,pinned.length)
    const methods={},gather={}
    for(const id of Object.keys(index.zones)){
      const rows=JSON.parse(read(path.join(base,'zones',id+'.json')))
      for(const [key,item] of Object.entries(rows.items)){
        const mm=methods[key]??={}
        for(const m of Object.keys(item.methods)) mm[m]=true
        for(const n of item.nodes) gather[key]=n.method
      }
    }
    const materials={}
    // Use the icon file ID from the same pinned ForeverDB input as the index.
    const icons=readFolder(path.join(root,'tools/dbslim/inputs/forever-71139-20261208/forever/ForeverDB'),new Set(['item']))
    assert.equal(icons.meta.hash,'b621112fc4b55501')
    for(const [id,entry] of Object.entries(index.items)){
      const iconID=icons.get('item',id)?.[8]
      assert(Number.isSafeInteger(iconID)&&iconID>0,'Invalid icon for '+id)
      const m=methods[id]||{}
      // No inferred default target inclusion for an ambiguous method or by-product.
      const keys=Object.keys(m)
      materials[id]={name:entry.name,iconID,kind:gather[id]?'node':keys.length?'creature':'empty',
        primary:keys.length===1&&!gather[id]?keys[0]:false,method:gather[id]|| (keys.length===1?keys[0]:false)}
    }
    const ranks=read(path.join(temp,'byItem.lua')).slice(7)
    const head=original.slice(0,original.indexOf('N.data='))
    fs.writeFileSync(dataFile,head+'N.data={revision="'+revision+'",materials='+reviewed+',zones={}}\n'+
      'Guide.expanded={config='+config+',directory='+ranks+',catalog='+literal(materials)+'}\n'+original.slice(start))
    for(const file of ['reader.lua','session.lua']) fs.copyFileSync(path.join(__dirname,'../bench/packages',file),path.join(dest,file))
    fs.copyFileSync(path.join(__dirname,'Provider.lua'),path.join(dest,'Provider.lua'))
    const toc=path.join(dest,guide+'.toc')
    for(const name of ['Core.lua','README.md',guide+'.toc']){
      const file=path.join(dest,name)
      fs.writeFileSync(file,read(file).replaceAll('0.3.12-dev','0.3.14-dev'))
    }
    const inspectionNotes=path.join(out,inspection,'README.md')
    fs.writeFileSync(inspectionNotes,read(inspectionNotes).replace('Field Guide can request recorded locations for seven sample materials across The Barrens and Durotar.', 'The expanded Field Guide can request recorded locations across 48 maps.'))
    fs.writeFileSync(toc,read(toc).replace('Placeholder data only. /gnstyle', 'Indexed sources, session only. /gnstyle data for diagnostics.')
      .replace('TargetData.lua','TargetData.lua\nreader.lua\nsession.lua\nProvider.lua'))
    fs.copyFileSync(path.join(base,'manifest.json'),path.join(dest,'index-manifest.json'))
    if(guidance)require('./guidance/build.cjs')(dest)
    return {guide,inspection,study,revision,variants}
  } finally {
    fs.rmSync(temp,{recursive:true})
  }
}
module.exports={build,study,guide,inspection,presentation}
if(require.main===module){
  assert(process.argv[2],'Supply a fresh staging directory')
  console.log(build(path.resolve(process.argv[2]),{guidance:process.argv.includes('--guidance')}).revision)
}
