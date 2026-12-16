// Only runs inside the isolated source kit, after fresh assembly.
'use strict'
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
const version='1.0.0-rc.1'
const stage=path.join(__dirname,'research/presentation-scaffold/2026-12-16/guidance-0.3.40-dev')
const out=path.join(__dirname,'dist')
const guide='GatherNext_FieldGuideLab', map='GatherNext_MapInspectionLab', viewer='GatherNext_ResourceOverview'
const titles={
  [guide]:'Field Guide',[map]:'Map Inspection',[viewer]:'Resource Overview',
  GatherNext_Data_Kalimdor:'Kalimdor',GatherNext_Data_EasternKingdoms:'Eastern Kingdoms'
}
assert.deepEqual(fs.readdirSync(stage).sort(),Object.keys(titles).sort())
fs.mkdirSync(out)
const main=path.join(out,guide)
function change(file,pairs){
  let src=fs.readFileSync(file,'utf8').replaceAll('\r','')
  for(const [old,value] of pairs){
    assert(old instanceof RegExp ? old.test(src) : src.includes(old),file+' missing '+old)
    src=src.replace(old,()=>value)
  }
  fs.writeFileSync(file,src)
}
for(const [name,title] of Object.entries(titles)){
  const dir=path.join(out,name)
  fs.cpSync(path.join(stage,name),dir,{recursive:true,filter:file=>path.basename(file)!=='notices'})
  const toc=path.join(dir,name+'.toc')
  const fields=[[/^## Title: .+$/m,'## Title: Gather & Forage - '+title],
    [/^## Version: .+$/m,'## Version: '+version+'\n## Author: Battle_wrath\n## X-License: GPL-3.0-only (see Field Guide LICENSE.txt)']]
  if(name===guide)fields.push([/^## Notes: .+$/m,'## Notes: Find materials, plan gathering routes and track goals. /gnstyle'])
  change(toc,fields)
  for(const line of fs.readFileSync(toc,'utf8').split('\n')){
    if(line.trim()&&!line.startsWith('#'))assert(fs.existsSync(path.join(dir,line.trim())),line)
  }
}
change(path.join(main,'Core.lua'),[['0.3.40-dev',version]])
change(path.join(main,'Locale-enUS.lua'),[
  ['Field Guide lab - indexed sources','Gather & Forage - indexed sources'],
  ['Enable Map Inspection Lab to test this connected map view.','Enable Gather & Forage - Map Inspection and reload the UI.']
])
const readme=path.join(main,'README.md')
change(readme,[['# Field Guide 0.3.40-dev · Seeker','# Gather & Forage '+version],
 ['Pathseeker is the default in this lab.','Pathseeker is the default.'],
 ['Your previous Field Guide choices carry over from 0.3.25-dev through 0.3.27-dev.','This release keeps your existing Field Guide character settings.']])
const install=fs.readFileSync('INSTALL.md','utf8').trim()
change(readme,[['## Open the Guide',install+'\n\n## Open the Guide']])
for(const file of ['LICENSE.txt','CREDITS.txt','MIT.txt','notices'])fs.cpSync(path.join(__dirname,file),path.join(main,file),{recursive:true})
console.log('Release tree ready',out)
