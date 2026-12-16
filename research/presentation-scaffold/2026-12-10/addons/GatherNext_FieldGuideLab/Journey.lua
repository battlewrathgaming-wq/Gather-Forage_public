-- Session-only interactions. The staged index supplies its own catalogue and zone ordering.
local _,N=...
local W,L=N.W,N.L
local J={query="",zone=1,source=1,alternative=1,items=L.J_ITEMS,matches={}}
-- Map identities verified against the bundled zone catalogue; positions remain invented fixtures.
local mapIDs={1413,1421,1429,1438,1436,1432,1411,1426,1442,1441,1439,1424,1437,1443,1440,1431,1433,1456}
N.journey=J
N.ZoneMapIDs=mapIDs
local oldShow,oldBuild,oldOpenMap,oldEndMap=N.Show,N.Build,N.OpenMap,N.EndMap
local function isResearch() return N.current=="sources" or N.current=="nodes" end
local function byID(id) for _,item in ipairs(J.items)do if item.id==id then return item end end end
local function item() return J.item or J.items[1] end
local function kind() return J.resolvedKind or item().kind end
local function spatial() local k=kind();return k=="creature" or k=="node" or k=="unmapped" end
local function node() return item().kind=="node" end
local function total() local rows=N.InspectionRows and N.InspectionRows();return rows and #rows or not N.expanded and spatial() and 40 or 0 end
local function source(index)
 local rows=N.InspectionRows and N.InspectionRows();if rows then return rows[index]or {name="",rate="",seen=0}end
 if N.expanded then return {name="",rate="",seen=0} end
 if node() and index==0 then return {name=item().id==2775 and L.NODE_NAMES[2] or L.NODE_NAMES[1],rate=L.MINING,seen=212-(J.zone-1)*9} end
 local base=(index-1)%8+1
 local name=node() and J.alternative==2 and L.OBJECT_NAMES[(index-1)%4+1] or L.SOURCE_NAMES[base]
 local rate=index<=32 and math.max(1,19-J.zone-math.floor((index-1)/2)) or nil
 return {name=index<=8 and name or string.format(L.J_SOURCE,name,index),rate=rate and (rate.."%") or L.UNKNOWN,seen=math.max(1,72-index-J.zone)}
end
function N.SearchFixture(query)
 J.query=(query or ""):match("^%s*(.-)%s*$");J.matches={}
 local exact=tonumber(J.query:match("item:(%d+)")) or tonumber(J.query)
 local exactName
 for _,entry in ipairs(J.items)do
  if not N.expanded or N.expanded.catalog[entry.id] then
   if string.lower(entry.name)==string.lower(J.query)then
    if exactName then exactName=false elseif exactName==nil then exactName=entry end
   end
   if exact==entry.id or not exact and string.find(string.lower(entry.name),string.lower(J.query),1,true) then J.matches[#J.matches+1]=entry end
  end
 end
 if exactName then N.SelectFixtureMaterial(exactName.id);return end
 if J.query~="" and #J.matches==1 then N.SelectFixtureMaterial(J.matches[1].id);return end
 local page=J.owner=="seeker" and "choose" or "materials"
 N.Show(page)
 if N.pages[page].matchScroll then N.pages[page].matchScroll:Step(-#J.items) end
end
function N.SelectFixtureMaterial(id)
 local chosen=byID(id);if not chosen then return end
 J.nextQuery="";N.searchFocused=false;if N.search then N.search:ClearFocus()end
 J.item=chosen;J.resolvedKind=nil;J.zone=1;J.source=chosen.kind=="node" and 0 or 1;J.alternative=1
 if N.expanded then
  J.zone=N.expanded.prepare(chosen)
  if spatial() then
   local m=N.targets.FinderMaterial()
   if m then J.source=m.node and 0 or 1;J.alternative=m.tab else J.resolvedKind="unavailable" end
  end
 end
 local idPage=chosen.kind=="node" and "nodes" or "sources"
 N.Show(idPage)
 local p=N.pages[idPage];p.zoneScroll:Step(-p.zoneScroll.offset);p.sourceScroll:Step(-p.sourceScroll.offset);N.RefreshJourney()
end
function N.SelectFixtureZone(index)
 if N.expanded then
  local m=N.targets.FinderMaterial(index)
  if not m then return end
  J.source=m.node and 0 or 1;J.alternative=m.tab
 else J.source=node() and 0 or 1 end
 J.zone=index
 local p=N.pages[N.current];p.sourceScroll:Step(-p.sourceScroll.offset);N.RefreshJourney()
end
function N.SelectFixtureSource(index) J.source=index;N.RefreshJourney()end
function N.Build()
 oldBuild();if N.journeyBound then return end;N.journeyBound=true
 W.Bind(N.searchButton,"OnClick","fixture search",function()N.SearchFixture(N.search:GetText())end)
 W.Bind(N.search,"OnEnterPressed","fixture search",function(self)self:ClearFocus();N.SearchFixture(self:GetText())end)
 for i,b in ipairs(N.fixtureButtons)do local index=i;W.Bind(b,"OnClick","fixture reset",function()
  if index==1 then N.SearchFixture("")else N.SelectFixtureMaterial(index==2 and 2589 or 2770)end
 end)end
end
local function card(parent,x,y,w,h)
 local b=W.Button(parent,"",x,y,w,nil,"paper",h);b.label:Hide()
 b.icon=W.Icon(b,12,15,"INV_Misc_QuestionMark",28);b.name=W.Text(b,"",51,5,w-63,h-10,17)
 W.Bind(b,"OnClick","material review",function()if b.entry then N.SelectFixtureMaterial(b.entry.id)end end)
 return b
end
local function bindCard(b,entry)
 b.entry=entry;b:SetShown(entry~=nil)
 if entry then b.name:SetText(entry.name);b.icon:SetTexture(N.ItemTexture and N.ItemTexture(entry)or "Interface\\Icons\\"..entry.icon)end
end
function N.builders.materials(p)
 p.title=W.Text(p,L.MATERIALS,12,0,1000,32,23)
 p.help=W.Text(p,L.J_COLLECTIONS,12,35,1180,27,13,"muted")
 p.collections=W.Frame("Frame",p,0,65,1208,485);N.shelves={}
 local sets={{4,5,6},{1,2,3,11,12,13,14},{1,3,13,14}}
 local labels={L.MADE,L.RECENT,L.SAVED}
 for row,ids in ipairs(sets)do
  local y=(row-1)*156;W.Text(p.collections,labels[row],12,y,1100,28,20);W.Rule(p.collections,12,y+31,1180)
  local offset=0;local cards={};local previous,nextButton
  local function refresh()
   for i,b in ipairs(cards)do bindCard(b,J.items[ids[offset+i]])end
   if previous then previous:SetEnabled(offset>0);nextButton:SetEnabled(offset+4<#ids)end
  end
  for i=1,4 do cards[i]=card(p.collections,12+(i-1)*280,y+42,266,78)end
  local function step(d)offset=math.max(0,math.min(math.max(0,#ids-4),offset+d));refresh()end
  previous=W.Button(p.collections,"<",1146,y+42,36,function()step(-4)end,"paper",34)
  nextButton=W.Button(p.collections,">",1146,y+84,36,function()step(4)end,"paper",34)
  if row==2 then W.Text(p.collections,L.J_RECENT,12,y+125,1100,22,12,"muted")end
  refresh();N.shelves[row]={cards=cards,next=function()step(4)end}
 end
 p.matchPanel=W.Frame("Frame",p,0,70,1208,470);p.matchRows={}
 p.empty=W.Text(p.matchPanel,L.J_EMPTY_HELP,12,55,1000,80,18,"muted")
 p.clear=N.searchClear
 p.matchScroll=W.Scroll(p.matchPanel,1170,0,24,400,0,10,function(offset)
  for i,b in ipairs(p.matchRows)do bindCard(b,J.matches[offset+i])end
 end)
 for i=1,10 do
  p.matchRows[i]=card(p.matchPanel,12+((i-1)%2)*575,math.floor((i-1)/2)*76,560,68)
  p.matchRows[i]:EnableMouseWheel(true);W.Bind(p.matchRows[i],"OnMouseWheel","match scroll",function(_,d)p.matchScroll:Step(-d)end)
 end
end
local function research(p)
 p.zoneHeading=W.Text(p,L.ZONES,12,0,120,30,22)
 p.zoneTotal=W.Text(p,"",140,3,85,24,13,"muted")
 p.metric=W.Text(p,L.HIGH,230,0,107,30,15,"ink","RIGHT");p.zoneRule=W.Rule(p,12,40,330)
 p.title=W.Text(p,"",368,0,820,34,21)
 p.count=W.Text(p,"",368,38,500,25,13,"muted")
 p.primary=W.Button(p,"",368,69,800,function()N.SelectFixtureSource(0)end,"paper",54)
 p.primary.label:Hide();p.primary.name=W.Text(p.primary,"",15,5,530,42,18);p.primary.count=W.Text(p.primary,"",555,5,225,42,17,"ink","RIGHT")
 p.tabs=W.Tabs(p,{L.CREATURES,L.OBJECTS},368,139,260,function(i)
  J.alternative=i;J.source=1;p.sourceScroll:Step(-p.sourceScroll.offset);N.RefreshJourney()
 end)
 p.headers={W.Text(p,L.SOURCES,380,57,420,26,16),W.Text(p,L.REPORTED,858,57,160,26,16,"ink","RIGHT"),W.Text(p,L.SEEN,1053,57,100,26,16,"ink","RIGHT")}
 p.rows={};p.zoneRows={}
 if N.targets then
  p.sort={}
  for i,x in ipairs({904,1053}) do
   local b=W.Frame("Button",p,x,57,i==1 and 160 or 100,26)
   W.Bind(b,"OnClick","rank sources",function()N.targets.SortFinder(i)end)
   N.targets.Tip(b,function()return string.format(L.targets.rank,L.targets.sorts[i])end)
   p.sort[i]=b
  end
 end
 p.sourceScroll=W.Scroll(p,1170,88,24,360,40,8,function(offset)
  for i,b in ipairs(p.rows)do
   local k=offset+i;b.index=k;local r=source(k)
   b.name:SetText(r.name);b.rate:SetText(r.rate);b.seen:SetText(tostring(r.seen));W.Select(b,k==J.source)
   if N.targets then N.targets.DrawSource(b,r)end
   b:SetShown(spatial() and i<=p.sourceScroll.visible and k<=total())
  end
  if p.range then p.range:SetText(string.format(L.DISPLAY,offset+1,math.min(total(),offset+p.sourceScroll.visible),total()))end
 end)
 for i=1,(N.targets and 9 or 8) do
  local b=W.Button(p,"",368,88+(i-1)*45,800,nil,"paper",43);b.label:Hide();b.row=true
  b.name=W.Text(b,"",14,4,466,35,17);b.rate=W.Text(b,"",490,4,160,35,17,"ink","RIGHT");b.seen=W.Text(b,"",685,4,100,35,17,"ink","RIGHT")
  if N.targets then b.name:SetWordWrap(false);b.rate:ClearAllPoints();b.rate:SetPoint("TOPLEFT",b,"TOPLEFT",617,-4);b.rate:SetWidth(79)end
  W.Rule(b,4,42,792);W.Bind(b,"OnClick","choose source",function()N.SelectFixtureSource(b.index)end)
  b:EnableMouseWheel(true);W.Bind(b,"OnMouseWheel","source wheel",function(_,d)p.sourceScroll:Step(-d)end);p.rows[i]=b
 end
 p.zoneScroll=W.Scroll(p,12,48,330,414,18,9,function(offset)
  for i,b in ipairs(p.zoneRows)do
   local k=offset+i
   if N.expanded then
    local index,label=N.expanded.zoneLine(k)
    b.index=index;b:SetShown(index~=nil)
    if index then b.name:SetText(L.ZONE_NAMES[index]);b.value:SetText(label);W.Select(b,index==J.zone) end
   else
    b.index=k;b.name:SetText(L.ZONE_NAMES[k]);b.value:SetText(N.InspectionZoneMetric and N.InspectionZoneMetric(k)or node() and tostring(212-(k-1)*9) or ((19-k).."%"));W.Select(b,k==J.zone)
   end
  end
 end)
 for i=1,9 do
  local b=W.Button(p.zoneScroll,"",0,(i-1)*46,307,nil,"paper",44);b.label:Hide()
  b.name=W.Text(b,"",10,1,216,42,15);b.value=W.Text(b,"",232,2,64,40,17,"ink","RIGHT")
  if N.expanded then
   b.name:SetWidth(196)
   b.value:ClearAllPoints();b.value:SetPoint("TOPLEFT",b,"TOPLEFT",210,-2)
   b.value:SetWidth(86);b.value:SetWordWrap(false)
  end
  W.Bind(b,"OnClick","choose zone",function()N.SelectFixtureZone(b.index)end)
  b:EnableMouseWheel(true);W.Bind(b,"OnMouseWheel","zone wheel",function(_,d)p.zoneScroll:Step(-d)end);p.zoneRows[i]=b
 end
 p.range=W.Text(p,"",368,454,820,22,12,"muted")
 p.selected=W.Text(p,"",368,476,820,25,15)
 p.location=W.Button(p,L.LOCATION,368,512,247,function()N.OpenMap(false)end)
 p.star=W.Button(p,L.STAR,626,512,278,function()N.Feedback(L.J_STAR)end)
 p.copy=W.Button(p,L.WOWHEAD,915,512,278,function()N.Feedback(L.J_COPY)end)
 p.back=W.Button(p,L.J_BACK,12,504,330,function()N.Show("materials")end)
 p.answer=W.Text(p,"",380,100,770,180,20)
 p.retry=W.Button(p,L.J_RETRY,380,300,245,function()
  if N.expanded then N.SelectFixtureMaterial(J.item.id) else J.resolvedKind="creature";N.RefreshJourney() end
 end)
 p.note=W.Text(p,L.CAVEAT,12,468,330,32,11,"muted")
end
N.builders.sources=research;N.builders.nodes=research
function N.RefreshJourney()
 if not N.current then return end
 local p=N.pages[N.current]
 if N.current=="materials" or N.current=="choose" then
  local searching=J.query~="";p.collections:SetShown(not searching);p.matchPanel:SetShown(searching)
  p.title:SetText(not searching and L.MATERIALS or #J.matches==0 and L.J_EMPTY or string.format(L.J_MATCHES,#J.matches))
  p.help:SetText(searching and (N.expanded and L.targets.indexed or L.J_FIXTURES) or L.J_COLLECTIONS)
  p.empty:SetShown(searching and #J.matches==0);p.matchScroll.total=#J.matches;p.matchScroll:Step(0)
  p.matchScroll:SetShown(#J.matches>10);N.search:SetText(J.query)
 elseif isResearch() then
  local isSpatial=spatial();local isNode=node();local showRows=isSpatial
  p.zoneHeading:SetShown(isSpatial);p.zoneTotal:SetShown(isSpatial);p.metric:SetShown(isSpatial);p.zoneScroll:SetShown(isSpatial)
  p.zoneRule:SetShown(isSpatial);p.note:SetShown(isSpatial)
  local connected=isSpatial and N.InspectionRows and N.InspectionRows()~=nil
  p.location:SetShown(isSpatial and not connected);p.star:SetShown(isSpatial and not connected);p.copy:SetShown(isSpatial and not connected)
  local multi,summary,onlyNodes=false,nil,false
  if N.expanded then
   local rows=connected and N.InspectionRows()
   isNode=rows and rows.nodeCount>0
   multi=rows and rows.nodeCount>1
   if isNode then
    local m=N.targets.FinderMaterial()
    local npc,objects=#m.tabs[1].rows,#m.tabs[2].rows
    onlyNodes=npc+objects==0
    summary=string.format(L.targets.gatheringSources,rows.nodeCount,npc,objects)
   end
   p.zoneScroll.total=J.order and #J.order or 0
   showRows=connected and #rows>0
   N.expanded.finderNodes(p,multi and rows or nil)
  end
  p.zoneTotal:SetText(string.format(L.J_ZONES,p.zoneScroll.total));p.metric:SetText(node() and L.NODES or L.HIGH)
  p.title:SetText(isSpatial and (L.SOURCES.." - "..L.ZONE_NAMES[J.zone]) or item().name)
  p.count:SetText(summary or (isSpatial and string.format(L.J_SOURCES,total()) or ""))
  p.primary:SetShown(isSpatial and isNode and not multi)
  if isNode and not multi then local r=source(0);p.primary.name:SetText(r.name.." / "..r.rate);p.primary.count:SetText(r.seen.." "..L.SEEN);W.Select(p.primary,J.source==0);if N.targets then p.primary.primary=true;N.targets.DrawSource(p.primary,r)end end
  for i,b in ipairs(p.tabs)do
   b:SetShown(isSpatial and isNode and not onlyNodes);W.Select(b,J.alternative==i)
   if N.expanded and isNode then
    b:ClearAllPoints();b:SetPoint("TOPLEFT",p,"TOPLEFT",368+(i-1)*268,multi and -184 or -139)
    b:SetEnabled(#N.targets.FinderMaterial().tabs[i].rows>0)
   end
  end
  local rowY=isNode and 218 or 88;local headerY=isNode and 187 or 57
  if multi then rowY=rowY+45;headerY=headerY+45 end
  for i,h in ipairs(p.headers)do h:SetShown(showRows);h:ClearAllPoints();h:SetPoint("TOPLEFT",p,"TOPLEFT",({380,N.targets and 904 or 858,1053})[i],-headerY)end
  for i,b in ipairs(p.rows)do b:ClearAllPoints();b:SetPoint("TOPLEFT",p,"TOPLEFT",368,-rowY-(i-1)*45)end
  p.sourceScroll:ClearAllPoints();p.sourceScroll:SetPoint("TOPLEFT",p,"TOPLEFT",1170,-rowY)
  if p.sort then
   for i,b in ipairs(p.sort)do
    b:SetShown(connected==true and showRows);b:ClearAllPoints();b:SetPoint("TOPLEFT",p,"TOPLEFT",i==1 and 904 or 1053,-headerY)
   end
   p.range:ClearAllPoints();p.range:SetPoint("TOPLEFT",p,"TOPLEFT",368,connected and -501 or -454)
  end
  local visible=multi and 5 or connected and (isNode and 6 or 9) or (isNode and 5 or 8)
  local h=visible*45;p.sourceScroll:SetHeight(h);p.sourceScroll.rail:SetHeight(h)
  p.sourceScroll.visible=visible;p.sourceScroll.total=total();p.sourceScroll:Step(0);p.sourceScroll:SetShown(showRows)
  if isNode then N.nodeTabs=p.tabs end
  p.zoneScroll:Refresh()
  p.selected:SetShown(showRows and not connected);p.range:SetShown(showRows)
  if showRows then
   p.selected:SetText(L.SELECTED..source(J.source).name)
   p.range:SetText(string.format(L.DISPLAY,p.sourceScroll.offset+1,math.min(total(),p.sourceScroll.offset+p.sourceScroll.visible),total()))
  end
  p.location:SetEnabled(isSpatial and kind()~="unmapped");p.star:SetEnabled(isSpatial);p.copy:SetEnabled(true)
  p.answer:SetShown(not isSpatial);p.retry:SetShown(kind()=="unavailable")
  local title,help=L.J_UNKNOWN,L.J_UNKNOWN_HELP
  if kind()=="production" then title,help=L.J_PRODUCTION,L.J_PRODUCTION_HELP
  elseif kind()=="empty" then title,help=N.expanded and L.targets.emptyTitle or L.J_NO_SOURCES,L.J_NO_SOURCES_HELP
  elseif kind()=="unavailable" then title,help=L.J_UNAVAILABLE,L.J_UNAVAILABLE_HELP end
  if N.expanded and not isSpatial then help=kind()=="unavailable" and L.targets.unavailable or L.targets.noPositions end
  p.answer:SetText(title.."\n\n"..help)
  N.search:SetText(J.nextQuery or "");N.crumb:SetText(L.MATERIAL..": "..item().name..(isSpatial and ("   >   "..L.ZONE_NAMES[J.zone].."   >   "..L.SOURCES) or ""))
  if kind()=="unmapped" then N.Feedback(L.J_NO_COORDS)end
 end
 N.prof:Hide();N.category:Hide() -- Unwired filters must not imply fixture filtering.
 N.UpdateSearchHint()
end
function N.Show(id)
 if N.expanded and (id=="sources" or id=="nodes") and (not J.item or not J.order or node()~=(id=="nodes")) then
  return N.SelectFixtureMaterial(id=="nodes" and 2770 or 2589)
 end
 if (id=="sources" or id=="nodes") and not J.item then J.item=id=="nodes" and J.items[2] or J.items[1];J.source=id=="nodes" and 0 or 1 end
 -- Dedicated fixture buttons deliberately select their corresponding example.
 if id=="nodes" and not node() then J.item=J.items[2];J.zone=1;J.source=0 end
 if id=="sources" and node() then J.item=J.items[1];J.zone=1;J.source=1 end
 oldShow(id);N.RefreshJourney()
end
function N.ClearFixtureMarks()
 for _,pin in ipairs(N.fixturePins or {})do pin:Hide()end
 if N.mapContext then N.mapContext:SetText(L.J_MAP_CLEARED)end
end
function N.OpenMap(planning)
 if not isResearch() or planning then oldOpenMap(planning);return end
 if not spatial() or kind()=="unmapped" then N.Feedback(L.J_NO_COORDS);return end
 if not WorldMapFrame then N.Feedback(L.J_MAP_UNAVAILABLE);return end
 N.previousMapID=WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
 N.journeyMapID=mapIDs[J.zone]
 if not oldOpenMap(false)then N.previousMapID=nil;N.journeyMapID=nil;return end
 if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(N.journeyMapID)end
 if hooksecurefunc and not N.mapZoneHooked and WorldMapFrame.SetMapID then
  N.mapZoneHooked=true
  hooksecurefunc(WorldMapFrame,"SetMapID",function(_,id)
   if N.mapActive and N.journeyMapID and id~=N.journeyMapID then N.ClearFixtureMarks()end
  end)
 end
 N.SyncKitMap()
 N.mapContext:SetText(string.format(L.J_MAP,item().name,L.ZONE_NAMES[J.zone],source(J.source).name).."\n"..L.J_MAP_HELP)
 N.mapClear:Show();N.mapContext:Show()
 N.fixturePins=N.fixturePins or {}
 local canvas=WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.GetCanvas and WorldMapFrame.ScrollContainer:GetCanvas()
 if canvas then
  for i=1,6 do
   local pin=N.fixturePins[i]
   if not pin then pin=W.Panel(canvas,0,0,12,12,"selected");N.fixturePins[i]=pin end
   pin:ClearAllPoints();pin:SetPoint("TOPLEFT",canvas,"TOPLEFT",canvas:GetWidth()*(.35+i*.025),-canvas:GetHeight()*(.34+(i%3)*.04));pin:Show()
  end
 end
end
function N.EndMap()
 N.ClearFixtureMarks()
 if N.mapClear then N.mapContext:SetText("")end
 local map=WorldMapFrame
 if not N.openedNativeMap and N.previousMapID and map and map.GetMapID and map.SetMapID and map:GetMapID()==N.journeyMapID then map:SetMapID(N.previousMapID)end
 N.previousMapID=nil;N.journeyMapID=nil;oldEndMap()
end
local oldFeedback=N.Feedback
function N.Feedback(message)
 if N.mapActive and N.mapContext then N.mapContext:SetText(message) else oldFeedback(message)end
end
local oldSlash=SlashCmdList.GATHERNEXTFIELDGUIDELAB
SlashCmdList.GATHERNEXTFIELDGUIDELAB=function(command)
 local cmd=(command or ""):match("^%s*(.-)%s*$")
 if cmd=="sources" or cmd=="nodes" then N.Safe("fixture command",N.SelectFixtureMaterial,cmd=="sources" and 2589 or 2770)
 else oldSlash(command)end
end
