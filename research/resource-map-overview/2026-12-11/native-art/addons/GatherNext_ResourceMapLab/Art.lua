local _,N=...
local A={styled=true,path='Interface\\AddOns\\GatherNext_ResourceMapLab\\Art\\',regions=0,scans=0,writes=0};N.Art=A
local REST,NEAR,CLEAR=.62,80,32
local QUIET,FOCUS_INNER,FOCUS_OUTER=.14,96,128
-- One local inspection anchor. Pixel distances keep the quiet patch stable at UI scales.
function A.FocusAnchor()
 local R,S=N.renderer,N.overview
 local pin=R.hover or (R.focusAnchor and R.reveal==R.focusAnchor.resource.id and R.focusAnchor)
 if not pin or not pin.record or not pin.record.shown then return end
 local untilTime=S.hidden[tostring(S.mapID)..'/'..pin.group.cell]
 if untilTime and untilTime>GetTime()then return end
 local x,y=pin:GetCenter();if not x or not y then return end
 local scale=pin:GetEffectiveScale();return pin,x*scale,y*scale
end
function A.Target(pin,x,y,anchor,ax,ay)
 local R=N.renderer;local target=REST
 local px,py=pin:GetCenter()
 if px and py then local scale=pin:GetEffectiveScale();px,py=px*scale,py*scale end
 if R.hover==pin or R.reveal==pin.resource.id then target=1
 elseif x and px then
  local distance=((px-x)^2+(py-y)^2)^.5
  local t=math.max(0,math.min(1,(NEAR-distance)/(NEAR-CLEAR)))
  target=REST+(1-REST)*t*t*(3-2*t)
 end
 if anchor and anchor~=pin and px then
  local distance=((px-ax)^2+(py-ay)^2)^.5
  local t=math.max(0,math.min(1,(FOCUS_OUTER-distance)/(FOCUS_OUTER-FOCUS_INNER)))
  target=target+(QUIET-target)*t*t*(3-2*t)
 end
 return target
end
local function texture(owner,layer,file)
 local t=owner:CreateTexture(nil,layer);t:SetTexture(A.path..file);A.regions=A.regions+1;return t
end
function A.Decorate(owner,icon)
 if not owner.artRim then
  owner.artRim=texture(owner,'OVERLAY','rim');owner.artRim:SetSize(icon:GetWidth()+4,icon:GetHeight()+4);owner.artRim:SetPoint('CENTER',icon,'CENTER')
  owner.artMask=owner:CreateMaskTexture();A.regions=A.regions+1;owner.artMask:SetTexture(A.path..'mask','CLAMPTOBLACKADDITIVE','CLAMPTOBLACKADDITIVE');owner.artMask:SetAllPoints(icon)
 end
 owner.artRim:SetShown(A.styled)
 if A.styled and not owner.masked then icon:AddMaskTexture(owner.artMask);owner.masked=true
 elseif not A.styled and owner.masked then icon:RemoveMaskTexture(owner.artMask);owner.masked=nil end
 icon:SetTexCoord(A.styled and 0 or .08,A.styled and 1 or .92,A.styled and 0 or .08,A.styled and 1 or .92)
end
function A.Alpha(pin,gone)
 local target=gone and 0 or pin.record.alpha*(A.styled and (pin.clarity or REST)or 1)
 if pin.artAlpha~=target then pin:SetAlpha(target);pin.artAlpha=target;A.writes=A.writes+1 end
end
function A.Point(dot,bright)
 dot.fill:SetTexture(A.path..(bright and 'dot-hot' or 'dot'))
 dot.fill:SetAlpha(bright and 1 or .55);dot.fill:SetSize(bright and 5 or 3,bright and 5 or 3)
end
function A.Stats()
 return {scans=A.scans,alphaWrites=A.writes,extraRegions=A.regions,textureBytes=20570,style=A.styled and 'styled' or 'classic'}
end
function A.BeginProbe()
 if A.probe then return end
 if not N.renderer:IsVisible() or N.renderer:VisibleFrames()==0 then print(N.L.ART_PROBE_NEEDS_MAP);return end
 A.probe={style=A.styled and 'styled' or 'classic',environment=N.environment or 'unverified',start=GetTime(),mapID=N.overview.mapID,frames=0,totalFrameMS=0,maxFrameMS=0,over33=0,over50=0,proximityCalls=0,proximityMS=0,maxProximityMS=0,frameWindow={},scans=A.scans,writes=A.writes}
 A.Wake();print(N.L.ART_PROBE_START)
end
function A.FinishProbe(status)
 local p=A.probe;if not p then return end;A.probe=nil
 p.status=status;p.elapsed=GetTime()-p.start;p.start=nil;p.scans=A.scans-p.scans;p.alphaWrites=A.writes-p.writes;p.writes=nil
 p.meanFrameMS=p.frames>0 and p.totalFrameMS/p.frames or 0
 table.sort(p.frameWindow);p.recentP95FrameMS=p.frameWindow[math.ceil(#p.frameWindow*.95)];p.frameWindow=nil
 p.version='0.5.2';p.extraRegions=A.regions;p.textureBytes=20570;p.viewport={UIParent:GetWidth(),UIParent:GetHeight()};p.uiScale=UIParent:GetEffectiveScale()
 p.visiblePins=N.renderer:VisibleFrames();p.summaryCount=#N.renderer.summaries
 local d=GatherNextResourceMapLabDB
 if type(d)~='table' then d={schema=1,runs={}};GatherNextResourceMapLabDB=d end
 d.visualProbes=d.visualProbes or {};if #d.visualProbes>=10 then table.remove(d.visualProbes,1)end;d.visualProbes[#d.visualProbes+1]=p
 print(N.L.ART_PROBE_DONE:format(p.style,p.meanFrameMS,p.maxFrameMS,p.maxProximityMS))
end
function A.Pulse(elapsed)
 local R,S=N.renderer,N.overview
 if A.probe then local p=A.probe;local ms=elapsed*1000;p.frames=p.frames+1;p.totalFrameMS=p.totalFrameMS+ms;p.maxFrameMS=math.max(p.maxFrameMS,ms);if ms>33.333 then p.over33=p.over33+1 end;if ms>50 then p.over50=p.over50+1 end;p.frameWindow[(p.frames-1)%256+1]=ms;if GetTime()-p.start>=10 then A.FinishProbe('completed')end end
 if not A.styled then if not A.probe then A.driver:SetScript('OnUpdate',nil)end;return end
 A.elapsed=(A.elapsed or 0)+elapsed;if A.elapsed<.05 then return end;A.elapsed=0
 local started=debugprofilestop()
 local x,y=GetCursorPosition();local over=R.map.ScrollContainer:IsMouseOver()
 if not over then x,y=nil,nil end
 local anchor,ax,ay=A.FocusAnchor()
 if not A.cursor or x~=A.lastX or y~=A.lastY or A.dirty then if not A.cursor or A.cursor>#R.summaries then A.cursor=1 end;A.lastX,A.lastY=x,y;A.dirty=nil end
 local count=0
 while A.cursor and A.cursor<=#R.summaries and count<64 do
  local pin=R.summaries[A.cursor];A.cursor=A.cursor+1;count=count+1
  if pin.record and pin.record.shown then
   local target=A.Target(pin,x,y,anchor,ax,ay)
   local previous=pin.clarity or REST;local nextAlpha=S.reduced and target or previous+(target-previous)*.55
   if math.abs(nextAlpha-target)<.008 then nextAlpha=target else A.changing=true end
   pin.clarity=nextAlpha
   local untilTime=S.hidden[tostring(S.mapID)..'/'..pin.group.cell]
   A.Alpha(pin,untilTime and untilTime>GetTime())
  end
  if debugprofilestop()-started>=.75 then break end
 end
 A.scans=A.scans+count
 if A.cursor and A.cursor>#R.summaries then
  -- Keep a completed cursor sentinel so a stationary pointer does not restart scans.
  if A.changing then A.cursor=1;A.changing=nil end
 end
 if A.probe then local p=A.probe;local ms=debugprofilestop()-started;p.proximityCalls=p.proximityCalls+1;p.proximityMS=p.proximityMS+ms;p.maxProximityMS=math.max(p.maxProximityMS,ms)end
end
function A.Sleep()
 if A.driver then A.driver:SetScript('OnUpdate',nil)end
 A.cursor=nil;A.lastX=nil;A.lastY=nil;A.elapsed=0;A.changing=nil
 A.FinishProbe('interrupted')
end
function A.Wake()
 local R,S=N.renderer,N.overview
 if not R.map or not R:IsVisible() or not S.visible or next(S.suppressed) or R:VisibleFrames()==0 then A.Sleep();return end
 if not A.styled and not A.probe then A.Sleep();return end
 if not A.driver then A.driver=CreateFrame('Frame',nil,R.map)end
 A.dirty=true;A.driver:SetScript('OnUpdate',function(_,elapsed)A.Pulse(elapsed)end)
end
function A.SetStyle(styled)
 A.FinishProbe('interrupted')
 A.styled=styled;local R=N.renderer
 for _,dot in ipairs(R.dots)do if dot.trail then dot.trail:SetColorTexture(styled and .25 or .34,styled and .30 or .48,styled and .19 or .22,.14)end end
 for _,pin in ipairs(R.summaries)do A.Decorate(pin,pin.icon);pin.clarity=REST end
 if R.portal then R.portal.icon:SetTexture(styled and A.path..'sprig' or 'Interface\\Icons\\INV_Misc_Herb_10');A.Decorate(R.portal,R.portal.icon)end
 R:Restyle();if R.drawer and R.drawer:IsShown()then R:Drawer()end;A.Wake()
end
