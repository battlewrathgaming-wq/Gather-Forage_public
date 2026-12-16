local _,N=...
local Lab=N.cue
local Controls={}
Controls.__index=Controls
local art="Interface\\AddOns\\ForagerGuidanceLab\\Art\\"
local width,rowHeight=170,31
local menu={
    running={"SESSION", "Pause", "Stop"},
    paused={"PAUSED", "Resume", "Stop"},
    stopped={"STOPPED", "Start", "Goals", "Planning"},
    finished={"FINISHED", "Goals", "Planning"},
    missing={"WAITING FOR POSITION", "Pause", "Stop"},
    Gather={"GATHERING", "Next Run", "Find Best", "Planner"},
    Kill={"KILL / COLLECT", "Next Group", "Previous Group", "Targets"}
}
local function fill(parent,layer,inset,r,g,b,a)
    local t=parent:CreateTexture(nil,layer)
    t:SetPoint("TOPLEFT",inset,-inset)
    t:SetPoint("BOTTOMRIGHT",-inset,inset)
    t:SetColorTexture(r,g,b,a)
    return t
end

local function createMenu(c)
    local f=CreateFrame("Frame",nil,c.wheel)
    f:Hide()
    f:SetWidth(width)
    f:EnableMouse(true)
    fill(f,"BACKGROUND",0,.69,.53,.30,1)
    fill(f,"BORDER",1,.14,.095,.055,.99)
    f.title=f:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    f.title:SetPoint("TOPLEFT",12,-10)
    f.title:SetTextColor(.94,.77,.48)
    f.buttons={}
    for i=1,3 do
        local b=CreateFrame("Button",nil,f)
        f.buttons[i]=b
        b:SetPoint("TOPLEFT",3,-29-(i-1)*rowHeight)
        b:SetSize(width-6,rowHeight)
        local rule=b:CreateTexture(nil,"ARTWORK")
        rule:SetColorTexture(.72,.56,.35,.45)
        rule:SetPoint("TOPLEFT",7,0)
        rule:SetPoint("TOPRIGHT",-7,0)
        rule:SetHeight(1)
        local hover=fill(b,"BACKGROUND",0,.51,.34,.14,.85)
        hover:Hide()
        b.label=b:CreateFontString(nil,"OVERLAY","GameFontNormal")
        b.label:SetPoint("LEFT",10,0)
        b.label:SetTextColor(1,.92,.72)
        b:SetScript("OnEnter",function() hover:Show() end)
        b:SetScript("OnLeave",function() hover:Hide() end)
        b:SetScript("OnHide",function() hover:Hide() end)
        b:SetScript("OnClick",function()
            if b.action and c.open and c.active then c:Act(b.action,true) end
        end)
    end
    return f
end

-- Local coordinates measured from the compass centre, with positive Y down.
-- Leave space above/below the adjacent material rails. Flip at a screen edge.
function Controls:Place()
    local box=self.menu
    local x,y=self.view.frame:GetCenter()
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    x,y=x or w/2,h-(y or h/2)
    local left=self.active=="Gather"
    local clearance=width+114
    if left and x<clearance then left=false
    elseif not left and w-x<clearance then left=true end
    local dx=left and (-105-width) or 105
    local tall=box:GetHeight()
    local above,below=-25,18
    local list=self.view.list
    -- Reserve two reminder rows during mixed travel so the menu stays
    -- under the pointer when the approach example reaches its target.
    if not left and (self.scope=="mixed" or (list and #list>0)) then
        above=-61
        below=math.min(5,math.max(2,list and #list or 0))*22-18
    end
    local top=self.active=="Session" and (above-tall) or math.max(2,below)
    if y+top<8 then top=below end
    if y+top+tall>h-8 then top=above-tall end
    self.x=math.max(8-x,math.min(dx,w-8-width-x))
    self.y=math.max(8-y,math.min(top,h-8-tall-y))
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT",self.view.frame,"CENTER",self.x,-self.y)
    self.lastList=list
end

function Controls:Select(kind)
    if self.active==kind then return end
    self.active=kind
    for key,t in pairs(self.bands) do t:SetAlpha(key==kind and 1 or .58) end
    local entries=menu[kind=="Session" and self.state or kind]
    if self.actions then entries=self.actions(kind,entries) end
    local box=self.menu
    box.title:SetText(entries[1])
    for i,b in ipairs(box.buttons) do
        b.action=entries[i+1]
        if b.action then b.label:SetText(b.action);b:Show() else b:Hide() end
    end
    N.RefreshMixedMenu(self)
    box:SetHeight(33+rowHeight*(#entries-1))
    self:Place()
    box:Show()
end

function Controls:Reveal()
    self.open=true
    local both=self.scope=="mixed"
    local running=self.state=="running"
    for key,t in pairs(self.bands) do
        if key=="Session" or (running and (both or self.scope==key)) then
            local degrees=key=="Session" and 0 or (both and (key=="Gather" and -120 or 120) or 180)
            t:SetRotation(-math.rad(degrees))
            t:SetAlpha(.82)
            t:Show()
        else
            t:Hide()
        end
    end
    self.wheel:Show()
end

function Controls:Close(block)
    self.open,self.active,self.elapsed,self.outside=false,nil,0,0
    self.candidate=nil
    self.blocked=block
    self.menu:Hide()
    self.wheel:Hide()
    self.sensor:SetScript("OnUpdate",nil)
end

function Controls:Act(action,fromMenu)
    -- The menu lies outside the dwell sensor, so returning from it is
    -- already a fresh visit. A hub click needs a leave before rearming.
    self:Close(not fromMenu)
    self.lastAction=action
    if self.dispatch then self.dispatch(action) end
end

-- The enlarged hold area is geometric only. No transparent buttons cover it.
function Controls:Step(dt,x,y)
    if self.dragging or self.optionsOpen then return end
    local d2=x*x+y*y
    if not self.open then
        if d2>60*60 then
            self.elapsed=0
            self.blocked=false
            if math.abs(x)>61 or math.abs(y)>61 then self:Close(false) end
            return
        end
        if self.blocked then return end
        self.elapsed=self.elapsed+dt
        if self.elapsed>=1 then self:Reveal() end
        return
    end
    if self.active and self.lastList~=self.view.list then self:Place() end
    if d2<=120*120 or (self.active and x>=self.x-32 and x<=self.x+width+32
        and y>=math.min(-90,self.y-32) and y<=math.max(90,self.y+self.menu:GetHeight()+32)) then
        self.outside=0
    else
        self.outside=self.outside+dt
        if self.outside>=.2 then self:Close(false) end
        return
    end
    if d2<62*62 or d2>96*96 then self.candidate=nil;return end
    local cosine=-y/math.sqrt(d2)
    local kind
    if cosine>.55 then kind="Session"
    elseif self.state=="running" then
        if self.scope=="mixed" and cosine<.43 and math.abs(x)>8 then
            kind=x<0 and "Gather" or "Kill"
        elseif self.scope~="mixed" and cosine<-.55 then kind=self.scope end
    end
    -- A flipped menu can lie across another band. Allow travel through it.
    if not kind or kind==self.active then self.candidate=nil;return end
    if self.active then
        if self.candidate~=kind then
            self.candidate,self.waited=kind,0
            return
        end
        self.waited=self.waited+dt
        if self.waited<.16 then return end
    end
    self.candidate=nil
    self:Select(kind)
end

local function samplePointer(sensor,dt)
    local c=sensor.owner
    local cx,cy=sensor:GetCenter()
    if not cx then c:Close(false);return end
    local x,y=GetCursorPosition()
    local scale=sensor:GetEffectiveScale()
    c:Step(dt,x/scale-cx,cy-y/scale)
end

local function watch(sensor)
    local c=sensor.owner
    if not c.dragging and not sensor:GetScript("OnUpdate") then
        sensor:SetScript("OnUpdate",samplePointer)
    end
end

function Controls:HubClick(button,shift,ctrl)
    if self.dragging or self.moved or shift then return end
    local right=button=="RightButton"
    if ctrl then self:Act(right and "Seeker" or "Finder")
    elseif right then self:Act("Seeker controls")
    elseif self.state=="running" and self.scope~="Kill" then self:Act("Next") end
end

function Controls:BeginDrag(shift)
    if not shift then return end
    self:Close(true)
    self.dragging,self.moved=true,true
    self.view.frame:StartMoving()
end

function Lab.Attach(v,scope,state,dispatch,preview)
    local f=v.frame
    local c=setmetatable({view=v,scope=scope,state=state,dispatch=dispatch,bands={},
        open=false,elapsed=0,outside=0},Controls)
    local wheel=CreateFrame("Frame",not preview and "ForagerCueWheel" or nil,f)
    c.wheel=wheel
    wheel:SetAllPoints(f)
    wheel:Hide()
    for _,kind in ipairs({"Session","Gather","Kill"}) do
        local t=wheel:CreateTexture(nil,"OVERLAY")
        t:SetSize(192,192)
        t:SetPoint("CENTER")
        t:SetTexture(art..kind..".tga")
        c.bands[kind]=t
    end
    c.menu=createMenu(c)
    local sensor=CreateFrame("Frame",nil,f)
    c.sensor=sensor
    sensor.owner=c
    sensor:SetSize(122,122)
    sensor:SetPoint("CENTER")
    if preview then return c end
    table.insert(UISpecialFrames,"ForagerCueWheel")
    wheel:SetScript("OnHide",function()
        if c.open then c:Close(sensor:IsMouseOver()) end
    end)
    if sensor.SetMouseMotionEnabled then sensor:SetMouseMotionEnabled(true) end
    sensor:SetScript("OnEnter",watch)
    -- A fast exit from the centre can skip the parent sensor entirely.
    -- Crossing from the hub into the surrounding sensor is still one visit.
    local function leave()
        if c.open or c.dragging then return end
        if sensor:IsMouseOver() then watch(sensor) else c:Close(false) end
    end
    sensor:SetScript("OnLeave",leave)
    local hub=CreateFrame("Button",nil,sensor)
    c.hub=hub
    hub:SetPoint("CENTER")
    hub:SetSize(56,56)
    hub:RegisterForClicks("LeftButtonUp","RightButtonUp")
    hub:SetScript("OnEnter",function() watch(sensor) end)
    hub:SetScript("OnLeave",leave)
    hub:SetScript("OnMouseDown",function() c.moved=false end)
    hub:SetScript("OnClick",function(_,button)
        c:HubClick(button,IsShiftKeyDown(),IsControlKeyDown())
    end)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:SetClampRectInsets(-152,193,12,-50)
    hub:RegisterForDrag("LeftButton")
    hub:SetScript("OnDragStart",function()
        c:BeginDrag(IsShiftKeyDown())
    end)
    local function stopDrag(commit)
        if not c.dragging then return end
        f:StopMovingOrSizing()
        c.dragging=false
        if commit and c.onMoved then c.onMoved(f) end
        leave()
    end
    hub:SetScript("OnDragStop",function() stopDrag(true) end)
    sensor:SetScript("OnHide",function() stopDrag(false);c:Close(false) end)
    return c
end
