local _, N = ...
local W,L=N.W,N.L
GatherNextFieldGuideLab=N
N.version="0.3.12-dev";N.pages={};N.order={"materials","sources","nodes","starred","starredSources","setup","targets","goals","choose","materialReview"}
local kinds={materials=2,sources=2,nodes=2,starred=1,starredSources=1,setup=3,goals=3,targets=3,choose=3,materialReview=3}
function N.Feedback(s) if N.status then N.status:SetText(s)end end
function N.Fit()
 local scale=math.min(1,(UIParent:GetWidth()-32)/1240,(UIParent:GetHeight()-32)/800)
 N.root:SetScale(math.max(.35,scale))
end
function N.Build()
 if N.root then return end
 local f=W.Panel(UIParent,0,0,1240,800,"paper","GatherNextFieldGuideLabWindow");N.root=f
 f:ClearAllPoints();f:SetPoint("CENTER",UIParent,"CENTER",0,0);f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true)
 f:SetMovable(true);f:EnableMouse(true)
 local banner=W.Panel(f,4,4,1232,68,"leather")
 W.Icon(banner,17,15,"INV_Misc_Book_09",38);W.Text(banner,L.TITLE,66,11,352,46,27,"cream")
 -- Only the title block moves the window; navigation and page controls do not.
 local grab=W.Frame("Frame",banner,8,5,412,58);N.grab=grab
 grab:EnableMouse(true);grab:RegisterForDrag("LeftButton")
 for i=0,2 do local mark=grab:CreateTexture(nil,"OVERLAY");mark:SetColorTexture(.64,.49,.28,.7)
  mark:SetSize(20,1);mark:SetPoint("TOPRIGHT",grab,"TOPRIGHT",-5,-6-i*3)end
 W.Bind(grab,"OnDragStart","window title drag",function()if GameTooltip then GameTooltip:Hide()end;grab.dragging=true;f:StartMoving()end)
 local function stopDrag()if grab.dragging then grab.dragging=nil;f:StopMovingOrSizing()end end
 W.Bind(grab,"OnDragStop","window title drag stop",stopDrag)
 W.Bind(grab,"OnHide","window title drag hidden",stopDrag)
 W.Bind(grab,"OnEnter","window title hint",function()if GameTooltip then GameTooltip:SetOwner(grab,"ANCHOR_BOTTOM");GameTooltip:SetText(L.DRAG_WINDOW);GameTooltip:Show()end end)
 W.Bind(grab,"OnLeave","window title hint leave",function()if GameTooltip then GameTooltip:Hide()end end)
 N.nav={};local labels={"",L.FINDER,L.SEEKER};local routes={"starred","materials","setup"}
 for i,label in ipairs(labels)do local page=routes[i];N.nav[i]=W.Button(banner,label,({430,490,820})[i],7,({54,324,324})[i],function()N.Show(page)end,"leather",54)end
 local star=N.nav[1];star.icon=star:CreateTexture(nil,"ARTWORK");star.icon:SetPoint("CENTER",star,"CENTER",0,0);star.icon:SetSize(32,32)
 star.icon:SetTexture("Interface\\COMMON\\ReputationStar");star.icon:SetTexCoord(0,.5,0,.5)
 W.Bind(star,"OnEnter","starred tooltip",function()if GameTooltip then GameTooltip:SetOwner(star,"ANCHOR_BOTTOM");GameTooltip:SetText(L.STARRED);GameTooltip:AddLine(L.STARRED_HELP,1,1,1,true);GameTooltip:Show()end end)
 W.Bind(star,"OnLeave","starred tooltip",function()if GameTooltip then GameTooltip:Hide()end end)
 W.Button(banner,"X",1160,14,50,function()f:Hide()end,"leather",38)
 N.search=W.Edit(f,"",24,91,430)
 N.searchHint=W.Text(N.search,L.SEARCH_HINT,12,0,406,34,17,"muted")
 function N.UpdateSearchHint()
  N.searchHint:SetText((N.current=="sources" or N.current=="nodes")and L.SEARCH_NEXT_HINT or L.SEARCH_HINT)
  N.searchHint:SetShown(N.search:GetText()=="" and not N.searchFocused)
  if N.searchClear then N.searchClear:SetShown(N.search:GetText()~="")end
 end
 W.Bind(N.search,"OnEditFocusGained","search focus",function()N.searchFocused=true;N.UpdateSearchHint()end)
 W.Bind(N.search,"OnEditFocusLost","search blur",function()N.searchFocused=false;N.UpdateSearchHint()end)
 W.Bind(N.search,"OnTextChanged","search hint",function(self,userInput)
  if userInput and N.journey and (N.current=="sources" or N.current=="nodes")then N.journey.nextQuery=self:GetText()end
  N.UpdateSearchHint()
 end)
 N.search:SetTextInsets(12,38,0,0)
 N.searchClear=W.Button(N.search,"×",0,4,26,function()
  if GameTooltip then GameTooltip:Hide()end
  N.SearchFixture("");N.search:SetFocus();N.searchFocused=true;N.UpdateSearchHint()
 end,"paper",26)
 N.searchClear:ClearAllPoints();N.searchClear:SetPoint("RIGHT",N.search,"RIGHT",-4,0)
 W.Bind(N.searchClear,"OnEnter","clear search tooltip",function()
  if GameTooltip then GameTooltip:SetOwner(N.searchClear,"ANCHOR_BOTTOM");GameTooltip:SetText(L.J_CLEAR);GameTooltip:Show()end
 end)
 W.Bind(N.searchClear,"OnLeave","clear search tooltip",function()if GameTooltip then GameTooltip:Hide()end end)
 N.searchClear:Hide()
 N.searchButton=W.Button(f,L.SEARCH,464,91,126)
 N.prof=W.Button(f,L.ALL_PROFS.."  v",604,91,254,nil,"paper")
 N.category=W.Button(f,L.ALL_MATS.."  v",872,91,343,nil,"paper")
 N.crumb=W.Text(f,L.MATERIALS,26,139,1185,29,18);N.sectionRule=W.Rule(f,24,176,1192)
 N.content=W.Frame("Frame",f,16,188,1208,550)
 W.Rule(f,24,742,1192)
 N.status=W.Text(f,L.FOOT,24,750,1185,23,12,"muted")
 -- Diagnostic layouts remain available by slash command, not as player destinations.
 N.fixtureButtons={}
 W.Text(f,L.LAB,775,777,325,18,11,"muted","RIGHT")
 W.Button(f,L.CHECK,1108,774,108,function()N.RunChecks()end,"paper",23)
 UISpecialFrames[#UISpecialFrames+1]="GatherNextFieldGuideLabWindow"
 W.Bind(f,"OnSizeChanged","window fit",function()end)
 N.Fit()
end
function N.Show(id)
 if not N.builders[id] then error("Unknown fixture: "..tostring(id))end
 N.Build()
 if N.mapActive then N.EndMap() end
 for _,page in pairs(N.pages)do page:Hide()end
 if not N.pages[id] then
  local page=W.Frame("Frame",N.content,0,0,1208,550);N.pages[id]=page;N.builders[id](page)
 end
 N.current=id;N.pages[id]:Show();N.root:Show();N.Fit()
 local kind=kinds[id]
 for i,b in ipairs(N.nav)do W.Select(b,i==kind)end
 for i,b in ipairs(N.fixtureButtons)do W.Select(b,({"materials","sources","nodes"})[i]==id)end
 N.prof:SetShown(kind==2);N.category:SetShown(id=="materials")
 N.search:SetText((id=="sources" or id=="nodes")and N.journey and N.journey.nextQuery or "")
 N.crumb:SetText(id=="sources" and (L.MATERIAL..": "..L.LINEN.."   >   "..L.ZONE..": "..L.BARRENS.."   >   "..L.SOURCES)
  or id=="nodes" and (L.MATERIAL..": "..L.COPPER.."   >   "..L.ZONE..": "..L.BARRENS.."   >   "..L.SOURCES)
  or kind==1 and (L.STARRED.."   /   "..(id=="starred" and L.MATERIALS or L.RESULTS))
  or kind==3 and L.SEEKER or L.MATERIALS)
 N.activeSourceScroll=id=="nodes" and N.pages.nodes.sourceScroll or nil
 N.Feedback(L.FOOT)
end
function N.ToggleFlyout() N.SetKitOpen(not N.controller:IsShown()) end
function N.OpenMap(planning)
 local map=WorldMapFrame
 if not map then N.Feedback(L.J_MAP_UNAVAILABLE);return false end
 local opened=not map:IsShown()
 if opened then
  -- The native entry establishes display state and UIPanel positioning.
  -- Raw Show can expose an unpositioned canvas to other map addons.
  if OpenWorldMap then OpenWorldMap()
  elseif ShowUIPanel then ShowUIPanel(map)
  else N.Feedback(L.J_MAP_UNAVAILABLE);return false end
  if not map:IsShown() then N.Feedback(L.J_MAP_UNAVAILABLE);return false end
 end
 N.BuildMapControls();N.mapReturn=N.current or "setup";N.mapActive=true;N.root:Hide()
 N.openedNativeMap=opened
 if map then
  if not N.mapHooked then
   N.mapHooked=true
   map:HookScript("OnHide",function()if N.mapActive and not N.endingMap then N.Safe("map return",N.ReturnFromMap)end end)
  end
 end
 N.BeginKit(planning)
 N.mapUnavailable=not map
 return true
end
function N.EndMap()
 N.mapActive=false
 if N.controller then N.controller:Hide();N.mapHandle:Hide();N.kit.armed=nil end
 if N.openedNativeMap and WorldMapFrame then
  N.endingMap=true
  if HideUIPanel then HideUIPanel(WorldMapFrame)else WorldMapFrame:Hide()end
  N.endingMap=false
 end
 N.openedNativeMap=false
end
function N.ReturnFromMap()
 local page=N.mapReturn or "setup";N.EndMap();N.Show(page)
end
function N.CheckGeometry()
 local pass,fail=0,{}
 for _,entry in ipairs(N.geometry)do
  local f,p=entry.f,entry.parent
  if f.IsVisible and f:IsVisible() and f.GetRect and p.GetRect then
   local x,y,w,h=f:GetRect();local a,b,c,d=p:GetRect()
   if x and a then
    local sf=f:GetEffectiveScale();local sp=p:GetEffectiveScale();local e=3
    if x*sf<a*sp-e or y*sf<b*sp-e or (x+w)*sf>(a+c)*sp+e or (y+h)*sf>(b+d)*sp+e then
     fail[#fail+1]=(f:GetName() or "anonymous").." outside parent"
    else pass=pass+1 end
   else fail[#fail+1]="geometry unavailable" end
  end
 end
 return pass,fail
end
function N.RunChecks()
 local restore=N.current or "materials";local reports={};local errorsBefore=#N.errors
 for _,id in ipairs(N.order)do
  N.Show(id);local count,fail=N.CheckGeometry();reports[#reports+1]={page=id,passed=count,failed=#fail,details=fail}
 end
 local allocated=#N.frames
 for _,id in ipairs(N.order)do N.Show(id)end
 assert(#N.frames==allocated,"Page revisit allocated frames")
 N.Show(restore);N.lastReport={pages=reports,frames=allocated,errors=#N.errors-errorsBefore}
 local failed=0;for _,r in ipairs(reports)do failed=failed+r.failed;print("FieldGuideLab "..r.page..": "..r.passed.." geometry checks, "..r.failed.." failures")end
 print("FieldGuideLab: "..allocated.." frames reused; "..N.lastReport.errors.." owned errors. Structural checks do not certify appearance.")
 N.Feedback(L.REPORT);return failed
end
SLASH_GATHERNEXTFIELDGUIDELAB1="/gnstyle"
SlashCmdList.GATHERNEXTFIELDGUIDELAB=function(command)
 N.Safe("slash",function()
  local cmd=(command or ""):match("^%s*(.-)%s*$")
  if cmd=="check" then N.RunChecks()
  elseif cmd=="kitstats" then N.PrintKitStats()
  elseif cmd:match("^kit") then N.Show("setup");N.OpenMap(true);local fixture=cmd:match("^kit%s+(%w+)");if fixture=="posts" then N.SetKitMode("posts") elseif fixture then N.KitFixture(fixture)end
  elseif cmd=="planning" then N.Show("setup");N.OpenMap(true)
  else N.Show(N.builders[cmd] and cmd or "materials")end
 end)
end
