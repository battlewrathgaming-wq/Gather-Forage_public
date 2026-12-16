local _, N = ...
local W = {}; N.W = W
local unpack = unpack or table.unpack
W.C = {paper={.91,.83,.65,1}, inset={.84,.74,.54,1}, ink={.19,.12,.065,1}, muted={.38,.29,.17,1},
 leather={.13,.08,.045,1}, gold={.9,.69,.30,1}, edge={.52,.36,.17,1}, cream={1,.91,.70,1}, selected={.96,.77,.36,1}}
N.frames = {}; N.geometry = {}; N.errors = {}
function N.Safe(label, fn, ...)
 local args,n={...},select("#",...)
 local ok,err=xpcall(function() fn(unpack(args,1,n)) end,function(e) return tostring(e).."\n"..(debugstack and debugstack(2,8,5) or "") end)
 if not ok then
  N.errors[#N.errors+1]={context=label,message=err}; if #N.errors>40 then table.remove(N.errors,1) end
  if geterrorhandler then geterrorhandler()("FieldGuideLab / "..label..": "..err) end
 end
 return ok,err
end
function W.Bind(o,event,label,fn) o:SetScript(event,function(...) N.Safe(label,fn,...) end) end
function W.Frame(kind,parent,x,y,w,h,name)
 local f=CreateFrame(kind or "Frame",name,parent,"BackdropTemplate")
 f:SetSize(w,h); f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
 N.frames[#N.frames+1]=f
 return f
end
function W.Track(f,parent) N.geometry[#N.geometry+1]={f=f,parent=parent}; return f end
function W.Skin(f,role,texture)
 f:SetBackdrop({bgFile=texture or (role=="leather" and "Interface\\DialogFrame\\UI-DialogBox-Background" or "Interface\\Buttons\\WHITE8X8"),edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12,
  insets={left=3,right=3,top=3,bottom=3}})
 f:SetBackdropColor(unpack(W.C[role or "paper"])); f:SetBackdropBorderColor(unpack(W.C.edge))
 if not f.fill then
  f.fill=f:CreateTexture(nil,"BORDER",nil,0);f.fill:SetPoint("TOPLEFT",f,"TOPLEFT",4,-4);f.fill:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-4,4)
 end
 f.fill:SetColorTexture(unpack(W.C[role or "paper"]))
end
function W.Panel(p,x,y,w,h,role,name)
 local f=W.Frame("Frame",p,x,y,w,h,name); W.Skin(f,role)
 if role=="paper" then
  local paper=f:CreateTexture(nil,"BORDER",nil,1);paper:SetPoint("TOPLEFT",f,"TOPLEFT",5,-5);paper:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-5,5)
  paper:SetTexture("Interface\\QuestFrame\\QuestBG");paper:SetTexCoord(0,.586,0,.65);paper:SetAlpha(.16)
 end
 return W.Track(f,p)
end
function W.Text(p,s,x,y,w,h,size,role,align)
 local t=p:CreateFontString(nil,"OVERLAY");t:SetFont("Fonts\\FRIZQT__.TTF",size or 16,"")
 t:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);t:SetSize(w,h or 26);t:SetJustifyH(align or "LEFT");t:SetJustifyV("MIDDLE")
 t:SetTextColor(unpack(W.C[role or "ink"]));t:SetText(s or "");return t
end
function W.Rule(p,x,y,w)
 local t=p:CreateTexture(nil,"BORDER");t:SetColorTexture(.48,.32,.13,.48);t:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);t:SetSize(w,1);return t
end
function W.Icon(p,x,y,path,size)
 local t=p:CreateTexture(nil,"ARTWORK");t:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);t:SetSize(size or 28,size or 28)
 t:SetTexture("Interface\\Icons\\"..(path or "INV_Misc_QuestionMark"));t:SetTexCoord(.07,.93,.07,.93);return t
end
function W.Select(b,yes)
 b.selected=yes; b:SetBackdropColor(unpack(W.C[yes and "selected" or (b.role or "leather")]))
 b.fill:SetColorTexture(unpack(W.C[yes and "selected" or (b.role or "leather")]))
 b:SetBackdropBorderColor(unpack(W.C[yes and "gold" or "edge"]))
 if b.row and not yes then b:SetBackdropBorderColor(0,0,0,0)end
 if b.label then b.label:SetTextColor(unpack(W.C[yes and "ink" or (b.role=="paper" and "ink" or "cream")])) end
end
function W.Button(p,s,x,y,w,fn,role,h)
 local b=W.Frame("Button",p,x,y,w,h or 32);b.role=role or "leather";W.Skin(b,b.role)
 local inset=w<40 and 1 or 8
 b.label=W.Text(b,s,inset,2,w-inset*2,(h or 32)-4,15,b.role=="paper" and "ink" or "cream","CENTER")
 b:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2","ADD")
 W.Bind(b,"OnClick",s,fn or function()N.Feedback(N.L.NO_WRITE)end)
 return W.Track(b,p)
end
function W.Edit(p,s,x,y,w)
 local e=W.Frame("EditBox",p,x,y,w,34);W.Skin(e,"paper");e:SetFont("Fonts\\FRIZQT__.TTF",17,"")
 e:SetTextColor(unpack(W.C.ink));e:SetTextInsets(12,12,0,0);e:SetAutoFocus(false);e:SetText(s)
 W.Bind(e,"OnEnterPressed","example input",function(self)self:ClearFocus();N.Feedback(N.L.NO_WRITE)end)
 W.Bind(e,"OnEscapePressed","input escape",function(self)self:ClearFocus()end)
 return W.Track(e,p)
end
function W.IconButton(p,label,icon,x,y,fn)
 local b=W.Button(p,label,x,y,36,fn,"paper",36);b.label:Hide()
 b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","BLEND")
 b:GetHighlightTexture():SetVertexColor(.25,.17,.07,.20)
 b.icon=W.Icon(b,6,6,icon,24)
 return b
end
function W.Scroll(p,x,y,w,h,total,visible,draw)
 -- Fixed reusable row pool: scroll changes fixture labels, not frame allocation.
 local f=W.Frame("Frame",p,x,y,w,h);W.Track(f,p); f.offset=0; f.total=total;f.visible=visible;f:EnableMouseWheel(true)
 local rail=W.Panel(f,w-18,0,18,h,"inset"); f.rail=rail
 -- The visible thumb IS the native slider thumb. No detached decoration or
 -- invisible second thumb: the client owns both its position and pointer input.
 local slider=CreateFrame("Slider",nil,rail);f.slider=slider
 slider:SetOrientation("VERTICAL");slider:SetValueStep(1)
 f.thumb=slider:CreateTexture(nil,"ARTWORK");f.thumb:SetColorTexture(.55,.36,.12,1)
 slider:SetThumbTexture(f.thumb)
 slider:EnableMouse(true)
 local function render(fromSlider)
  local height=f:GetHeight();local maximum=math.max(0,f.total-f.visible)
  f.syncing=true
  -- Do not reanchor, resize or reset the range during a native drag callback.
  if height~=f.scrollHeight or f.total~=f.scrollTotal or f.visible~=f.scrollVisible then
   f.scrollHeight,f.scrollTotal,f.scrollVisible=height,f.total,f.visible
   rail:SetHeight(height)
   f.down:ClearAllPoints();f.down:SetPoint("TOPLEFT",rail,"TOPLEFT",0,-height+19)
   slider:ClearAllPoints();slider:SetPoint("TOPLEFT",rail,"TOPLEFT",0,-20)
   slider:SetSize(18,math.max(1,height-40))
   f.thumb:SetSize(14,math.min(math.max(1,height-40),math.max(24,(height-40)*math.min(1,f.visible/math.max(1,f.total)))))
   f.offset=math.max(0,math.min(maximum,f.offset))
   slider:SetMinMaxValues(0,maximum);slider:EnableMouse(maximum>0)
   fromSlider=false
  end
  if not fromSlider then slider:SetValue(f.offset)end
  f.syncing=nil
  draw(f.offset)
  f.up:SetEnabled(f.offset>0);f.down:SetEnabled(f.offset<maximum)
 end
 function f:Step(delta) self.offset=math.max(0,math.min(math.max(0,self.total-self.visible),self.offset+delta));render() end
 f.up=W.Button(rail,"^",0,0,18,function()f:Step(-1)end,"paper",19)
 f.down=W.Button(rail,"v",0,h-19,18,function()f:Step(1)end,"paper",19)
 W.Bind(f,"OnMouseWheel","list scroll",function(_,d)f:Step(-d)end)
 W.Bind(slider,"OnValueChanged","list thumb",function(_,value)
  if not f.syncing then local offset=math.max(0,math.min(math.max(0,f.total-f.visible),math.floor(value+.5)))
   if offset~=f.offset then f.offset=offset;render(true)end
  end
 end)
 slider:EnableMouseWheel(true);W.Bind(slider,"OnMouseWheel","list rail scroll",function(_,d)f:Step(-d)end)
 f.Refresh=function()render(false)end;return f
end
function W.Tabs(p,labels,x,y,width,onselect)
 local out={}
 for i,label in ipairs(labels) do local index=i;out[i]=W.Button(p,label,x+(i-1)*(width+6),y,width,function()onselect(index)end,"paper") end
 return out
end
