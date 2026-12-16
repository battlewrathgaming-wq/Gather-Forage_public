local _,N=...
local V,L=N.view,N.L
local owner='GatherNext_MapInspectionLab'
local function suppress(value)
 local general=GatherNextResourceMapLab
 if general and general.renderer and general.renderer.map then general.SuppressOverview(owner,value)end
end
function N.End(returning,reason)
 if N.ending then return end
 N.ending=true;local c=N.current;local opened=N.openedMap;N.openedMap=nil
 N.Cancel();if V.map then V:Clear()end
 if returning and V.map and V.map:IsShown()then HideUIPanel(V.map)end
 suppress(false);N.ending=nil
 if c then
  if returning and c.request.onReturn then c.request.onReturn(c.request.returnTo)
  elseif c.request.onExit then c.request.onExit(c.request.returnTo,reason or 'closed')end
 end
end
function N.Open(request)
 if not WorldMapFrame and C_AddOns then C_AddOns.LoadAddOn('Blizzard_WorldMap')end
 if not N.Attach(WorldMapFrame)then return false,'Native map unavailable'end
 local general=GatherNextResourceMapLab
 if general and not general.inspectionSuppressionVersion then return false,'Resource Map Lab needs the inspection suppression update'end
 local ok,c=pcall(N.Begin,request);if not ok then return false,c end
 V:Clear();N.opening=true;suppress(true)
 local opened=not V.map:IsShown();N.openedMap=N.openedMap or opened
 local success,err=pcall(function()
  if opened then if OpenWorldMap then OpenWorldMap()elseif ShowUIPanel then ShowUIPanel(V.map)else error('Native map entry unavailable')end end
  assert(V.map:IsShown(),'Native map did not open');V.map:SetMapID(request.mapID);assert(V.map:GetMapID()==request.mapID,'Map selection unavailable')
  V:Header(c);V:Schedule(true)
 end)
 N.opening=nil
 if not success then N.End(true);return false,err end
 return true
end
function N.Launch(sourceKey,origin)
 local r=N.NewRequest(sourceKey,origin);r.onReturn=function()N.ShowLauncher()end
 local ok,err=N.Open(r);if ok then if N.launcher then N.launcher:Hide()end else print(L.UNAVAILABLE:format(tostring(err)))end
end
function N.ShowLauncher()
 if not N.launcher then
  local f=N.Box(UIParent,380,340);N.launcher=f;f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:EnableMouse(true)
  local title=N.Text(f,L.LAB,19);title:SetPoint('TOPLEFT',18,-18)
  local hint=N.Text(f,L.FIXTURE,11);hint:SetPoint('TOPLEFT',18,-48)
  for i,row in ipairs({{L.ENTRY_MATERIAL,false,'Finder'},{L.ENTRY_NPC,'npc:3272','Finder'},{L.ENTRY_SMALL,'npc:3376','Finder'},{L.ENTRY_OBJECT,'object:3715','Finder'},{L.ENTRY_SEEKER,'npc:3272','Seeker'}})do
   local key,origin=row[2]or nil,row[3];local b=N.Button(f,row[1],344,function()N.Launch(key,origin)end);b:SetPoint('TOPLEFT',18,-76-(i-1)*37)
  end
  local note=N.Text(f,L.PLACEHOLDER_NOTE,11);note:SetWidth(344);note:SetWordWrap(true);note:SetPoint('TOPLEFT',18,-268)
  local close=N.Button(f,L.CLOSE,90,function()f:Hide()end);close:SetPoint('BOTTOMRIGHT',-18,10)
 end
 N.launcher:Show()
end
SLASH_GATHERNEXTMAPINSPECTION1='/gninspect'
SlashCmdList.GATHERNEXTMAPINSPECTION=function(command)
 local cmd=(command or ''):lower():match('^%s*(.-)%s*$')
 if cmd=='zone'then N.Launch(nil,'Finder')elseif cmd=='source'then N.Launch('npc:3272','Finder')elseif cmd=='seeker'then N.Launch('npc:3272','Seeker')
 elseif cmd=='clear'then N.End(false)
 elseif cmd=='status'then local c=N.current;if not c then print(L.NO_VIEW)else print(L.STATUS:format(c.ready and L.READY or L.BUILDING,#c.points,#c.groups,c.stats.slices,c.stats.maxMS));print(L.REUSE_STATUS:format(c.stats.displayCached and L.YES or L.NO,c.stats.pins,c.stats.placements))end
 else N.ShowLauncher()end
end
