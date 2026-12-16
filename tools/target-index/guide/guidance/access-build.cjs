'use strict'
const assert=require('node:assert/strict')
const fs=require('node:fs'), path=require('node:path'), crypto=require('node:crypto')
const root=path.resolve(__dirname,'../../../../research/resource-map-overview/2026-12-11/native-art')
const source=path.join(root,'addons/GatherNext_ResourceMapLab') // includes inspection suppression
const moduleName='GatherNext_ResourceOverview'

// Repack the vetted compiler output. No runtime Lua evaluation, clustering or index rebuild.
function pack(frozen,meta){
  const bytes=fs.readFileSync(path.join(frozen,'addons',meta.name,'Data.lua'))
  assert.equal(crypto.createHash('sha256').update(bytes).digest('hex'),meta.sha256)
  const data=bytes.toString()
  const pts=Array.from(data.matchAll(/\{([\d.]+),([\d.]+),"([^"]+)"\}/g),([,x,y,id])=>{
    const a=Math.round(x*1000), b=Math.round(y*1000)
    assert.equal(a/1000,+x);assert.equal(b/1000,+y)
    assert.equal(id,meta.key+'/'+a+'/'+b)
    return a+','+b+';'
  })
  const groups=Array.from(data.matchAll(/\{\["id"\]="([^"]+)",\["x"\]=([^,]+),\["y"\]=([^,]+),[^{}]*\["members"\]=\{([\d,]+)\}\}/g),
    ([,id,x,y,indices])=>{
      assert(id.startsWith(meta.key+'/'))
      return [id.slice(meta.key.length+1),x,y,indices].join(':')
    })
  assert.equal(pts.length,meta.count);assert.equal(groups.length,meta.groups)
  return '['+JSON.stringify(meta.key)+']="'+pts.join('')+'|'+groups.join(';')+'",'
}

function overview(dir,read,edit,spots){
  const frozen=path.join(root,spots?'locations-002':'release-0.5.2')
  fs.mkdirSync(dir,{recursive:true})
  const put=(file,s)=>fs.writeFileSync(path.join(dir,file),s)
  const src=file=>read(source,file)
  const manifest=JSON.parse(read(frozen,'native-manifest.json'))
  if(spots)assert.equal(manifest.revision,'16fe5b19110f490a8784996248ef410a556c06e60148fcb6c086c80985d2ce80')
  const index=read(path.join(frozen,'addons/GatherNext_ResourceMapLab'),'Index.lua')
  assert(index.includes(manifest.revision)&&index.includes(manifest.groupRevision))
  for(const pkg of manifest.packages)assert(index.includes(pkg.name))
  put('Index.lua','local _,N=...\nN.packed={\n'+manifest.packages.map(pkg=>pack(frozen,pkg)).join('\n')+'\n}\n'+
      index.slice(index.indexOf('N.payloads=')).replace(/,\["addon"\]="GatherNext_RML_[^"]+"/g,''))
  for(const file of ['Art','notices','Pins.xml','Layout.lua'])fs.cpSync(path.join(source,file),path.join(dir,file),{recursive:true})
  put('ResourceOverview.lua',read(__dirname,'ResourceOverview.lua'))
  put('Locale-enUS.lua',src('Locale-enUS.lua').split('\n').filter(line=>
    !/^    [A-Z_]+ =/.test(line)||/^    (NODE_TYPES|INFO|GROUP_CONTROLS|GROUP_CONTROLS_HINT|NO_ZONE|NO_PROFESSION|RESOURCE_HINT) =/.test(line))
    .join('\n').replace(' in this lab.','.').replace(' Lab fixture: /gnmap demo.','').split('-- Session-only')[0])
  // Drop the demo commands, profiling UI and online grouping from the standalone study.
  put('Grouping.lua',src('Grouping.lua').replace(/local function center[\s\S]*?-- Runs inside/,'-- Runs inside'))
  put('Art.lua',src('Art.lua').replace('GatherNext_ResourceMapLab',moduleName)
    .replace(/function A.BeginProbe[\s\S]*?function A.Pulse/,'function A.Pulse')
    .replace(/^.*(?:A\.probe|A\.FinishProbe).*$/gm,'').split('function A.SetStyle')[0])
  const map=src('Map.lua').split('local events=CreateFrame')[0]
  const portal=map.match(/ local p=CreateFrame\("Button",nil,self\.map\.ScrollContainer[\s\S]*?A\.Decorate\(p,icon\)/)
  assert(portal && !map.includes('SLASH_'),'Check the overview entry point')
  put('Map.lua',edit(map,portal[0],' local p=self.portal;A.Decorate(p,p.icon)'))
  let s=src('Overview.lua')
  s=edit(s,'local P=N.Performance',
    'local function skip() end\nlocal P={Start=skip,Finish=skip,Mark=skip,Count=skip,Measure=function(_,fn) return fn() end}')
  s=edit(s,' if N.professionFixture then return N.professionFixture end\n','')
  s=edit(s,' S.mapID,S.width,S.height=mapID,w,h',
    ' if S.mapID~=mapID then N.payloads={};S.validated={};S.relocated={} end\n S.mapID,S.width,S.height=mapID,w,h')
  s=edit(s,'if not payload then payload=coroutine.yield({load=r})end','if not payload then payload=N.DecodeResource(r)end')
  s=s.replace(/  if S.pending then[\s\S]*?  elseif S.worker then/,'  if S.worker then')
    .replace(/if type\(result\).*?then S.pending=result.load;break\s+elseif result==/,'if result==')
  assert(!s.includes('LoadAddOn'))
  put('Overview.lua',s)
  put(moduleName+'.toc',['## Interface: 16001','## Title: Gather & Forage - Resource overview',
    '## Notes: Optional grouped herbs and ore on the world map.',spots?'## Version: 0.5.5-dev':'## Version: 0.5.4-dev',
    '## LoadOnDemand: 1','## Dependencies: GatherNext_FieldGuideLab','Locale-enUS.lua','Index.lua',
    'Grouping.lua','Layout.lua','Overview.lua','Art.lua','Map.lua','Pins.xml','ResourceOverview.lua',''].join('\n'))
}

module.exports=function(dest,name,read,write,edit,spots){
  write('Access.lua',read(__dirname,'Access.lua'))
  write('Locale-enUS.lua',read(dest,'Locale-enUS.lua')+'\n'+read(__dirname,'Access-enUS.lua'))
  write(name+'.toc',edit(read(dest,name+'.toc'),'Character.lua','Access.lua\nCharacter.lua'))
  let character=edit(read(dest,'Character.lua'),'    local p=records(db.compass)',
    '    if number(db.minimapAngle,0,360) then G.access.angle=db.minimapAngle%360 end\n    local p=records(db.compass)')
  write('Character.lua',edit(character,'compass=anchor}', 'compass=anchor,minimapAngle=G.access.angle}'))
  const guide=edit(read(dest,'README.md'),
    'Use **/gnstyle** with Field Guide, Map Inspection and the two continent packages enabled. This build starts with an empty Seeker. Earlier lab sessions had no saved data to import.',
    'New characters start with an empty Seeker. Your previous Field Guide choices carry over from '+(spots?'0.3.25-dev through 0.3.27-dev.':'0.3.25-dev and 0.3.26-dev.'))
  const coverage=spots?'\n\nThe overview counts gathering sites by resource name. Finder and Seeker use the recorded drops for each source, so their material counts can differ. This edition includes eight Iron Deposit sites in Riverglades. The database has no recorded herb sites there.':''
  write('README.md',guide.replace('\n\n','\n\n'+read(__dirname,'Access.md').trim()+coverage+'\n\n## Guidance\n\n'))
  overview(path.join(dest,'..',moduleName),read,edit,spots)
}
