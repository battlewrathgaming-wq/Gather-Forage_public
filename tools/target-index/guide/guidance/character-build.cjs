'use strict'
// The frozen Materials stage is input only. Keep test presets out of a saving build.
module.exports=function(dest,name,read,write,edit){
  const toc=name+'.toc'
  write(toc,edit(read(dest,toc),'Indexed sources, session only.','Per-character Field Guide.')
    .replace('Locale-enUS.lua','## SavedVariablesPerCharacter: GatherNextFieldGuideCharDB\nLocale-enUS.lua')+'Character.lua\n')
  write('Character.lua',read(__dirname,'Character.lua'))
  write('SeekerJourney.lua',edit(read(dest,'SeekerJourney.lua'),
    'J.selected={{id=2770},{id=2318,goal=20},{id=2589,goal=30}}\nJ.progress={[2318]=8,[2589]=6}',
    'J.selected={}\nJ.progress={}').replace('-- Session-only selection proof.','-- Field Guide selections.'))
  const core=read(dest,'Core.lua')
  write('Core.lua',edit(core,core.split('\n').find(s=>s.includes('N.KitFixture(fixture)')),
    '  elseif cmd=="resetcompass" and N.ResetCompass then N.ResetCompass()\n'+
    '  elseif cmd=="kit" or cmd=="kit posts" then N.Show("setup");N.OpenMap(true);if cmd=="kit posts" then N.SetKitMode("posts")end'))
  const kit=read(dest,'FieldKit.lua')
  const empty='K.posts={};K.selected=0;K.serial=0'
  write('FieldKit.lua',edit(kit,'elseif N.targets then '+empty+' else seed()end','else '+empty+' end')
    .replace(/^-- Isolated.*\n/,'').replace('selected=2,posts={},dirty=true,serial=12','selected=0,posts={},dirty=true,serial=0')
    .replace(/local function seed\(\)[\s\S]*?\nseed\(\)\n/,'').split('function N.KitFixture(which)')[0])
  write('Locale-enUS.lua',read(dest,'Locale-enUS.lua')+'\n'+read(__dirname,'Character-enUS.lua'))
  const guide=read(dest,'README.md').split('\n---\n')[0]
  write('README.md',guide.replace('Applied settings survive Stop until you reload the UI or log out.',
    'Applied settings stay with your character.').replace('move the compass for this session.',
    'move the compass. Use /gnstyle resetcompass to restore the default position.')+
    '\n'+read(__dirname,'Character.md'))
}
