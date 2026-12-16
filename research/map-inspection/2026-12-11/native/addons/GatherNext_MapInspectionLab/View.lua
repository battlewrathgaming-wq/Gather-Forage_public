local _,N=...
local L=N.L
local art='Interface\\AddOns\\GatherNext_MapInspectionLab\\Art\\'
local V={dots={},groups={}};N.view=V
local function text(parent,value,size)
 local t=parent:CreateFontString(nil,'OVERLAY');t:SetFont('Fonts\\FRIZQT__.TTF',size or 12,'');t:SetTextColor(.19,.13,.07);t:SetText(value or '');t:SetJustifyH('LEFT');return t
end
N.Text=text
local function box(parent,width,height,dark)
 local f=CreateFrame('Frame',nil,parent,'BackdropTemplate');f:SetSize(width,height)
 f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
 if dark then f:SetBackdropColor(.16,.11,.06,.99)else f:SetBackdropColor(.85,.76,.55,.99)end
 f:SetBackdropBorderColor(.55,.44,.26,1);return f
end
N.Box=box
function N.Button(parent,label,width,click)
 local b=CreateFrame('Button',nil,parent,'BackdropTemplate');b:SetSize(width,30)
 b:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=10});b:SetBackdropColor(.22,.16,.09,1);b:SetBackdropBorderColor(.6,.48,.28,1)
 b.label=text(b,label,12);b.label:SetTextColor(.92,.83,.63);b.label:SetPoint('CENTER');b:SetScript('OnClick',click)
 b:SetScript('OnEnter',function()b:SetBackdropColor(.35,.27,.16,1)end);b:SetScript('OnLeave',function()b:SetBackdropColor(.22,.16,.09,1)end);return b
end
function V:Dimensions()local canvas=self.map:GetCanvas();return canvas:GetWidth(),canvas:GetHeight()end
function V:PlaceCard()
 if self.draggingCard then return end
 local p=self.card;p:ClearAllPoints();p:SetScale(math.min(1,(UIParent:GetHeight()-30)/p:GetHeight()))
 local right=self.map:GetRight();local width=UIParent:GetWidth();local ratio=self.map:GetEffectiveScale()/UIParent:GetEffectiveScale()
 if self.cardOffset then p:SetPoint('TOPLEFT',self.map,'TOPRIGHT',self.cardOffset.x,self.cardOffset.y)
 elseif right and right*ratio+12+p:GetWidth()*p:GetScale()<width then p:SetPoint('TOPLEFT',self.map,'TOPRIGHT',10,0)
 elseif self.map:GetLeft() and self.map:GetLeft()*ratio>p:GetWidth()*p:GetScale()+12 then p:SetPoint('TOPRIGHT',self.map,'TOPLEFT',-10,0)
 else p:SetPoint('TOPRIGHT',UIParent,'TOPRIGHT',-12,-30)end
 p:SetFrameStrata(self.map:GetFrameStrata());p:SetFrameLevel(self.map:GetFrameLevel()+50);p:SetClampedToScreen(true)
end
function V:SaveCardPosition()
 local p=self.card;p:StopMovingOrSizing();self.draggingCard=nil
 local left,top=p:GetLeft(),p:GetTop();local right,mapTop=self.map:GetRight(),self.map:GetTop()
 if left and top and right and mapTop then
  local scale=p:GetEffectiveScale();local mapScale=self.map:GetEffectiveScale()
  self.cardOffset={x=left-right*mapScale/scale,y=top-mapTop*mapScale/scale}
 end
 self:PlaceCard()
end
function V:BuildCard()
 local p=box(UIParent,310,630);self.card=p;p:EnableMouse(true);p:SetMovable(true)
 local title=box(p,306,64,true);title:SetPoint('TOP',0,-2)
 p.title=title;title:EnableMouse(true);title:RegisterForDrag('LeftButton')
 title:SetScript('OnDragStart',function()V.draggingCard=true;p:StartMoving()end)
 title:SetScript('OnDragStop',function()V:SaveCardPosition()end)
 p:SetScript('OnHide',function()if V.draggingCard then V:SaveCardPosition()end end)
 local icon=title:CreateTexture(nil,'ARTWORK');icon:SetSize(34,34);icon:SetPoint('LEFT',15,0);icon:SetTexture(N.fixture.material.icon)
 local label=text(title,L.TITLE,10);label:SetTextColor(.75,.64,.4);label:SetPoint('TOPLEFT',58,-12)
 local name=text(title,N.fixture.material.name,20);p.materialName=name;p.materialIcon=icon;name:SetTextColor(.94,.79,.49);name:SetPoint('TOPLEFT',58,-29)
 p.scope=text(p,'',10);p.scope:SetPoint('TOPLEFT',16,-82)
 p.zone=text(p,N.fixture.zone,18);p.zone:SetPoint('TOPLEFT',16,-103)
 p.count=text(p,'',11);p.count:SetPoint('TOPLEFT',16,-132);p.count:SetWidth(278);p.count:SetWordWrap(true)
 p.choose=CreateFrame('Frame',nil,p);p.choose:SetSize(278,230);p.choose:SetPoint('TOPLEFT',16,-174)
 local heading=text(p.choose,L.UNIT,10);heading:SetPoint('TOPLEFT');p.choose.heading=heading
 p.choose.offset=0;p.choose.rows={}
 for i=1,6 do local b=N.Button(p.choose,'',278,function(self)
  local c=N.current;if not c or not self.source then return end
  local request=N.NewRequest(self.source.key,c.request.origin,c.request.data);request.onReturn=c.request.onReturn;request.onExit=c.request.onExit;request.returnTo=c.request.returnTo;N.Open(request)
 end);b:SetPoint('TOPLEFT',0,-24-(i-1)*31);b.label:SetWidth(264);b.label:SetJustifyH('LEFT');p.choose.rows[i]=b end
 p.choose:EnableMouseWheel(true);p.choose:SetScript('OnMouseWheel',function(self,delta)self.offset=math.max(0,math.min(math.max(0,#N.current.sources-6),self.offset-delta));V:Choices()end)
 p.choose.prev=N.Button(p.choose,'<',34,function()p.choose.offset=math.max(0,p.choose.offset-6);V:Choices()end);p.choose.prev:SetPoint('TOPLEFT',0,-215)
 p.choose.next=N.Button(p.choose,'>',34,function()p.choose.offset=math.min(math.max(0,#N.current.sources-6),p.choose.offset+6);V:Choices()end);p.choose.next:SetPoint('TOPRIGHT',0,-215)
 p.choose.page=text(p.choose,'',11);p.choose.page:SetPoint('TOP',0,-224)
 p.unit=CreateFrame('Frame',nil,p);p.unit:SetSize(278,238);p.unit:SetPoint('TOPLEFT',16,-174)
 local u=p.unit;u.heading=text(u,L.UNIT,10);u.heading:SetPoint('TOPLEFT')
 u.name=text(u,'',17);u.name:SetPoint('TOPLEFT',0,-22);u.name:SetWidth(194);u.name:SetWordWrap(true)
 u.portrait=box(u,60,60,true);u.portrait:SetPoint('TOPRIGHT',0,0);local placeholder=text(u.portrait,L.PORTRAIT,8);placeholder:SetWidth(52);placeholder:SetWordWrap(true);placeholder:SetTextColor(.77,.65,.43);placeholder:SetJustifyH('CENTER');placeholder:SetPoint('CENTER')
 u.values={};for i,key in ipairs({'SOURCE','MATERIAL','RATE','COUNT'})do
  local left=text(u,L[key],11);left:SetPoint('TOPLEFT',0,-78-(i-1)*26)
  local value=text(u,'',11);value:SetPoint('TOPRIGHT',0,-78-(i-1)*26);value:SetJustifyH('RIGHT');u.values[i]=value
 end
 u.note=text(u,L.RECORDED,11);u.note:SetWidth(278);u.note:SetWordWrap(true);u.note:SetPoint('TOPLEFT',0,-190)
 p.link=N.Button(p,L.LINK,278,function()V:ShowLink()end);p.link:SetPoint('TOPLEFT',16,-412)
 p.back=N.Button(p,L.RETURN:format(L.FINDER),278,function()N.End(true)end);p.back:SetPoint('TOPLEFT',16,-456)
 p.broad=N.Button(title,'<',30,function()local c=N.current;if c then local r=N.NewRequest(nil,c.request.origin,c.request.data);r.onReturn=c.request.onReturn;r.onExit=c.request.onExit;r.returnTo=c.request.returnTo;N.Open(r)end end);p.broad:SetPoint('TOPRIGHT',-9,-9)
 p.broad:HookScript('OnEnter',function()if GameTooltip then GameTooltip:SetOwner(p.broad,'ANCHOR_LEFT');GameTooltip:SetText(L.ZONE_VIEW);GameTooltip:Show()end end)
 p.broad:HookScript('OnLeave',function()if GameTooltip then GameTooltip:Hide()end end)
 p.help=text(p,L.HELP,11);p.help:SetPoint('TOPLEFT',16,-542);p.help:SetWidth(278);p.help:SetWordWrap(true)
 p.status=text(p,L.PREPARING,11);p.status:SetPoint('TOPLEFT',16,-578);p.status:SetWidth(278);p.status:SetWordWrap(true)
 p:Hide()
 self.suspended=text(self.map.ScrollContainer,L.SUSPENDED,10);self.suspended:SetTextColor(.84,.72,.48);self.suspended:SetPoint('BOTTOMLEFT',80,20);self.suspended:Hide()
end
function V:ShowLink()
 local c=N.current;if not c or not c.request.sourceKey then return end
 if not self.link then
  local f=box(self.card,286,86);f:SetPoint('BOTTOM',0,14);f:SetFrameLevel(self.card:GetFrameLevel()+10);self.link=f
  local edit=CreateFrame('EditBox',nil,f,'InputBoxTemplate');edit:SetSize(258,24);edit:SetPoint('TOP',0,-12);edit:SetAutoFocus(false);edit:SetFontObject(ChatFontNormal);f.edit=edit
  local close=N.Button(f,L.CLOSE,90,function()f:Hide()end);close:SetPoint('BOTTOM',0,7)
  edit:SetScript('OnEscapePressed',function()f:Hide()end)
 end
 local s=c.sources[1];self.link.edit:SetText('https://www.wowhead.com/forever/'..(s.kind=='npc'and 'npc' or 'object')..'='..s.id);self.link:Show();self.link.edit:SetFocus();self.link.edit:HighlightText()
end
function V:Header(c)
 local p=self.card;local d=c.request.data or N.fixture
 if p.dataset~=d then
  p.dataset=d;p.choose.offset=0;p.materialName:SetText(d.material.name);p.materialIcon:SetTexture(d.material.icon);p.zone:SetText(d.zone)
 end
 local one=c.request.sourceKey~=nil;local s=one and c.sources[1]
 p.scope:SetText(one and L.SOURCE_SCOPE or L.MATERIAL_SCOPE);p.count:SetText(#c.points>0 and (#c.sources==1 and L.SCOPE_SINGLE:format(#c.points)or L.SCOPE_COUNT:format(#c.points,#c.sources))or L.PREPARING)
 p.unit:SetShown(one);p.link:SetShown(one);p.broad:SetShown(one)
 p.choose:SetShown(not one);if not one then self:Choices()end
 if one then
  p.unit.heading:SetText(s.kind=='npc'and L.UNIT or L.OBJECT);p.unit.name:SetText(s.name);p.unit.portrait:SetShown(s.kind=='npc');p.unit.name:SetWidth(s.kind=='npc'and 194 or 278)
  p.unit.values[1]:SetText(s.method or (s.kind=='npc'and L.DROP or L.OBJECT_DROP));p.unit.values[2]:SetText(d.material.name)
  p.unit.values[3]:SetText(s.rate and string.format('%.2f%%',s.rate)or L.UNKNOWN);p.unit.values[4]:SetText(tostring(#c.points))
 end
 p.back.label:SetText(L.RETURN:format(c.request.origin=='Seeker'and L.SEEKER or L.FINDER))
 local selected;for _,g in ipairs(c.groups)do if g.id==c.selectedGroupID then selected=g end end
 p.status:SetText((not c.ready or #self.fades>0)and L.PREPARING or selected and L.SELECTED:format(selected.count,#c.points)or #c.points>0 and L.ALL:format(#c.points)or L.PREPARING)
 self:PlaceCard();p:Show();self.suspended:SetShown(GatherNextResourceMapLab~=nil)
end
function V:Choices()
 local p=self.card.choose;local sources=N.current and N.current.sources or {};local count=#sources
 p.heading:SetText(L.CHOOSE_SOURCE)
 for i,b in ipairs(p.rows)do b.source=sources[p.offset+i];b:SetShown(b.source~=nil);if b.source then b.label:SetText(b.source.name)end end
 p.page:SetText(L.SOURCE_PAGE:format(math.min(count,p.offset+1),math.min(count,p.offset+6),count));p.prev:SetEnabled(p.offset>0);p.next:SetEnabled(p.offset+6<count)
end
function V:Point(point,index)
 local pin=self.map:AcquirePin('GatherNextMILDotTemplate',point);pin.record=self.activeDisplay;pin:SetAlpha(0);pin.revealAlpha=0;pin.targetAlpha=1
 self.dots[#self.dots+1]=pin;self.byIndex[index]=pin
end
function V:Group(group,placement,w,h)
 local pin=self.map:AcquirePin('GatherNextMILGroupTemplate',group,placement,w,h);pin.record=self.activeDisplay;pin.revealAlpha=0;pin.targetAlpha=1;pin:SetAlpha(0);self.groups[#self.groups+1]=pin
 for _,index in ipairs(group.members)do local dot=self.byIndex[index];dot.group=group
  if not dot.line then dot.line=dot:CreateLine(nil,'BACKGROUND');dot.line:SetThickness(1)end
  dot.line:SetColorTexture(.3,.31,.18,.12);dot.line:SetStartPoint('CENTER',dot,0,0);dot.line:SetEndPoint('CENTER',pin,0,0)
  dot.line:Hide();coroutine.yield()
 end
 self:RevealGroup(pin,group)
 local c=self.context or N.current
 if c and (c.selectedGroupID or self.hover)then self:Restyle()end
end
function V:Restyle()
 local c=self.context or N.current;if not c then return end
 if self.activeDisplay and not self.activeDisplay.valid then return end
 local chosen=c.selectedGroupID;local all=c.emphasis=='all'
 for _,dot in ipairs(self.dots)do
  local id=dot.group and dot.group.id;local bright=all or id==chosen or self.hover and id==self.hover.group.id
  dot.bright=not not bright;dot.fill:SetTexture(art..(bright and 'dot-hot'or 'dot'));dot.fill:SetAlpha(bright and 1 or .55)
  dot.fill:SetSize(bright and 5 or 3,bright and 5 or 3)
  if dot.line then dot.line:SetShown(not bright)end
 end
 for _,pin in ipairs(self.groups)do
  local pinned=pin.group.id==chosen;local hot=pinned or pin==self.hover;local alpha=all and 1 or .32
  if self.hover and not hot then local x,y=pin:GetCenter();local hx,hy=self.hover:GetCenter();if x and hx and ((x-hx)^2+(y-hy)^2)*pin:GetEffectiveScale()^2<110^2 then alpha=.14 end end
  pin.targetAlpha=hot and 1 or alpha;pin:SetAlpha(pin.targetAlpha*(pin.revealAlpha or 1));pin.rim:SetVertexColor(hot and 1 or .65,hot and .86 or .52,hot and .52 or .31)
 end
end
GatherNextMILDotMixin=CreateFromMixins(MapCanvasPinMixin or {})
function GatherNextMILDotMixin:OnLoad()
 self:UseFrameLevelType('PIN_FRAME_LEVEL_AREA_POI');self:SetScalingLimits(1,1,1);self:SetSize(5,5);self:EnableMouse(false)
 self.fill=self:CreateTexture(nil,'ARTWORK');self.fill:SetPoint('CENTER')
end
function GatherNextMILDotMixin:OnAcquired(p)
 self.group=nil;self:SetPosition(p[1],p[2]);self.fill:SetSize(5,5);self.fill:SetTexture(art..'dot-hot');self.fill:SetAlpha(1);self.bright=true;if self.line then self.line:Hide()end
end
function GatherNextMILDotMixin:OnReleased()if self.record then self.record.valid=false;self.record=nil end;self.group=nil;if self.line then self.line:Hide()end end
GatherNextMILGroupMixin=CreateFromMixins(MapCanvasPinMixin or {})
function GatherNextMILGroupMixin:OnLoad()
 self.isSummary=true
 self:UseFrameLevelType('PIN_FRAME_LEVEL_TOPMOST');self:SetScalingLimits(1,1,1);self:SetSize(26,26)
 self.rim=self:CreateTexture(nil,'OVERLAY');self.rim:SetAllPoints();self.rim:SetTexture(art..'rim')
 self.icon=self:CreateTexture(nil,'ARTWORK');self.icon:SetSize(22,22);self.icon:SetPoint('CENTER');self.icon:SetTexture(N.fixture.material.icon)
 self.mask=self:CreateMaskTexture();self.mask:SetTexture(art..'mask','CLAMPTOBLACKADDITIVE','CLAMPTOBLACKADDITIVE');self.mask:SetAllPoints(self.icon);self.icon:AddMaskTexture(self.mask)
 self.count=text(self,'',11);self.count:SetPoint('TOP',self,'BOTTOM',0,-1);self.count:SetTextColor(.98,.91,.69);self.count:SetShadowColor(0,0,0,1);self.count:SetShadowOffset(1,-1)
 if self.SetPassThroughButtons then self:SetPassThroughButtons('RightButton')end
end
function GatherNextMILGroupMixin:OnAcquired(g,p,w,h)
 self.panel=g.panel or V
 self.icon:SetTexture(g.icon or (N.current.request.data or N.fixture).material.icon)
 self.group=g;self.count:SetText(g.count);self:SetPosition(p.x/w,p.y/h);self:EnableMouse(false)
end
function GatherNextMILGroupMixin:OnMouseEnter()
 local v=self.panel;if v then v.hover=self;v:Restyle()end
 if v and v.detail and not v.placing then v.detail(self)end
end
function GatherNextMILGroupMixin:OnMouseLeave()
 local v=self.panel;if v and v.hover==self then v.hover=nil;v:Restyle()end
end
function GatherNextMILGroupMixin:OnClick(button)
 if button~='LeftButton' or not self.group then return end
 local v=self.panel
 if v.context then N.FocusGroup(v.context,self.group.id);v:Restyle()
 else N.SelectGroup(self.group.id)end
end
function GatherNextMILGroupMixin:ShouldMouseButtonBePassthrough(button)return button~='LeftButton'end
function GatherNextMILGroupMixin:OnReleased()
 if self.panel and self.panel.detail then self.panel.detail(nil,self)end
 if self.panel and self.panel.hover==self then self.panel.hover=nil end
 if self.record then self.record.valid=false;self.record=nil end
 self.panel=nil;self.group=nil
end
function N.EnsurePinMixins()
 for _,mix in ipairs({GatherNextMILDotMixin,GatherNextMILGroupMixin})do for key,value in pairs(MapCanvasPinMixin)do if mix[key]==nil then mix[key]=value end end end
end
function N.Attach(map)
 if V.map then return V.map==map end
 if not map or not map.GetCanvas or not MapCanvasDataProviderMixin or not MapCanvasPinMixin then return false end
 N.EnsurePinMixins()
 V.map=map;V.driver=CreateFrame('Frame',nil,map);V:BuildCard()
 local provider=CreateFromMixins(MapCanvasDataProviderMixin);V.provider=provider
 function provider:RefreshAllData()if N.current and not N.opening and map:GetMapID()~=N.current.request.mapID then N.End(false,'zone-changed')end end
 function provider:OnHide()if N.current and not N.ending then N.End(false)end end
 function provider:OnShow()self:RefreshAllData()end
 function provider:RemoveAllData()if N.current then N.End(false)end;V:DropDisplays()end
 function provider:OnCanvasScaleChanged()V:Restyle()end
 function provider:OnCanvasSizeChanged()if N.current then V:PlaceCard();V:Restyle()end end
 map:AddDataProvider(provider);return true
end
