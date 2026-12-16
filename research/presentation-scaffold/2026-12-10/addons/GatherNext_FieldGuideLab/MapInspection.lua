-- Optional, session-only handoff. No production query, post or goal store is modified.
local _,N=...
local W,L,J=N.W,N.L,N.journey
local function lab()return GatherNextMapInspectionLab end
if not lab()then return end -- Optional dependency order; standalone scaffold keeps its old fixtures.
function N.BuildInspectionTargets()
 if N.expanded then return N.Show("targets") end
 if N.targets.Sync(true)==false then return false end
 if not N.targets.supported then N.Feedback(L.targets.noZone);return false end
 N.Show("targets");return true
end
local session
local oldShow=N.Show
function N.Show(id)
 if N.expanded and id=="targets" and #J.selected>0 and not N.expanded.open(J.seekerZone) then return false end
 if N.expanded and id~="targets" then N.expanded.release("seeker") end
 if session then session=nil;local I=lab();if I and I.current then I.End(false,'superseded')end end
 if N.targets.link then N.targets.link:Hide()end
 oldShow(id)
 return true
end
local function finish(token,reason)
 if session~=token then return end
 session=nil
 if reason=='superseded'then return end
 -- Opening a map doesn't mutate the originating page's query, selection or scrolls.
 N.Show(token.page)
 local p=N.pages[token.page]
 if token.zoneOffset and p.zoneScroll then p.zoneScroll:Step(token.zoneOffset-p.zoneScroll.offset)end
 if token.sourceOffset and p.sourceScroll then p.sourceScroll:Step(token.sourceOffset-p.sourceScroll.offset)end
 if token.targetOffset and p.list then p.list:Step(token.targetOffset-p.list.offset)end
end
function N.OpenInspection(scope,entry)
 local I,T=lab(),N.targets
 local seeker=N.current=="targets"
 local m
 if seeker then
  m=T.state.current
  if m and not entry then entry=m.tabs[m.tab].focus or m.node end
 else
  m=T.FinderMaterial()
  local rows=N.InspectionRows()
  entry=rows and rows[J.source] and rows[J.source].entry
 end
 if not m or (scope~="zone" and not entry)then N.Feedback(L.targets.noRecorded);return false end
 local data=T.Locations(m)
 local sourceKey=scope~="zone" and entry.inspectKey or nil
 local p=N.pages[N.current]
 local token={page=N.current,zoneOffset=p.zoneScroll and p.zoneScroll.offset,sourceOffset=p.sourceScroll and p.sourceScroll.offset,targetOffset=p.list and p.list.offset}
 local request=I.NewRequest(sourceKey,seeker and 'Seeker'or 'Finder',data)
 request.returnTo.page=token.page;request.returnTo.query=J.query;request.returnTo.zone=J.zone;request.returnTo.source=J.source
 request.returnTo.zoneOffset=token.zoneOffset;request.returnTo.sourceOffset=token.sourceOffset;request.returnTo.targetOffset=token.targetOffset
 request.onReturn=function()finish(token,'return')end
 request.onExit=function(_,reason)finish(token,reason)end
 session=token
 local ok,err=I.Open(request)
 if not ok then if session==token then session=nil end;N.Feedback(string.format(L.MI_FAILED,tostring(err)));return false end
 N.root:Hide();return true
end
local oldOpen=N.OpenMap
function N.OpenMap(planning)
 if planning then
  if N.targets.Sync(true)==false then return false end
  if N.expanded and not N.expanded.open(N.targets.zone,"planning") then return false end
  local map=WorldMapFrame
  local previous=map and map.IsShown and map:IsShown() and map:GetMapID()
  if not oldOpen(true) and not N.mapActive then
   if N.expanded then N.expanded.release("planning") end
   return false
  end
  if N.targets.supported and map and map.SetMapID then
   N.previousMapID=previous
   N.journeyMapID=N.ZoneMapIDs[J.seekerZone]
   map:SetMapID(N.journeyMapID);N.SyncKitMap()
  end
  return true
 end
 if N.current=='sources'or N.current=='nodes'or N.current=='targets'then return N.OpenInspection('source')end
 return oldOpen(planning)
end
local refresh=N.RefreshJourney
local endMap=N.EndMap
function N.EndMap()
 if N.expanded then N.expanded.release("planning") end
 endMap()
end
function N.RefreshJourney()
 N.targets.Sync();refresh();local p=N.pages[N.current];if not p then return end
 if N.expanded and not N.cacheHook then
  N.cacheHook=true
  N.root:HookScript("OnHide",function() N.expanded.release("seeker") end)
 end
 if N.current=='sources'or N.current=='nodes'then
  if not p.materialLocations then
   p.materialLocations=W.IconButton(p,L.MI_ZONE,'INV_Misc_Spyglass_01',934,-2,function()N.OpenInspection('zone')end)
   p.materialLocations:SetMotionScriptsWhileDisabled(true)
   W.Bind(p.materialLocations,'OnEnter','material locations tooltip',function()
    if GameTooltip then GameTooltip:SetOwner(p.materialLocations,'ANCHOR_BOTTOM');GameTooltip:SetText(L.MI_ZONE);GameTooltip:AddLine(L.MI_ZONE_HINT,1,1,1,true);GameTooltip:Show()end
   end)
   W.Bind(p.materialLocations,'OnLeave','material locations tooltip',function()if GameTooltip then GameTooltip:Hide()end end)
  end
  p.materialLocations:SetShown(p.zoneScroll:IsShown());p.materialLocations:SetEnabled(N.InspectionRows()~=nil)
  p.location:SetEnabled(N.InspectionRows()~=nil)
  if N.InspectionRows()then N.Feedback(L.targets.report) end
 elseif N.current=="setup" then
  p.buildHint:SetText(L.targets.buildHint)
 elseif N.current=="targets" then N.targets.Targets()end
end
