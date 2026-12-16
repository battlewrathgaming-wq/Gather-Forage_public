-- Isolated presentation fixtures. No saved posts, route engine or guidance writes.
local _,N=...
local W,L=N.W,N.L
local K={mode="edit",selected=2,posts={},dirty=true,serial=12};N.kit=K
-- Fixed counters only: no timer, sampling loop or growing event log.
K.stats={refreshes=0,mapChecks=0,mapChanges=0,radiusEvents=0,radiusChanges=0}
function N.PrintKitStats()
 local s=K.stats
 print(string.format(L.K_STATS,s.refreshes,s.mapChecks,s.mapChanges,s.radiusEvents,s.radiusChanges,#N.frames,#N.errors))
end
local function seed()
 K.posts={}
 for i=1,12 do K.posts[i]={id=i,name=L.K_POST_NAMES[i] or string.format(L.K_POST_NUMBER,i),radius=i==2 and 625 or 400+i*25,awake=i%3~=0,east=0,north=0,
  x=.18+((i-1)%4)*.19,y=.25+math.floor((i-1)/4)*.23,note=""}end
 K.selected=2;K.serial=12
end
seed()
local function chosen()return K.posts[K.selected]end
local function hint(f,title,body)
 W.Bind(f,"OnEnter","field kit tooltip",function()
  if GameTooltip then GameTooltip:SetOwner(f,"ANCHOR_LEFT");GameTooltip:SetText(type(title)=="function" and title() or title);if body then GameTooltip:AddLine(type(body)=="function" and body() or body,1,1,1,true)end;GameTooltip:Show()end
 end)
 W.Bind(f,"OnLeave","field kit tooltip",function()if GameTooltip then GameTooltip:Hide()end end)
end
local function icon(button,awake)
 if button.icon and button.iconAwake==not not awake then return end
 button.iconAwake=not not awake
 if not button.icon then button.icon=button:CreateTexture(nil,"ARTWORK");button.icon:SetSize(20,20);button.icon:SetPoint("CENTER",button,"CENTER",0,0)end
 button.icon:SetTexture("Interface\\AddOns\\GatherNext_FieldGuideLab\\"..(awake and "Sun.tga" or "Moon.tga"))
end
local function changed()
 K.dirty=true;K.notice=nil;N.RefreshKit()
end
function N.SelectKitPost(index)
 if not K.posts[index]then return end
 K.selected=index;K.armed=nil;K.notice=nil
 if N.kitPicker then N.kitPicker:Hide()end
 N.RefreshKit()
end
function N.ToggleKitState(index)
 local p=K.posts[index or K.selected];if not p then return end
 p.awake=not p.awake;changed()
end
function N.SetKitRadius(value,index)
 local p=K.posts[index or K.selected];if not p then return end
 value=math.max(50,math.min(2500,math.floor(value/25+.5)*25))
 if p.radius~=value then p.radius=value;K.stats.radiusChanges=K.stats.radiusChanges+1;changed()end
end
function N.NudgeKit(dx,dy)
 local p=chosen();if not p then return end
 p.east=p.east+dx*25;p.north=p.north+dy*25;changed()
end
function N.ArmKit(action)
 if action=="move" and not chosen()then return end
 N.kitPicker:Hide();N.kitDisclosure:Hide()
 K.armed=action;K.notice=nil;N.RefreshKit()
end
function N.CancelKitPlacement()K.armed=nil;N.RefreshKit()end
function N.PlaceKitFixture(x,y)
 if not K.armed or not x or not y or x<0 or y<0 or x>1 or y>1 then return false end
 local p=chosen()
 if K.armed=="place"then
  K.serial=K.serial+1;p={id=K.serial,name=string.format(L.K_POST_NUMBER,K.serial),radius=625,awake=K.planning==true,east=0,north=0}
  K.posts[#K.posts+1]=p;K.selected=#K.posts
 end
 p.x=x;p.y=y;p.east=0;p.north=0;K.armed=nil;changed();return true
end
function N.RemoveKitPost()
 if not chosen()then return end
 table.remove(K.posts,K.selected);K.selected=math.min(K.selected,#K.posts);K.armed=nil;changed()
end
function N.SetKitMode(mode)
 local nextMode=(mode=="posts" or mode=="filters")and mode or "edit"
 if K.mode==nextMode and not K.armed then N.kitPicker:Hide();N.kitDisclosure:Hide();return end
 K.mode=nextMode
 K.armed=nil
 N.kitPicker:Hide();N.kitDisclosure:Hide();N.RefreshKit()
end
function N.SetKitOpen(open)
 N.controller:SetShown(open);N.mapHandle:SetShown(not open)
 if not open then K.armed=nil;N.kitPicker:Hide();N.kitDisclosure:Hide()end
 N.RefreshKit()
end
local function stateHelp()
 local p=chosen();return p and p.awake and L.K_ASLEEP_ACTION or L.K_AWAKE_ACTION
end
local function tools(parent,y,labelled)
 local f=W.Frame("Frame",parent,18,y,324,118)
 W.Text(f,L.RADIUS,0,0,70,24,16)
 f.value=W.Text(f,"",70,0,labelled and 84 or 200,24,16,"ink","RIGHT")
 f.state=W.Button(f,"",labelled and 164 or 284,0,labelled and 160 or 40,function()N.ToggleKitState()end,"paper",28)
 hint(f.state,L.K_STATE_HELP,stateHelp)
 f.slider=W.Frame("Slider",f,0,32,320,16);W.Track(f.slider,f);W.Skin(f.slider,"inset")
 f.slider:SetOrientation("HORIZONTAL");f.slider:EnableMouse(true)
 f.slider:SetMinMaxValues(50,2500);f.slider:SetValueStep(25)
 local thumb=f.slider:CreateTexture(nil,"OVERLAY");thumb:SetSize(12,18);thumb:SetColorTexture(.55,.36,.12,1);f.slider:SetThumbTexture(thumb)
 W.Bind(f.slider,"OnValueChanged","post radius",function(_,v)
  K.stats.radiusEvents=K.stats.radiusEvents+1
  if not K.refreshing then N.SetKitRadius(v)end
 end)
 f.move=W.Button(f,L.MOVE,0,58,94,function()N.ArmKit("move")end,"paper",28)
 f.remove=W.Button(f,L.REMOVE,0,90,94,N.RemoveKitPost,"paper",24)
 W.Text(f,L.K_NUDGE,104,57,90,22,13,"muted","CENTER")
 local dirs={{"^",250,50,0,1},{"<",217,72,-1,0},{">",283,72,1,0},{"v",250,94,0,-1}}
 f.arrows={}
 for _,d in ipairs(dirs)do
  local dx,dy=d[4],d[5];local b=W.Button(f,d[1],d[2],d[3],30,function()N.NudgeKit(dx,dy)end,"paper",22)
  hint(b,L.K_NUDGE,L.K_NUDGE_HELP);f.arrows[#f.arrows+1]=b
 end
 f.offset=W.Text(f,"",102,81,106,33,11,"muted","CENTER")
 f.labelled=labelled
 return f
end
local function refreshTools(f,p)
 f:SetAlpha(p and 1 or .45)
 f.value:SetText(p and string.format(L.K_YARDS,p.radius) or L.K_DASH)
 local value=p and p.radius or 625
 if f.slider:GetValue()~=value then f.slider:SetValue(value)end
 f.slider:SetEnabled(p~=nil)
 f.state:SetEnabled(p~=nil);f.move:SetEnabled(p~=nil);f.remove:SetEnabled(p~=nil)
 for _,b in ipairs(f.arrows)do b:SetEnabled(p~=nil)end
 if f.labelled then f.state.label:SetText(p and(p.awake and L.K_AWAKE or L.K_ASLEEP)or L.K_DASH)
 else icon(f.state,p and p.awake);f.state:SetAlpha(p and 1 or .4)end
 f.offset:SetText(p and string.format(L.K_OFFSET,p.east,p.north)or "")
end
function N.RefreshKit()
 if not N.controller or K.refreshing then return end
 K.stats.refreshes=K.stats.refreshes+1
 K.refreshing=true
 local p=chosen()
 N.kitEditor:SetShown(K.mode=="edit");N.kitOverview:SetShown(K.mode=="posts")
 N.kitFilters:SetShown(K.mode=="filters")
 W.Select(N.kitTabs[1],K.mode=="edit");W.Select(N.kitTabs[2],K.mode=="posts");W.Select(N.kitTabs[3],K.mode=="filters")
 N.kitVisibility:SetShown(K.mode=="edit");N.kitCount:SetShown(K.mode=="posts")
 N.kitAddPost:SetShown(K.mode~="filters")
 N.kitChoice.label:SetText(p and p.name or L.K_EMPTY)
 N.kitChoice:SetEnabled(#K.posts>0);N.kitNext:SetEnabled(#K.posts>1)
 N.kitStateText:SetText(p and(p.awake and L.K_INCLUDED or L.K_SAVED)or L.K_EMPTY_HELP)
 N.kitSelected:SetText(p and p.name or L.K_EMPTY)
 refreshTools(N.kitEditTools,p);refreshTools(N.kitTableTools,p)
 for _,list in ipairs({N.kitList,N.kitPicker.list})do
  list.total=#K.posts;list.offset=math.min(list.offset,math.max(0,list.total-list.visible));list:Refresh()
 end
 N.kitCount:SetText(string.format(L.K_POST_COUNT,#K.posts))
 N.kitStatus:SetText(K.notice or (K.dirty and L.K_DIRTY or L.K_READY))
 N.kitPlacement:SetShown(K.armed~=nil)
 N.kitPlacement.text:SetText(K.armed=="move" and L.K_MOVE_HELP or L.K_PLACE_HELP)
 N.kitPreview:SetEnabled(#K.posts>0)
 if N.RefreshTargetSummary then N.RefreshTargetSummary(p)end
 N.plannerReturn.label:SetText((N.mapReturn=="sources" or N.mapReturn=="nodes")and L.K_RETURN_FINDER or N.mapReturn=="targets" and L.K_RETURN_TARGETS or L.RETURN)
 K.refreshing=false
end
local function disclosure(title,body)
 N.kitPicker:Hide()
 K.armed=nil;N.kitPlacement:Hide()
 if N.kitDisclosure:IsShown()and N.kitDisclosure.topic==title then N.kitDisclosure:Hide();return end
 N.kitDisclosure.topic=title;N.kitDisclosure.title:SetText(title);N.kitDisclosure.text:SetText(body);N.kitDisclosure:Show()
end
function N.BuildMapControls()
 if N.controller then return end
 local c=W.Panel(UIParent,0,0,360,660,"paper","GatherNextFieldGuideLabController");N.controller=c
 c:ClearAllPoints();c:SetPoint("RIGHT",UIParent,"RIGHT",-66,0);c:SetFrameStrata("DIALOG");c:SetClampedToScreen(true)
 c:SetMovable(true);c:EnableMouse(true)
 local header=W.Panel(c,5,5,350,48,"leather");W.Text(header,L.K_TITLE,13,10,285,28,22,"cream")
 header:EnableMouse(true);header:RegisterForDrag("LeftButton")
 W.Bind(header,"OnDragStart","field kit drag",function()c:StartMoving()end)
 W.Bind(header,"OnDragStop","field kit drag stop",function()c:StopMovingOrSizing()end)
 W.Button(c,"-",322,16,24,function()N.SetKitOpen(false)end,"leather",24)
 N.kitZone=W.Text(c,"",18,64,222,30,17);N.kitZone:SetWordWrap(false)
 N.kitVisibility=W.Button(c,L.K_FILTER_TITLE,246,66,96,function()N.SetKitMode("filters")end,"paper",26)
 N.kitVisibility.label:SetFont("Fonts\\FRIZQT__.TTF",12,"")
 N.kitCount=W.Text(c,"",246,64,96,30,12,"muted","RIGHT")
 N.kitTabs={}
 for i,label in ipairs({L.K_EDIT,L.POSTS,L.K_FILTER_TAB})do
  local mode=({"edit","posts","filters"})[i]
  local b=W.Button(c,label,360,104+(i-1)*45,57,function()N.SetKitMode(mode)end,"leather",40)
  N.geometry[#N.geometry].parent=UIParent -- side tabs belong beside, not inside, the body
  N.kitTabs[i]=b
 end
 local e=W.Frame("Frame",c,0,100,360,244);N.kitEditor=e
 N.kitChoice=W.Button(e,"",18,0,260,function()N.kitDisclosure:Hide();N.kitPicker:SetShown(not N.kitPicker:IsShown());N.RefreshKit()end,"selected",34)
 W.Select(N.kitChoice,true);N.kitChoice.label:SetWordWrap(false);N.kitChoice.label:SetWidth(216)
 W.Text(N.kitChoice,"v",236,5,16,24,13)
 N.kitNext=W.Button(e,">",284,0,58,function()N.SelectKitPost(K.selected%#K.posts+1)end,"paper",34)
 hint(N.kitNext,L.K_NEXT);hint(N.kitChoice,L.K_CHOOSE,function()local p=chosen();return p and p.name or L.K_EMPTY end)
 N.kitStateText=W.Text(e,"",18,38,324,20,12,"muted")
 N.kitEditTools=tools(e,60,false)
 local t=W.Frame("Frame",c,0,98,360,246);N.kitOverview=t
 local rows={}
 N.kitList=W.Scroll(t,18,0,324,96,#K.posts,3,function(offset)
  for i,row in ipairs(rows)do
   local index=offset+i;local p=K.posts[index];row:SetShown(p~=nil);row.index=index
   if p then row.label:SetText(p.name);W.Select(row,K.selected==index);icon(row.state,p.awake);row.radius:SetText(tostring(p.radius))end
  end
 end)
 for i=1,3 do
  local row=W.Button(N.kitList,"",0,(i-1)*32,302,function()N.SelectKitPost(rows[i].index)end,"paper",30);rows[i]=row
  row.label:ClearAllPoints();row.label:SetPoint("TOPLEFT",row,"TOPLEFT",34,-2);row.label:SetSize(142,26);row.label:SetJustifyH("LEFT");row.label:SetFont("Fonts\\FRIZQT__.TTF",13,"");row.label:SetWordWrap(false)
  row.state=W.Button(row,"",3,3,27,function()N.ToggleKitState(row.index)end,"paper",24)
  hint(row.state,L.K_STATE_HELP,function()local p=K.posts[row.index];return p and(p.awake and L.K_ASLEEP_ACTION or L.K_AWAKE_ACTION)or "" end)
  row.radius=W.Text(row,"",198,4,48,22,12,"ink","CENTER")
  W.Button(row,"-",176,3,22,function()local p=K.posts[row.index];N.SetKitRadius(p.radius-25,row.index)end,"paper",24)
  W.Button(row,"+",249,3,22,function()local p=K.posts[row.index];N.SetKitRadius(p.radius+25,row.index)end,"paper",24)
  hint(row,function()local p=K.posts[row.index];return p and p.name or ""end)
 end
 N.kitRows=rows
 N.kitSelected=W.Text(t,"",18,100,324,24,16);N.kitSelected:SetWordWrap(false)
 N.kitTableTools=tools(t,126,true)
 N.kitTableTools:EnableMouse(true);hint(N.kitTableTools,function()local p=chosen();return p and p.name or L.K_EMPTY end)
 N.kitAddPost=W.Button(c,L.K_PLACE,18,350,324,function()N.ArmKit("place")end,"leather",34)
 N.plannerReturnIsland=W.Panel(c,18,396,324,56,"inset")
 N.plannerReturn=W.Button(N.plannerReturnIsland,L.RETURN,12,10,300,N.ReturnFromMap,"paper",36)
 -- Shared lower section and return never move when a side tab changes.
 N.kitLower=W.Frame("Frame",c,0,466,360,184)
 W.Rule(N.kitLower,18,16,68);W.Rule(N.kitLower,274,16,68)
 W.Text(N.kitLower,L.K_PATHSEEKER,92,0,176,32,21,"ink","CENTER")
 N.kitOptions=W.Button(N.kitLower,L.K_OPTIONS,18,44,324,function()disclosure(L.K_OPTIONS,L.K_OPTIONS_HELP)end,"paper",30)
 N.kitStatus=W.Text(N.kitLower,"",18,83,324,25,12,"muted")
 N.kitPreview=W.Button(N.kitLower,L.PREVIEW,18,115,324,function()
  if N.BuildPostPreview then N.BuildPostPreview();return end
  local awake=false;for _,p in ipairs(K.posts)do awake=awake or p.awake end
  if awake then K.dirty=false;K.notice=nil else K.notice=L.K_NO_AWAKE end;N.RefreshKit()
 end,"leather",34)
 N.kitSummary=W.Text(N.kitLower,L.K_FIXTURE,18,155,324,28,11,"muted")
 local filters=W.Frame("Frame",c,18,100,324,284);N.kitFilters=filters
 W.Text(filters,L.K_FILTER_TITLE,0,0,324,30,20)
 W.Text(filters,L.K_FILTER_HELP,0,38,324,54,14,"muted")
 local nodeFilter=W.Button(filters,L.K_FILTER_NODES,0,105,324,nil,"paper",32);nodeFilter:SetEnabled(false);nodeFilter:SetAlpha(.5)
 local sourceFilter=W.Button(filters,L.K_FILTER_SOURCES,0,146,324,nil,"paper",32);sourceFilter:SetEnabled(false);sourceFilter:SetAlpha(.5)
 N.kitNodeFilter=nodeFilter;N.kitSourceFilter=sourceFilter
 N.mapContext=W.Text(filters,"",0,187,324,54,12,"muted")
 N.mapClear=W.Button(filters,L.CLEAR,0,250,324,N.ClearFixtureMarks,"paper",30)
 -- Popovers remain within the kit footprint; none change its size or the return island.
 local picker=W.Panel(c,12,94,336,206,"paper");N.kitPicker=picker
 picker:SetFrameLevel(c:GetFrameLevel()+20)
 picker:EnableMouse(true)
 local picks={};picker.list=W.Scroll(picker,8,8,320,192,#K.posts,6,function(offset)
  for i,b in ipairs(picks)do local p=K.posts[offset+i];b.index=offset+i;b:SetShown(p~=nil);if p then b.label:SetText(p.name);W.Select(b,K.selected==b.index)end end
 end)
 for i=1,6 do local b=W.Button(picker.list,"",0,(i-1)*31,298,function()N.SelectKitPost(picks[i].index)end,"paper",29);picks[i]=b;b.label:SetWordWrap(false);hint(b,function()return K.posts[b.index].name end)end
 local d=W.Panel(c,12,496,336,150,"paper");N.kitDisclosure=d
 d:SetFrameLevel(c:GetFrameLevel()+20)
 d:EnableMouse(true)
 d.title=W.Text(d,"",12,12,270,26,18);W.Button(d,"X",297,10,26,function()d:Hide()end,"paper",26)
 d.text=W.Text(d,"",12,44,310,96,14)
 -- Pending placement replaces only the upper editor area and is explicitly cancellable.
 local a=W.Panel(c,12,100,336,195,"paper");N.kitPlacement=a
 a:SetFrameLevel(c:GetFrameLevel()+20)
 a:EnableMouse(true)
 a.text=W.Text(a,"",16,18,304,110,16)
 W.Button(a,L.K_CANCEL,16,143,304,N.CancelKitPlacement,"paper",34)
 local h=W.Button(UIParent,"",0,0,38,function()N.SetKitOpen(true)end,"leather",38);N.mapHandle=h
 h:ClearAllPoints();h:SetPoint("TOPLEFT",WorldMapFrame or UIParent,"TOPLEFT",8,-170);h:SetFrameStrata("DIALOG");h:SetClampedToScreen(true)
 W.Icon(h,7,7,"INV_Misc_Map_01",24);hint(h,L.K_TITLE,L.K_OPEN)
 picker:Hide();d:Hide();a:Hide();c:Hide();h:Hide()
end
function N.SyncKitMap()
 K.stats.mapChecks=K.stats.mapChecks+1
 local map=WorldMapFrame
 local mapID=map and map.GetMapID and map:GetMapID()
 K.buckets=K.buckets or {}
 local key=mapID or 0
 -- SetMapID may be notified repeatedly without changing the displayed map.
 -- Do not rebuild labels, sliders or row skins for an unchanged identity.
 if K.mapKey==key then return end
 K.stats.mapChanges=K.stats.mapChanges+1
 if K.mapKey~=key then
  if K.mapKey then K.buckets[K.mapKey]={posts=K.posts,selected=K.selected,serial=K.serial}end
  local saved=K.buckets[key]
  if saved then K.posts=saved.posts;K.selected=saved.selected;K.serial=saved.serial elseif N.targets then K.posts={};K.selected=0;K.serial=0 else seed()end
  K.mapKey=key;K.armed=nil;K.dirty=true;K.notice=nil
 end
 local info=mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
 N.kitZone:SetText(info and info.name or L.K_MAP)
 N.RefreshKit()
end
function N.BeginKit(planning)
 K.planning=planning==true;K.armed=nil
 local map=WorldMapFrame
 N.SyncKitMap()
 if hooksecurefunc and map and map.SetMapID and not N.kitZoneHooked then
  N.kitZoneHooked=true;hooksecurefunc(map,"SetMapID",function()if N.mapActive then N.SyncKitMap()end end)
 end
 N.controller:SetScale(math.min(1,(UIParent:GetHeight()-40)/660,(UIParent:GetWidth()-40)/430))
 N.SetKitMode("edit");N.SetKitOpen(true)
 local scroll=map and map.ScrollContainer
 if scroll and scroll.HookScript and not N.kitMapHooked then
  N.kitMapHooked=true
  scroll:HookScript("OnMouseUp",function(self,button)
   if not N.mapActive or not K.armed then return end
   if button=="RightButton"then N.CancelKitPlacement()
   elseif button=="LeftButton" and self.GetNormalizedCursorPosition then
    local x,y=self:GetNormalizedCursorPosition();N.Safe("fixture post placement",N.PlaceKitFixture,x,y)
   end
  end)
 end
end
function N.KitFixture(which)
 N.BuildMapControls()
 if which=="empty"then K.posts={};K.selected=0
 else seed();if which=="long"then K.posts[2].name=L.K_LONG_NAME elseif which=="asleep"then for _,p in ipairs(K.posts)do p.awake=false end end end
 K.dirty=true;K.notice=nil;K.armed=nil;N.RefreshKit()
end
