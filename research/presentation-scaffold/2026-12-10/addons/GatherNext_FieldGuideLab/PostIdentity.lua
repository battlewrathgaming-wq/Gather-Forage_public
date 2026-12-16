-- Presentation-only map placeholders and shared identity editor. No saved data.
local _,N=...
local W,L,K,J=N.W,N.L,N.kit,N.journey
local I={pins={},coverage={},canvas=nil};N.postIdentity=I
local function item(id)for _,v in ipairs(J.items)do if v.id==id then return v end end end
local function texture(v)return N.ItemTexture and N.ItemTexture(v) or "Interface\\Icons\\"..(v.icon or "INV_Misc_QuestionMark") end
local function selected(id)for _,v in ipairs(J.selected)do if v.id==id then return v end end end
local function current()return K.posts[K.selected]end
local function bound()return I.record and I.mapKey==K.mapKey and current()==I.record end
local function position(p)
 if N.PostCentre then return N.PostCentre(p)end
 return math.max(0,math.min(1,(p.x or .5)+p.east/10000)),math.max(0,math.min(1,(p.y or .5)-p.north/6000))end
local function tooltip(f,title,body)
 W.Bind(f,"OnEnter","post tooltip",function()
  if GameTooltip then GameTooltip:SetOwner(f,"ANCHOR_LEFT");GameTooltip:SetText(type(title)=="function" and title()or title);GameTooltip:AddLine(type(body)=="function" and body()or body,1,1,1,true);GameTooltip:Show()end
 end)
 W.Bind(f,"OnLeave","post tooltip",function()if GameTooltip then GameTooltip:Hide()end end)
end
-- Synthetic source positions on a fixed 10000 x 6000 fixture plane; not native
-- world distances. Coverage is passive; it never changes material selection.
function N.PostFixtureCoverage(p)
 if N.PostCoverage then local c=N.PostCoverage(p);return c.ids end
 local covered,seen={},{};local x,y=position(p)
 for i=1,12 do
  local sx=.18+((i-1)%4)*.19;local sy=.25+math.floor((i-1)/4)*.23
  for j,id in ipairs({2770,2318,2589})do
   local dx=(sx+(j-1)*.035-x)*10000;local dy=(sy-y)*6000
   if selected(id)and not seen[id]and dx*dx+dy*dy<=p.radius*p.radius then covered[#covered+1]=id;seen[id]=true end
  end
 end
 return covered
end
local function hasChanges()
 return bound()and I.name and I.note and
  (I.name:GetText():match("^%s*(.-)%s*$")~=I.record.name or I.note:GetText()~=(I.record.note or ""))or false
end
local function updateActions()
 if not I.save then return end
 I.dirty=hasChanges()
 I.save:SetEnabled(I.dirty);I.save:SetAlpha(I.dirty and 1 or .45)
 I.cancel.label:SetText(I.dirty and L.PI_CANCEL or L.PI_CLOSE)
end
local function edited()
 if I.validation then I.validation:SetText("")end
 updateActions()
end
function N.ClosePostIdentity()
 if N.FinishPostDrag then N.FinishPostDrag(false)end
 I.record=nil;I.mapKey=nil;I.dirty=false
 if I.panel then I.name:ClearFocus();I.note:ClearFocus();I.panel:Hide();I.assembly:Hide()end
 if GameTooltip then GameTooltip:Hide()end
end
local function rail(parent,x,y,ids,pool)
 for _,f in ipairs(pool)do f:Hide()end
 for i,id in ipairs(ids)do
  if i>7 then break end
  local v=item(id)
  if v then
   local f=pool[i]
   if not f then
    f=W.Frame("Frame",parent,x+(i-1)*43,y,36,36)
    pool[i]=f;f:EnableMouse(true);f.icon=W.Icon(f,4,4,nil,28)
    tooltip(f,function()local it=item(f.materialID);return it and it.name or ""end,function()
     if N.CoverageDetail and I.record then return N.CoverageDetail(I.record,f.materialID) end
     return L.PI_COVERAGE_HELP
    end)
   end
   f.materialID=id;f.icon:SetTexture(texture(v));f:Show()
  end
 end
end
local function updateContent()
 if not bound()then return end
 local p=I.record;local ids=N.PostFixtureCoverage(p)
 I.context:SetText(N.kitZone:GetText().."  /  "..(p.awake and L.K_AWAKE or L.K_ASLEEP))
 I.radius:SetText(string.format(L.K_YARDS,p.radius))
 I.minus:SetEnabled(p.radius>50);I.plus:SetEnabled(p.radius<2500)
 I.state.label:SetText(p.awake and L.K_AWAKE or L.K_ASLEEP)
 I.stateIcon:SetTexture("Interface\\AddOns\\GatherNext_FieldGuideLab\\"..(p.awake and "Sun.tga"or "Moon.tga"))
 rail(I.panel,18,280,ids,I.coverage);I.coverageEmpty:SetShown(#ids==0)
end
local function finite(n)return type(n)=="number"and n==n and math.abs(n)<math.huge end
local function cursor()
 local map=WorldMapFrame;local c=I.canvas
 if not map or not map:IsShown()or not c or not GetCursorPosition then return end
 local left,top,w,h,scale=c:GetLeft(),c:GetTop(),c:GetWidth(),c:GetHeight(),c:GetEffectiveScale()
 local x,y=GetCursorPosition()
 if not finite(left)or not finite(top)or not finite(w)or not finite(h)or not finite(scale)or
  w<=0 or h<=0 or scale<=0 or not finite(x)or not finite(y)then return end
 -- Unlike the native placement helper, leave the cursor unclamped: the grab
 -- bar can be outside the canvas. Clamp the post after applying its offset.
 return (x/scale-left)/w,(top-y/scale)/h
end
function N.FinishPostDrag(commit)
 local d=I.drag;if not d then return end
 I.drag=nil;I.grab:SetScript("OnUpdate",nil);I.grab:EnableKeyboard(false);I.grab:SetPropagateKeyboardInput(true)
 I.grab.label:SetText(L.PI_GRAB)
 local p=d.record
 if not commit then p.x=d.x;p.y=d.y;p.east=d.east;p.north=d.north
 elseif p.x~=d.x or p.y~=d.y or p.east~=d.east or p.north~=d.north then K.dirty=true;K.notice=nil end
 N.RefreshKit()
end
function N.UpdatePostDrag()
 local d=I.drag;if not d then return end
 local map=WorldMapFrame;local c=I.canvas
 if not bound()or not N.mapActive or not map:IsShown()or map:GetMapID()~=d.mapKey or not c or
  c:GetWidth()~=d.width or c:GetHeight()~=d.height or c:GetEffectiveScale()~=d.scale or
  c:GetLeft()~=d.left or c:GetTop()~=d.top then N.FinishPostDrag(false);return end
 local x,y=cursor();if not x then N.FinishPostDrag(false);return end
 x=math.max(0,math.min(1,d.px+x-d.cx));y=math.max(0,math.min(1,d.py+y-d.cy))
 local px,py=position(d.record)
 if math.abs(x-px)>.000001 or math.abs(y-py)>.000001 then
  d.record.x=x;d.record.y=y;d.record.east=0;d.record.north=0
  N.RefreshPostPlaceholders()
 end
end
function N.BeginPostDrag()
 if not bound()or I.drag or not I.canvas then return false end
 local x,y=cursor();if not x then return false end
 local p=I.record;local px,py=position(p);local c=I.canvas
 I.drag={record=p,mapKey=K.mapKey,x=p.x,y=p.y,east=p.east,north=p.north,px=px,py=py,cx=x,cy=y,
  width=c:GetWidth(),height=c:GetHeight(),scale=c:GetEffectiveScale(),left=c:GetLeft(),top=c:GetTop()}
 I.name:ClearFocus();I.note:ClearFocus();if GameTooltip then GameTooltip:Hide()end
 I.grab.label:SetText(L.PI_DRAGGING);I.grab:EnableKeyboard(true);I.grab:SetPropagateKeyboardInput(true)
 local elapsed=0
 -- No idle polling. Only the held grab bar runs this bounded 30 Hz callback.
 I.grab:SetScript("OnUpdate",function(_,dt)
  local ok=N.Safe("post grab movement",function()
   if not IsMouseButtonDown("LeftButton")then N.UpdatePostDrag();N.FinishPostDrag(true);return end
   elapsed=elapsed+dt;if elapsed<1/30 then return end;elapsed=0;N.UpdatePostDrag()
  end)
  if not ok then N.FinishPostDrag(false)end
 end)
 return true
end
function N.SavePostIdentity()
 if not bound()then N.ClosePostIdentity();return false end
 if not hasChanges()then return false end
 local name=I.name:GetText():match("^%s*(.-)%s*$");local note=I.note:GetText()
 local function length(s)local _,n=s:gsub("[^\128-\191]","");return n end
 if name=="" or name:find("[\r\n]")or length(name)>64 or length(note)>320 then I.validation:SetText(L.PI_VALIDATION);return false end
 I.record.name=name;I.record.note=note
 N.ClosePostIdentity();N.RefreshKit();return true
end
local function buildPanel()
 if I.panel then return end
 local a=W.Frame("Frame",UIParent,0,0,350,450);I.assembly=a
 a:SetFrameStrata("DIALOG");a:SetFrameLevel(N.controller:GetFrameLevel()+30);a:SetClampedToScreen(true)
 local mini=W.Panel(a,0,0,268,60,"leather");I.mini=mini;mini:EnableMouse(true)
 I.minus=W.Button(mini,"-",6,5,28,function()if bound()then N.SetKitRadius(I.record.radius-25)end end,"paper",26)
 I.radius=W.Text(mini,"",36,5,74,26,14,"cream","CENTER")
 I.plus=W.Button(mini,"+",112,5,28,function()if bound()then N.SetKitRadius(I.record.radius+25)end end,"paper",26)
 I.state=W.Button(mini,"",146,5,116,function()if bound()then N.ToggleKitState()end end,"leather",26)
 I.stateIcon=W.Icon(I.state,5,3,nil,20);I.state.label:ClearAllPoints();I.state.label:SetPoint("LEFT",I.state,"LEFT",28,0);I.state.label:SetSize(82,22);I.state.label:SetFont("Fonts\\FRIZQT__.TTF",13,"")
 tooltip(I.minus,L.PI_RADIUS_LESS,L.PI_RADIUS_HELP);tooltip(I.plus,L.PI_RADIUS_MORE,L.PI_RADIUS_HELP)
 tooltip(I.state,function()return I.record and I.record.awake and L.K_ASLEEP_ACTION or L.K_AWAKE_ACTION end,L.K_STATE_HELP)
 local grab=W.Button(mini,L.PI_GRAB,6,33,256,function()end,"paper",23);I.grab=grab
 grab.label:SetFont("Fonts\\FRIZQT__.TTF",12,"");W.Text(grab,"::",7,1,18,21,13,"muted")
 tooltip(grab,L.PI_GRAB,L.PI_GRAB_HELP)
 W.Bind(grab,"OnMouseDown","start post grab",function(_,button)if button=="LeftButton"then N.BeginPostDrag()end end)
 W.Bind(grab,"OnMouseUp","finish post grab",function(_,button)if button=="LeftButton"then N.UpdatePostDrag();N.FinishPostDrag(true)end end)
 W.Bind(grab,"OnKeyDown","cancel post grab",function(self,key)
  self:SetPropagateKeyboardInput(key~="ESCAPE")
  if key=="ESCAPE"then N.FinishPostDrag(false);self:SetPropagateKeyboardInput(false)end
 end)
 grab:EnableKeyboard(false)
 W.Bind(a,"OnHide","hide post assembly",function()N.FinishPostDrag(false)end)
 local f=W.Panel(a,0,66,350,384,"paper","GatherNextFieldGuideLabPostIdentity");I.panel=f
 f:EnableMouse(true)
 local header=W.Panel(f,5,5,340,38,"leather");I.header=header
 I.title=W.Text(header,L.PI_TITLE,12,5,140,28,18,"cream");I.title:SetWordWrap(false)
 -- Separate title and action groups with 26 px of clear space.
 I.save=W.Button(header,L.PI_SAVE,178,5,70,N.SavePostIdentity,"leather",28)
 I.cancel=W.Button(header,L.PI_CLOSE,256,5,74,N.ClosePostIdentity,"leather",28)
 for _,button in ipairs({I.save,I.cancel})do
  button.label:SetFont("Fonts\\FRIZQT__.TTF",13,"");button.label:SetWordWrap(false)
 end
 I.context=W.Text(f,"",18,48,314,24,13,"muted");I.context:SetWordWrap(false)
 W.Text(f,L.PI_NAME,18,76,314,20,13)
 I.name=W.Edit(f,"",18,98,314);I.name:SetMaxLetters(64);I.name:SetJustifyH("LEFT")
 W.Bind(I.name,"OnTextChanged","post name changed",edited)
 W.Text(f,L.PI_NOTE,18,138,314,20,13)
 local noteBox=W.Panel(f,18,160,314,64,"paper")
 local scroll=W.Frame("ScrollFrame",noteBox,5,5,277,54);I.noteScroll=scroll;scroll.offset=0
 local edit=W.Frame("EditBox",scroll,0,0,277,54);I.note=edit
 edit:SetMultiLine(true);edit:SetMaxLetters(320);edit:SetAutoFocus(false);edit:SetFont("Fonts\\FRIZQT__.TTF",13,"");edit:SetTextColor(unpack(W.C.ink));edit:SetTextInsets(5,5,4,4);edit:SetJustifyH("LEFT");edit:SetJustifyV("TOP");scroll:SetScrollChild(edit)
 local measure=W.Text(f,"",0,0,267,0,13);measure:Hide()
 local function scrollTo(y)
  scroll.offset=math.max(0,math.min(math.max(0,edit:GetHeight()-54),y));scroll:SetVerticalScroll(scroll.offset)
 end
 W.Bind(edit,"OnTextChanged","post note fit",function()
  measure:SetText(edit:GetText());edit:SetHeight(math.max(54,measure:GetStringHeight()+8));scrollTo(scroll.offset);edited()
 end)
 W.Bind(edit,"OnCursorChanged","post note cursor",function(_,x,y,w,h)
  local top=-y
  if top<scroll.offset then scrollTo(top)elseif top+h>scroll.offset+54 then scrollTo(top+h-54)end
 end)
 scroll:EnableMouseWheel(true);W.Bind(scroll,"OnMouseWheel","post note scroll",function(_,delta)scrollTo(scroll.offset-delta*24)end)
 W.Button(noteBox,"^",286,4,24,function()scrollTo(scroll.offset-24)end,"paper",25)
 W.Button(noteBox,"v",286,34,24,function()scrollTo(scroll.offset+24)end,"paper",25)
 W.Bind(I.name,"OnEnterPressed","save post name",N.SavePostIdentity)
 W.Bind(I.note,"OnEnterPressed","post note newline",function()end)
 W.Bind(I.name,"OnEscapePressed","cancel post identity",N.ClosePostIdentity)
 W.Bind(I.note,"OnEscapePressed","cancel post identity",N.ClosePostIdentity)
 W.Rule(f,18,238,314);W.Text(f,L.PI_COVERAGE,18,244,314,28,17)
 I.coverageEmpty=W.Text(f,L.PI_EMPTY_COVERAGE,18,280,314,36,13,"muted")
 W.Text(f,L.PI_COVERAGE_HELP,18,318,314,34,11,"muted")
 I.validation=W.Text(f,"",18,348,314,28,11,"muted")
 f:Hide()
end
local function anchorPanel()
 if not bound()then return end
 local pin=I.pins[K.selected]
 I.assembly:ClearAllPoints()
 if pin and pin:IsShown()then
  local x=position(I.record)
  if not I.drag then
   I.anchorLeft=x>.55
   local top=pin:GetTop()
   local screenTop=top and top*pin:GetEffectiveScale()/UIParent:GetEffectiveScale()
   local height=450*I.assembly:GetEffectiveScale()/UIParent:GetEffectiveScale()
   I.anchorAbove=screenTop and screenTop<height+8 or false
  end
  local left=I.anchorLeft
  local miniY=I.anchorAbove and 390 or 0
  -- Reserve the marker's 24 px column plus 12 px air. The strip starts
  -- beside it; identity occupies the next row, never the marker's row.
  I.assembly:SetPoint(left and "TOPRIGHT"or "TOPLEFT",pin,left and "TOPRIGHT"or "TOPLEFT",0,miniY)
  I.mini:ClearAllPoints();I.mini:SetPoint(left and "TOPRIGHT"or "TOPLEFT",I.assembly,left and "TOPRIGHT"or "TOPLEFT",left and -36 or 36,-miniY)
  I.panel:ClearAllPoints();I.panel:SetPoint("TOPLEFT",I.assembly,"TOPLEFT",0,I.anchorAbove and 0 or -66)
 else I.assembly:SetPoint("RIGHT",N.controller,"LEFT",-12,0)end
end
function N.TogglePostIdentity(index)
 if bound()and I.panel and I.panel:IsShown()and K.posts[index]==I.record then
  N.ClosePostIdentity();return
 end
 N.OpenPostIdentity(index)
end
function N.OpenPostIdentity(index)
 if not N.mapActive or not K.posts[index or K.selected]then return false end
 if index and index~=K.selected then N.SelectKitPost(index)end
 N.ClosePostIdentity();buildPanel()
 I.record=current();I.mapKey=K.mapKey;K.armed=nil;N.kitPicker:Hide();N.kitDisclosure:Hide();N.kitPlacement:Hide()
 I.name:SetText(I.record.name);I.name:SetCursorPosition(0);I.note:SetText(I.record.note or "");I.note:SetCursorPosition(0);I.noteScroll.offset=0;I.noteScroll:SetVerticalScroll(0);I.validation:SetText("")
 I.assembly:SetScale(math.min(1,(UIParent:GetHeight()-40)/450))
 updateContent();updateActions();anchorPanel();I.panel:Show();I.assembly:Show();return true
end
local function hoverPin(pin)
 local p=K.posts[pin.index];if not p or not GameTooltip then return end
 GameTooltip:SetOwner(pin,"ANCHOR_RIGHT");GameTooltip:SetText(p.name)
 GameTooltip:AddLine(p.awake and L.K_INCLUDED or L.K_SAVED,1,1,1,true)
 local ids=N.PostFixtureCoverage(p)
 GameTooltip:AddLine(L.PI_COVERAGE,1,1,1)
 if #ids==0 then GameTooltip:AddLine(L.PI_EMPTY_COVERAGE,1,1,1,true)end
 for _,id in ipairs(ids)do local v=item(id);GameTooltip:AddLine("|T"..texture(v)..":16|t "..v.name..(N.CoverageDetail and ("  "..N.CoverageDetail(p,id,true)) or ""),1,1,1)end
 GameTooltip:AddLine(L.PI_FIXTURE,.75,.75,.75,true)
 GameTooltip:AddLine(bound()and I.panel:IsShown()and I.record==p and L.PI_HOVER_CLOSE or L.PI_HOVER,1,1,1,true);GameTooltip:Show()
end
local function refreshMarkers()
 for _,pin in ipairs(I.pins)do pin:Hide()end
 if I.record and not bound()then N.ClosePostIdentity()end
 local map=WorldMapFrame;local scroll=map and map.ScrollContainer
 local canvas=map and map.GetCanvas and map:GetCanvas()or scroll and scroll.GetCanvas and scroll:GetCanvas()
 I.canvas=nil;I.overlayLevel=nil
 if N.mapActive and map and map:IsShown()and canvas then
  I.canvas=canvas
  if not canvas.gnIdentitySizeHook and canvas.HookScript then
    canvas.gnIdentitySizeHook=true
    local function geometryChanged()
     if N.mapActive and I.canvas==canvas and (I.width~=canvas:GetWidth()or I.height~=canvas:GetHeight()or I.scale~=canvas:GetEffectiveScale())then N.Safe("post canvas geometry",N.RefreshPostPlaceholders)end
    end
    canvas:HookScript("OnSizeChanged",geometryChanged)
    if hooksecurefunc then hooksecurefunc(canvas,"SetScale",geometryChanged)end
  end
  local w,h=canvas:GetWidth(),canvas:GetHeight()
  local canvasScale=canvas:GetEffectiveScale()
  I.width=w;I.height=h;I.scale=canvasScale
  if w and h and w>0 and h>0 and w<math.huge and h<math.huge and canvasScale and canvasScale>0 then
   local scale=UIParent:GetEffectiveScale()/canvasScale
   local manager=map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
   -- Use the same native band as Planner. The tiles and other pins can
   -- sit above a direct child of the canvas, even when IsVisible is true.
   local top=manager and manager.GetValidFrameLevel and manager:GetValidFrameLevel("PIN_FRAME_LEVEL_TOPMOST")
   I.overlayLevel=math.max(top or 0,canvas:GetFrameLevel())+1
   for index,p in ipairs(K.posts)do
    local pin=I.pins[index]
    if not pin then
     pin=W.Button(canvas,"",0,0,24,function()N.TogglePostIdentity(index)end,"paper",24);I.pins[index]=pin
     -- Markers may straddle a map edge. Their bounds are clipped by native canvas.
     N.geometry[#N.geometry].parent=UIParent
     pin.label:SetFont("Fonts\\FRIZQT__.TTF",11,"")
     W.Bind(pin,"OnEnter","post coverage hover",function()hoverPin(pin)end)
     W.Bind(pin,"OnLeave","post coverage hover",function()if GameTooltip then GameTooltip:Hide()end end)
    elseif pin:GetParent()~=canvas then pin:SetParent(canvas)end
    pin.index=index;pin.label:SetText(tostring(p.id));W.Select(pin,index==K.selected);pin:SetAlpha(p.awake and 1 or .6)
    -- Match native ApplyPinPosition's division by pin scale. Only our frame
    -- changes; never set scale, anchors or parenting on Blizzard's map.
    pin:SetScale(scale);pin:SetFrameLevel(I.overlayLevel+1)
    local x,y=position(p);pin:ClearAllPoints();pin:SetPoint("CENTER",canvas,"TOPLEFT",x*w/scale,-y*h/scale);pin:Show()
   end
  end
 end
 if I.record then updateContent();anchorPanel()end
end
function N.RefreshPostPlaceholders()
 if I.refreshing then return end
 I.refreshing=true
 local ok,err=pcall(refreshMarkers)
 I.refreshing=false
 if not ok then error(err,0)end
 if N.UpdateTargetPins then N.UpdateTargetPins()end
end
-- Opening the native map can finish layout after SetMapID. Reconcile
-- once on the next frame, with a bounded wait for a usable canvas.
local settle=CreateFrame("Frame")
local begin=N.BeginKit
function N.BeginKit(planning)
 begin(planning)
 local remaining=.75
 settle:SetScript("OnUpdate",function(self,dt)
  remaining=remaining-dt
  if not N.mapActive or remaining<=0 then self:SetScript("OnUpdate",nil)end
  if not N.mapActive then return end
  if not N.Safe("post canvas layout",N.RefreshPostPlaceholders)or I.overlayLevel then self:SetScript("OnUpdate",nil)end
 end)
end
local build=N.BuildMapControls
function N.BuildMapControls()
 build()
 if N.kitDetails then return end
 N.kitSelected:SetWidth(204)
 N.kitDetails=W.Button(N.kitOverview,L.PI_DETAILS,232,100,110,function()N.OpenPostIdentity()end,"paper",24)
 N.kitDetails.label:SetFont("Fonts\\FRIZQT__.TTF",12,"")
end
local refresh=N.RefreshKit
function N.RefreshKit()
 refresh()
 if N.kitDetails then N.kitDetails:SetEnabled(current()~=nil)end
 N.RefreshPostPlaceholders()
end
local arm=N.ArmKit
function N.ArmKit(action)N.ClosePostIdentity();arm(action)end
local finish=N.EndMap
function N.EndMap()
 settle:SetScript("OnUpdate",nil)
 if N.CloseTargetPreview then N.CloseTargetPreview()end
 N.ClosePostIdentity();finish();for _,pin in ipairs(I.pins)do pin:Hide()end
end
