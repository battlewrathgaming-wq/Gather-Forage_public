local _,N=...
local L,S,A=N.L,N.overview,N.Art
local R={dots={},summaries={},records={},recordList={},fades={},created=0};N.renderer=R
local function resourceIcon(resource)
 if resource.resolvedIcon then return resource.resolvedIcon end
 local getter=C_Item and C_Item.GetItemIconByID or GetItemIcon
 local icon=getter and getter(resource.itemID)
 -- The client/simulator may return the question-mark placeholder for an uncached item.
 if icon and icon~=134400 then resource.resolvedIcon=icon;return icon end
 return resource.icon
end
local function text(parent,value,size)
 local t=parent:CreateFontString(nil,"OVERLAY");t:SetFont("Fonts\\FRIZQT__.TTF",size or 12,"")
 t:SetTextColor(1,.9,.68);t:SetText(value);return t
end
local function tip(owner,title,body)
 local tooltip=R.tooltip
 tooltip:SetOwner(owner,"ANCHOR_RIGHT");tooltip:SetText(title)
 if body then tooltip:AddLine(body,.85,.82,.72,true)end
 tooltip:Show()
end
local function hidden(cell)
 local untilTime=S.hidden[tostring(S.mapID).."/"..cell]
 return untilTime and untilTime>GetTime()
end
function R:IsVisible()return self.map and self.map:IsShown()end
function R:Dimensions()
 local c=self.map:GetCanvas();return c:GetWidth(),c:GetHeight()
end
function R:Schedule(active)
 if not self.driver then self.driver=CreateFrame("Frame",nil,self.map)end
 self.driver:SetScript("OnUpdate",active and function()N.StepOverview()end or nil)
end
function R:Clear()
 A.Sleep()
 self.layoutDirty=nil
 if self.map then
  self.map:RemoveAllPinsByTemplate("GatherNextRMLDotTemplate")
  self.map:RemoveAllPinsByTemplate("GatherNextRMLSummaryTemplate")
 end
 self.dots={};self.summaries={};self.hover=nil;self.reveal=nil;self.focusAnchor=nil
 self.records={};self.recordList={};self.fades={};self.staging=nil
end
function R:Begin(id,resource,group,placement)
 self.staging={id=id,resource=resource,group=group,placement=placement,dots={},alpha=0,shown=false}
end
function R:Abort()
 local record=self.staging;self.staging=nil
 if not record then return end
 for _,p in ipairs(record.dots)do self.map:RemovePin(p)end
 if record.summary then self.map:RemovePin(record.summary)end
 local dots,summaries={},{}
 for _,p in ipairs(self.dots)do if p.record~=record then dots[#dots+1]=p end end
 for _,p in ipairs(self.summaries)do if p.record~=record then summaries[#summaries+1]=p end end
 self.dots,self.summaries=dots,summaries
end
function R:RecordAlpha(record,alpha)
 record.alpha=alpha
 for _,p in ipairs(record.dots)do p:SetAlpha(record.shown and not hidden(p.cell) and alpha or 0)end
 local pin=record.summary
 if pin then local gone=not record.shown or hidden(pin.group.cell);A.Alpha(pin,gone);pin:EnableMouse(not gone and alpha>0)end
end
function R:Publish(reduced)
 self.layoutDirty=true
 local record=assert(self.staging);self.staging=nil;record.shown=true
 self.records[record.id]=record;self.recordList[#self.recordList+1]=record
 for _,dot in ipairs(record.dots)do self:StylePoint(dot)end
 if reduced then self:RecordAlpha(record,1)else self.fades[record.id]={record=record,start=GetTime()}end
 A.Wake()
end
function R:Fade(reduced)
 local updates=0;local now=GetTime()
 for id,f in pairs(self.fades)do
  local t=reduced and 1 or math.min(1,math.max(0,(now-f.start)/.18))
  self:RecordAlpha(f.record,t*t*(3-2*t));updates=updates+#f.record.dots+(f.record.summary and 1 or 0)
  if t>=1 then self.fades[id]=nil end
 end
 return updates
end
function R:Sync(selected)
 self.fades={};self.hover=nil;if self.tooltip then self.tooltip:Hide()end
 local restored,retained=0,0
 for _,record in ipairs(self.recordList)do
  local show=selected[record.resource.key]~=nil
  if show then if record.shown then retained=retained+1 else restored=restored+1 end end
  record.shown=show
  if not show or record.alpha~=1 then self:RecordAlpha(record,show and 1 or 0)end
 end
 self:Restyle();A.Wake();return restored,retained
end
function R:HideRecords()self:Sync({})end
function R:LayoutWorker()
 return coroutine.create(function()
  local w,h=self:Dimensions();local canvasScale=self.map:GetCanvas():GetEffectiveScale();local items={}
  -- Newer summaries yield first, preserving earlier settled placements where possible.
  for index=#self.summaries,1,-1 do
   local pin=self.summaries[index]
   if pin.record.shown and not hidden(pin.group.cell)then
    local scale=pin:GetEffectiveScale()/canvasScale;local unit=1/canvasScale
    local half=math.max(28,pin.count:GetStringWidth())*scale/2+3*unit
    local col,row=math.floor(pin.group.x/.16),math.floor(pin.group.y/.16)
    local item={pin=pin,x=pin.placement.x,y=pin.placement.y,half=half,top=16*scale,bottom=29*scale,unit=unit,
     left=col*.16*w-24*unit,right=(col+1)*.16*w+24*unit,upper=row*.16*h-24*unit,lower=(row+1)*.16*h+24*unit,nodes={}}
    local payload=N.payloads[pin.resource.key]
    for _,index in ipairs(pin.group.members)do local p=payload.points[index];item.nodes[#item.nodes+1]={p[1]*w,p[2]*h};coroutine.yield()end
    items[#items+1]=item
   end
   coroutine.yield()
  end
  local moved,unresolved=N.ResolveSummaryLayout(items,w,h,function(item,x,y)
   local pin=item.pin
   if self.hover==pin then return false end -- Do not move an active mouse target.
   pin.placement.x,pin.placement.y=x,y;pin:SetPosition(x/w,y/h);A.dirty=true;return true
  end)
  self.layoutDirty=nil
  return {moved=moved,unresolved=unresolved}
 end)
end
function R:VisibleFrames()
 local n=0;for _,r in ipairs(self.recordList)do if r.shown then n=n+#r.dots+(r.summary and 1 or 0)end end;return n
end
function R:Point(p,resource)
 local dot=self.map:AcquirePin("GatherNextRMLDotTemplate",p,resource)
 dot.record=assert(self.staging);self.staging.dots[#self.staging.dots+1]=dot
 self.dots[#self.dots+1]=dot;self:StylePoint(dot);return dot
end
function R:Group(g,resource,dots,placement,w,h)
 if not placement then return nil end
 local pin=self.map:AcquirePin("GatherNextRMLSummaryTemplate",g,resource,placement,w,h)
 pin.record=assert(self.staging);self.staging.summary=pin
 self.summaries[#self.summaries+1]=pin;pin:SetAlpha(0);pin.artAlpha=0;pin:EnableMouse(false);return pin
end
function R:Connect(dot,summary,g,resource)
 dot.group=g;dot.summary=summary
 if summary then
  if not dot.trail then dot.trail=dot:CreateLine(nil,"BACKGROUND");dot.trail:SetThickness(1)end
  dot.trail:SetColorTexture(A.styled and .25 or .34,A.styled and .30 or .48,A.styled and .19 or .22,.14)
  dot.trail:SetStartPoint("CENTER",dot,0,0);dot.trail:SetEndPoint("CENTER",summary,0,0)
 end
 self:StylePoint(dot)
end
function R:StylePoint(dot)
 local bright=self.hover and self.hover.group==dot.group or self.reveal==dot.resource.id
 local gone=hidden(dot.cell) or not dot.record or not dot.record.shown
 dot:SetAlpha(gone and 0 or dot.record.alpha)
 if A.styled then A.Point(dot,bright)else dot.fill:SetColorTexture(bright and .9 or .25,bright and 1 or .42,bright and .55 or .19,bright and 1 or .35)
 dot.fill:SetAlpha(1);dot.fill:SetSize(bright and 5 or 3,bright and 5 or 3)end
 if dot.trail then dot.trail:SetShown(dot.summary~=nil and not bright and not gone and not hidden(dot.group.cell))end
end
function R:Restyle()
 A.dirty=true
 for _,dot in ipairs(self.dots)do self:StylePoint(dot)end
 for _,pin in ipairs(self.summaries)do
  local gone=hidden(pin.group.cell) or not pin.record.shown
  -- Preserve current opacity so the shared driver eases neighbours down and back up.
  if self.hover==pin then pin.clarity=1 end
  A.Alpha(pin,gone);pin:EnableMouse(not gone and pin.record.alpha>0)
 end
end
function R:HideCell(pin)
 local mapID=S.mapID;local cell=pin.group.cell;local key=mapID.."/"..cell
 local deadline=GetTime()+20;S.hidden[key]=deadline;local identity=pin.identity
 S.relocated[pin.resource.key.."/"..pin.group.id]=pin.placement.edge
 self.hover=nil;self.tooltip:Hide();self:Restyle()
 C_Timer.After(20,function()
  if S.hidden[key]~=deadline then return end
  S.hidden[key]=nil
  if S.mapID~=mapID or not R:IsVisible() or not S.visible or next(S.suppressed) then return end
  -- Reposition only the clicked summary; preserve neighbouring placements.
  local alive
  for _,p in ipairs(R.summaries)do if p==pin and p.identity==identity then alive=true;break end end
  if alive then
   local w,h=R:Dimensions();local occupied={}
   for _,p in ipairs(R.summaries)do if p~=pin then occupied[#occupied+1]=p.placement end end
   local worker=coroutine.create(function()return N.Place(pin.group,N.payloads[pin.resource.key].points,w,h,occupied,pin.placement.edge)end)
   local generation=S.generation
   local function step()
    if S.generation~=generation or not R:IsVisible()then return end
    local started=debugprofilestop()
    for _=1,64 do
     local ok,result=coroutine.resume(worker)
     if not ok then geterrorhandler()(result);return end
     if coroutine.status(worker)=="dead"then
      pin.placement=result;pin.record.placement=result;pin:SetPosition(result.x/w,result.y/h);R:Restyle();R.layoutDirty=true
      if not S.running then N.RefreshOverview(S.mapID,'relocation')end
      return
     end
     if debugprofilestop()-started>=1.25 then break end
    end
    C_Timer.After(0,step)
   end
   step()
  end
  R:Restyle()
 end)
end
function R:Drawer()
 if not self.drawer then return end
 if next(S.suppressed)then self.drawer:Hide();self.tooltip:Hide();return end
 local rows=N.Resources(S.mapID);local zone=N.index.zones[S.mapID]
 self.drawer.title:SetText(zone and zone.name or L.NO_ZONE)
 self.drawer.empty:SetText(#rows==0 and (zone and L.NO_PROFESSION or L.NO_ZONE) or "")
 self.drawer:SetHeight(#rows==0 and 142 or 108+math.ceil(#rows/7)*51)
 for _,b in ipairs(self.drawer.buttons)do b:Hide()end
 for i,r in ipairs(rows)do
  local b=self.drawer.buttons[i]
  if not b then
   b=CreateFrame("Button",nil,self.drawer);b:SetSize(44,47)
   b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetSize(25,25);b.icon:SetPoint("TOP",0,-2)
   b.check=b:CreateTexture(nil,"OVERLAY");b.check:SetSize(16,16);b.check:SetPoint("TOPRIGHT",0,0);b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check");b.check:SetVertexColor(.76,.63,.35)
   b.count=text(b,"",11);b.count:SetPoint("BOTTOM",0,1)
   b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","ADD");b:GetHighlightTexture():SetVertexColor(.65,.53,.32,.15)
   b:SetScript("OnEnter",function(self)R.drawer.title:SetText(self.resource.name);tip(self,self.resource.name,L.RESOURCE_HINT:format(self.resource.count));end)
   b:SetScript("OnLeave",function()R.tooltip:Hide();local z=N.index.zones[S.mapID];R.drawer.title:SetText(z and z.name or L.NO_ZONE)end)
   b:SetScript("OnClick",function(self)N.ChooseResource(self.resource);R:Drawer()end)
   self.drawer.buttons[i]=b
  end
  b.resource=r;b:ClearAllPoints();b:SetPoint("TOPLEFT",10+((i-1)%7)*46,-50-math.floor((i-1)/7)*51)
  b.icon:SetTexture(resourceIcon(r));A.Decorate(b,b.icon);b.icon:SetDesaturated(A.styled and not S.chosen[r.key]);b:SetAlpha(S.chosen[r.key] and 1 or .8);b.check:SetShown(S.chosen[r.key]==true);b.count:SetText(r.count);b:Show()
 end
 self.drawer:Show()
 self.drawer.away=0
 self.drawer:SetScript("OnUpdate",function(self,elapsed)
  if self:IsMouseOver(12,-12,-12,12) or R.portal:IsMouseOver(12,-12,-12,12)then self.away=0
  else self.away=self.away+elapsed;if self.away>.3 then self:Hide();self:SetScript("OnUpdate",nil)end end
 end)
end
function R:BuildPortal()
 self.tooltip=CreateFrame("GameTooltip","GatherNextRMLTooltip",UIParent,"GameTooltipTemplate")
 if self.tooltip.SetMinimumWidth then self.tooltip:SetMinimumWidth(230)end
 local p=CreateFrame("Button",nil,self.map.ScrollContainer,"BackdropTemplate");self.portal=p
 p:SetSize(28,28);p:SetPoint("BOTTOMLEFT",48,12);p:SetFrameLevel(self.map:GetFrameLevel()+30)
 p:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12});p:SetBackdropColor(.1,.07,.03,.95)
 local icon=p:CreateTexture(nil,"ARTWORK");p.icon=icon;icon:SetSize(20,20);icon:SetPoint("CENTER");icon:SetTexture(A.path.."sprig");A.Decorate(p,icon)
 p:SetScript("OnEnter",function()R:Drawer()end);p:SetScript("OnClick",function()N.ToggleOverview()end)
 local d=CreateFrame("Frame",nil,self.map.ScrollContainer,"BackdropTemplate");self.drawer=d;d.buttons={}
 d:SetSize(344,100);d:SetPoint("BOTTOMLEFT",p,"TOPLEFT",-6,4);d:SetFrameLevel(p:GetFrameLevel()+2);d:EnableMouse(true)
 d:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12});d:SetBackdropColor(.12,.10,.07,.97);d:SetBackdropBorderColor(.57,.46,.28,1)
 d.title=text(d,"",13);d.title:SetPoint("TOPLEFT",12,-12)
 d.nodeLabel=text(d,L.NODE_TYPES,10);d.nodeLabel:SetPoint("TOPLEFT",12,-33)
 d.empty=text(d,"",12);d.empty:SetPoint("TOPLEFT",12,-52);d.empty:SetWidth(320);d.empty:SetWordWrap(true)
 d.infoLabel=text(d,L.INFO,10);d.infoLabel:SetPoint("BOTTOMLEFT",12,34)
 d.help=CreateFrame("Button",nil,d);d.help:SetSize(160,23);d.help:SetPoint("BOTTOMLEFT",12,8)
 d.help.label=text(d.help,L.GROUP_CONTROLS,11);d.help.label:SetPoint("LEFT")
 d.help:SetScript("OnEnter",function(self)tip(self,L.GROUP_CONTROLS,L.GROUP_CONTROLS_HINT)end)
 d.help:SetScript("OnLeave",function()R.tooltip:Hide()end)
 d:SetScript("OnHide",function(self)self:SetScript("OnUpdate",nil);R.tooltip:Hide()end);d:Hide()
end
function N.AttachOverview()
 if R.map or not WorldMapFrame or not MapCanvasPinMixin or not MapCanvasDataProviderMixin then return end
 R.map=WorldMapFrame
 GatherNextRMLDotMixin=CreateFromMixins(MapCanvasPinMixin)
 function GatherNextRMLDotMixin:OnLoad()
  R.created=R.created+1
  self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI");self:SetScalingLimits(1,1,1);self:SetSize(4,4);self:EnableMouse(false)
  self.fill=self:CreateTexture(nil,"ARTWORK");self.fill:SetPoint("CENTER")
 end
 function GatherNextRMLDotMixin:OnAcquired(point,resource)
  self.record=nil;self:SetAlpha(0);self.resource=resource;self.group=nil;self.summary=nil;self.cell=N.CellKey(point[1],point[2]);self:SetPosition(point[1],point[2])
  if self.trail then self.trail:Hide()end
 end
 function GatherNextRMLDotMixin:OnReleased()if self.trail then self.trail:Hide()end;self.resource=nil;self.group=nil;self.summary=nil end
 GatherNextRMLSummaryMixin=CreateFromMixins(MapCanvasPinMixin)
 function GatherNextRMLSummaryMixin:OnLoad()
  R.created=R.created+1
  self:UseFrameLevelType("PIN_FRAME_LEVEL_TOPMOST");self:SetScalingLimits(1,1,1);self:SetSize(24,24)
  self.icon=self:CreateTexture(nil,"ARTWORK");self.icon:SetAllPoints();self.icon:SetTexCoord(.08,.92,.08,.92);A.Decorate(self,self.icon)
  self.count=text(self,"",11);self.count:SetPoint("TOP",self,"BOTTOM",0,-1)
  if self.SetPassThroughButtons then self:SetPassThroughButtons()end
 end
 function GatherNextRMLSummaryMixin:OnAcquired(group,resource,placement,w,h)
  self.clarity=.62;self.artAlpha=nil;self.group=group;self.resource=resource;self.placement=placement;self.identity=resource.key.."/"..group.id
  self.icon:SetTexture(resourceIcon(resource));self.count:SetText(group.count);self:SetPosition(placement.x/w,placement.y/h)
 end
 function GatherNextRMLSummaryMixin:OnMouseEnter()
  R.hover=self;R:Restyle();R.tooltip:Hide()
 end
 function GatherNextRMLSummaryMixin:OnMouseLeave()R.hover=nil;R:Restyle();R.tooltip:Hide()end
 function GatherNextRMLSummaryMixin:ShouldMouseButtonBePassthrough()return false end
 function GatherNextRMLSummaryMixin:OnClick(button)
  if button=="RightButton"then R:HideCell(self)else R.reveal=R.reveal~=self.resource.id and self.resource.id or nil;R.focusAnchor=R.reveal and self or nil;R:Restyle()end
 end
 function GatherNextRMLSummaryMixin:OnReleased()
  if R.hover==self then R.hover=nil;R.tooltip:Hide()end;self.group=nil;self.resource=nil;self.identity=nil
 end
 R:BuildPortal()
 local provider=CreateFromMixins(MapCanvasDataProviderMixin);R.provider=provider
 function provider:RefreshAllData()
  local id=R.map:GetMapID()
  if R.active and id==S.mapID then return end
  R.active=R:IsVisible();N.RefreshOverview(id);R.drawer:Hide()
 end
 function provider:OnShow()self:RefreshAllData()end
 function provider:OnHide()R.active=false;N.StopOverview();R.drawer:Hide()end
 function provider:RemoveAllData()R.active=false;N.StopOverview();R:Clear()end
 function provider:OnCanvasSizeChanged()
  local w,h=R:Dimensions()
  if w~=R.width or h~=R.height then R.width,R.height=w,h;R.active=false;self:RefreshAllData()end
 end
 function provider:OnCanvasScaleChanged()A.dirty=true end
 R.map:AddDataProvider(provider)
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN");events:RegisterEvent("ADDON_LOADED");events:RegisterEvent("SKILL_LINES_CHANGED")
events:SetScript("OnEvent",function(_,event)
 N.AttachOverview()
 if event=="SKILL_LINES_CHANGED" and R.map then N.RefreshOverview(R.map:GetMapID());R.drawer:Hide()end
end)
SLASH_GATHERNEXTRESOURCEMAP1="/gnmap"
SlashCmdList.GATHERNEXTRESOURCEMAP=function(command)
 local cmd=(command or ""):lower():match("^%s*(.-)%s*$")
 if cmd=="art styled" or cmd=="art classic"then A.SetStyle(cmd=="art styled");print(L.ART_STYLE:format(cmd=="art styled"and L.ART_STYLED or L.ART_CLASSIC));return
 elseif cmd=="artprobe"then A.BeginProbe();return
 elseif cmd=="demo" then N.professionFixture={mining=true,herbalism=true};print(L.DEMO)
 elseif cmd=="motion off" or cmd=="motion on"then S.reduced=cmd=="motion off";print(S.reduced and L.MOTION_OFF or L.MOTION_ON);if R.map then N.RefreshOverview(S.mapID,'motion')end;return
 elseif cmd=="live"then N.professionFixture=nil
 elseif cmd=="native"then N.environment="native";print(L.NATIVE);return
 elseif cmd=="hide"then S.visible=false;N.RefreshOverview(S.mapID);return end
 if not WorldMapFrame and C_AddOns then C_AddOns.LoadAddOn("Blizzard_WorldMap")end
 N.AttachOverview()
 if not R.map then print(L.MAP_UNAVAILABLE);return end
 if not R.map:IsShown() then if OpenWorldMap then OpenWorldMap()elseif ShowUIPanel then ShowUIPanel(R.map)end end
 N.RefreshOverview(R.map:GetMapID());R:Drawer()
end
