'use strict'
// Apply the RC review to a fresh stage only. Keep all previous stages reproducible.
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
module.exports=function(dest,name,read,write,edit){
  const companion='GatherNext_MapInspectionLab'
  const map=path.join(dest,'..',companion)
  function change(file,edits,folder=dest){
    let src=read(folder,file)
    for(const [key,value] of edits){
      if(typeof key==='string')src=edit(src,key,value)
      else {
        const result=src.replace(key,value)
        assert.notEqual(result,src,'Missing assembly boundary '+key)
        src=result
      }
    }
    fs.writeFileSync(path.join(folder,file),src)
  }
  change(name+'.toc',[
    ['Standalone presentation scaffold. ',''],
    ['## OptionalDeps: '+companion,'## Dependencies: '+companion],
    ['Guidance.lua','Goals.lua\nBookmarks.lua\nGuidance.lua']
  ])
  for(const file of ['Bookmarks.lua','Goals.lua'])write(file,read(__dirname,file))
  write('Locale-enUS.lua',read(dest,'Locale-enUS.lua')+'\n'+read(__dirname,'Review-enUS.lua'))
  change('Core.lua',[
    [/^ W.Text\(f,L.LAB.*\n W.Button\(f,L.CHECK.*\n/m,''],
    ['else N.Show(N.builders[cmd] and cmd or "materials")end',
      'else N.Show("materials")end']
  ])
  change('Journey.lua',[
    [/ local sets=\{\{4,5,6\}[\s\S]*?\n p.matchPanel=/,' N.StarShelf(p,card,bindCard)\n p.matchPanel='],
    ['function N.SelectFixtureMaterial(id)','function N.SelectFixtureMaterial(id,zone)'],
    ['J.zone=N.expanded.prepare(chosen)','J.zone=N.expanded.prepare(chosen)\n  if zone then J.zone=zone end'],
    [/local oldSlash=SlashCmdList.GATHERNEXTFIELDGUIDELAB[\s\S]*$/,'']
  ])
  change('Pages.lua',[[/local function starTabs[\s\S]*?local function seekerTabs/,'local function seekerTabs']])
  change('SeekerJourney.lua',[
    ['function N.SelectFixtureMaterial(id)','function N.SelectFixtureMaterial(id,zone)'],
    ['then oldSelect(id);return','then oldSelect(id,zone);return'],
    ['table.remove(J.selected,i);J.drafts[id]=nil','table.remove(J.selected,i);J.drafts[id]=nil;N.goals.sync()'],
    ['edit.entry.goal=number','N.goals.set(edit.entry,number)'],
    ['if not review then p.empty=W.Text(p,L.EMPTY_SELECTION,22,rowY,1100,50,16,"muted")end',
      'p.empty=W.Text(p,L.EMPTY_SELECTION,22,rowY,1100,50,16,"muted")'],
    ['p.list:SetShown(any);p.buildHint:SetShown(any)','p.list:SetShown(any)\n   if p.build then p.buildHint:SetShown(any)'],
    ['p.build:SetAlpha(any and 1 or .4)','p.build:SetAlpha(any and 1 or .4) end'],
    ['{22,500,830,1045}','{22,460,720,925}'],
    ['{470,310,200,150}','{425,245,190,228}'],
    ['review and 470','review and 425'],
    ['review and 488','review and 448'],
    ['review and 310','review and 245'],
    ['818,4,200,44,17','708,4,190,44,17'],
    ['1033,4,100,44,17','913,4,225,44,15'],
    ['entry.goal and ((J.progress[entry.id]or 0).." / "..entry.goal)or"-"','N.goals.label(entry)'],
    ['N.Feedback(string.format(L.MATERIAL_STAR_PREVIEW,J.item.name))','N.targets.ToggleStar("item:"..J.item.id);N.RefreshJourney()'],
    ['tip(h.star,L.MATERIAL_STAR)','tip(h.star,function()return N.targets.stars["item:"..J.item.id] and L.MATERIAL_UNSTAR or L.MATERIAL_STAR end)'],
    ['N.Feedback(string.format(L.MATERIAL_LINK_PREVIEW,J.item.id,J.item.name))','N.targets.Link({source={kind="item",id=J.item.id}})']
  ])
  for(const file of ['TargetActions.lua','Targets.lua'])
    change(file,[['N.stars[b.starKey]=not N.stars[b.starKey] or nil','N.ToggleStar(b.starKey,b.entry)']])
  change('Guidance.lua',[
    ['E.Goals={Get=function()return nil end} -- arrival never constitutes loot',
     'E.Goals=G.goals\nfunction E.Goals.track(id,active) return E.SetMaterialTracking(id,active) end'],
    ['    E.ZoneSize=function()','    E.Goals.seed()\n    E.ZoneSize=function()']
  ])
  change('Character.lua',[
    ['result[#result+1]={id=entry.id,goal=integer(entry.goal,1,1000000) and entry.goal or nil}',
     'local amount=integer(entry.goal,1,1000000) and entry.goal or nil\n            result[#result+1]={id=entry.id,goal=amount,complete=amount and entry.complete==true or nil}'],
    ['local function restore(db)',[
      'local function starNames(names,stars)',
      '    local result={}',
      '    for key,v in pairs(records(names)) do',
      '        if stars[key] and text(v,128) then result[key]=v end',
      '    end',
      '    return result',
      'end',
      'local function restore(db)'].join('\n')],
    ['T.stars=flags(db.stars)','T.stars=flags(db.stars)\n    T.starNames=starNames(db.starNames,T.stars)\n    G.goals.sync(true)'],
    ['stars=flags(T.stars),','stars=flags(T.stars),starNames=starNames(T.starNames,T.stars),']
  ])
  // A broken companion that never registered must not expose the old standalone UI.
  write('Core.lua',read(dest,'Core.lua')+'\nif not GatherNextMapInspectionLab then\n'+
    ' SlashCmdList.GATHERNEXTFIELDGUIDELAB=function()print(L.NEEDS_INSPECTION)end\nend\n')
  change('README.md',[
    ['The separate material bookmark preview and Goals progress are unfinished. Checking a site never credits loot.',read(__dirname,'Review.md').trim()]
  ])
  change(companion+'.toc',[
    [/^## Notes: .*/m,'## Notes: Required map display for Gather & Forage.'],
    ['0.1.7-dev','0.1.8-dev'],['Fixture.lua\n','']
  ],map)
  fs.unlinkSync(path.join(map,'Fixture.lua'))
  change('Core.lua',[
    [/function N.Launch[\s\S]*?SLASH_GATHERNEXTMAPINSPECTION1=/,'SLASH_GATHERNEXTMAPINSPECTION1='],
    [/ if cmd=='zone'.*\n elseif cmd=='clear'/," if cmd=='clear'"],
    ['elseif cmd==\'status\'then','else '],[' else N.ShowLauncher()end',' end']
  ],map)
  change('Inspection.lua',[
    [' d=d or N.fixture',' assert(d,"Inspection data required")'],
    ['local d=request.data or N.fixture','local d=assert(request.data,"Inspection data required")']
  ],map)
  change('View.lua',[
    [/;icon:SetTexture\(N.fixture.material.icon\)/,''],
    [/;self.icon:SetTexture\(N.fixture.material.icon\)/,''],
    ['N.fixture.material.name',"''"],['N.fixture.zone',"''"],
    [/ or N\.fixture/g,''],
    [/^ u\.portrait=.*\n/m,''],
    ["p.unit.portrait:SetShown(s.kind=='npc');p.unit.name:SetWidth(s.kind=='npc'and 194 or 278)","p.unit.name:SetWidth(278)"]
  ],map)
  fs.writeFileSync(path.join(map,'README.md'),read(__dirname,'Inspection.md'))
}
