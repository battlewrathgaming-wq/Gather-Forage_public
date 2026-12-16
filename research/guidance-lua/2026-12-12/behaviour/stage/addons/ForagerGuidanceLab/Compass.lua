local _,N=...
local Lab=N.cue
local art = "Interface\\AddOns\\ForagerGuidanceLab\\Art\\"
local Compass = {}
Compass.__index = Compass

local function texture(parent, size, name)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetPoint("CENTER")
    t:SetTexture(art .. name .. ".tga")
    t:Hide()
    return t
end

local function label(parent, font, x, y, anchor)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    t:SetPoint(anchor or "CENTER", parent, "CENTER", x, y)
    t:SetShadowColor(0,0,0,1)
    t:SetShadowOffset(1,-1)
    t:SetTextColor(1,.96,.83)
    return t
end

local function badge(parent, x, y, size)
    local b = parent:CreateTexture(nil, "ARTWORK")
    b:SetSize(size,size)
    b:SetPoint("CENTER",parent,"CENTER",x,y)
    b:Hide()
    return b
end

-- Fixed vertices let an advancing or receding edge change just the affected
-- chords. Each half grows from north, with a fractional final chord.
local halves, radius = 32, 58
local step = math.pi / halves
local function point(angle)
    return radius * math.sin(angle), radius * math.cos(angle)
end
local function chord(parent, sign, start)
    local line = parent:CreateLine(nil, "BACKGROUND")
    local x,y = point(start)
    line:SetStartPoint("CENTER",parent,sign*x,y)
    line:SetThickness(2.8)
    line:SetColorTexture(.74,.54,.32,1)
    line:Hide()
    return line
end

function Lab.Create(parent)
    local f = CreateFrame("Frame",nil,parent)
    f:SetSize(176,176)
    f:EnableMouse(false)
    local self = setmetatable({frame=f, edges={}, nearby={}, changes=0}, Compass)
    self.target = texture(f,64,"Target")
    self.seeking = texture(f,128,"Seeking")
    self.following = texture(f,128,"FollowingGold")
    self.arc = CreateFrame("Frame",nil,f)
    self.arc:SetAllPoints(f)
    for i=1,halves do
        local a=(i-1)*step
        self.edges[i]={left=chord(self.arc,-1,a),right=chord(self.arc,1,a),endAngle=a}
    end
    self.distance = label(f,"GameFontNormalLarge",0,-105)
    self.status = label(f,"GameFontNormalSmall",0,-123)
    -- Keep the icons nearest the dial and let names grow outwards.
    self.icon = badge(f,-116,4,20)
    self.name = label(f,"GameFontNormal",-133,4,"RIGHT")
    self.nearTitle = label(f,"GameFontNormalSmall",106,43,"LEFT")
    self.nearTitle:SetTextColor(.94,.75,.38)
    for i=1,4 do
        local y=43-22*i
        self.nearby[i]={icon=badge(f,115,y,18),name=label(f,"GameFontNormalSmall",131,y,"LEFT")}
    end
    self.more=label(f,"GameFontNormalSmall",131,-67,"LEFT")
    return self
end

-- Old five-stroke treatment, retained just for the comparison sheets.
Lab.originalChevron={
    {-8,0, .8,9, 6,.19,.10,.045,"BACKGROUND"},
    { 8,0,-.8,9, 6,.19,.10,.045,"BACKGROUND"},
    {-8,0, .6,9, 3.5,1,.67,.32,"ARTWORK"},
    { 8,0,-.6,9, 3.5,.84,.42,.16,"ARTWORK"},
    { 0,5,  0,9, 2.5,1,.83,.55,"OVERLAY"},
}
local function studyMark(self,mob)
    if not mob then
        if self.pip then self.pip:Hide() end
        return
    end
    local mark=self.pip
    if not mark then
        mark=CreateFrame("Frame",nil,self.arc)
        mark:SetAllPoints(self.arc)
        mark.strokes={}
        for i,s in ipairs(self.approachShape) do
            local line=mark:CreateLine(nil,s[9])
            line:SetThickness(s[5])
            line:SetColorTexture(s[6],s[7],s[8],1)
            mark.strokes[i]=line
        end
        self.pip=mark
    end
    if mark.angle~=mob then
        local angle=math.rad(mob)
        local x,y=math.sin(angle),math.cos(angle)
        for i,s in ipairs(self.approachShape) do
            local line=mark.strokes[i]
            line:SetStartPoint("CENTER",mark,(radius+s[2])*x+s[1]*y,(radius+s[2])*y-s[1]*x)
            line:SetEndPoint("CENTER",mark,(radius+s[4])*x+s[3]*y,(radius+s[4])*y-s[3]*x)
        end
        mark.angle=mob
    end
    mark:Show()
end

-- All three bearings use the same padded texture coordinates. Return
-- the bearing vector for the bronze marker's position on the rim.
local function rotatePadded(texture,angle)
    local x,y=math.sin(angle),math.cos(angle)
    local a,b=.25*(y+x),.25*(y-x)
    texture:SetTexCoord(.5-a,.5-b, .5-b,.5+a, .5+b,.5-a, .5+a,.5+b)
    return x,y
end
local function approachMark(self,mob)
    if self.approachShape then return studyMark(self,mob) end
    local mark=self.pip
    if not mob then
        if mark then mark:Hide() end
        return
    end
    if not mark then
        mark=self.arc:CreateTexture(nil,"ARTWORK")
        mark:SetSize(32,32)
        mark:SetTexture(art..(self.straightEnds and "BronzeChevron.tga" or "SweptChevron.tga"))
        self.pip=mark
    end
    if mark.angle~=mob then
        local x,y=rotatePadded(mark,math.rad(mob))
        mark:ClearAllPoints()
        mark:SetPoint("CENTER",self.arc,(radius+5)*x,(radius+5)*y)
        mark.angle=mob
    end
    mark:Show()
end

function Compass:Proximity(percent,opacity,mob)
    approachMark(self,percent and opacity>0 and mob or nil)
    if not percent or opacity<=0 then self.arc:Hide();return end
    self.arc:SetAlpha(opacity)
    self.arc:Show()
    local extent=math.rad(4+176*math.min(100,math.max(0,percent))/100)
    local angle=math.rad(mob or 0)
    -- The swept shoulders replace two chords on each side. Cache these
    -- as empty so arrival restores them even if the bearing was north.
    local covered=mob and not self.approachShape and not self.straightEnds and 2 or 0
    for i,edge in ipairs(self.edges)do
        local a=(i-1)*step
        local b=i<=covered and a or math.max(a,math.min(i*step,extent))
        if edge.endAngle~=b or edge.angle~=angle then
            edge.endAngle,edge.angle=b,angle
            if b==a then
                edge.left:Hide();edge.right:Hide()
            else
                edge.left:SetStartPoint("CENTER",self.arc,point(angle-a))
                edge.left:SetEndPoint("CENTER",self.arc,point(angle-b))
                edge.right:SetStartPoint("CENTER",self.arc,point(angle+a))
                edge.right:SetEndPoint("CENTER",self.arc,point(angle+b))
                edge.left:Show();edge.right:Show()
            end
        end
    end
end

local function rotate(t, degrees)
    if not degrees then t:Hide(); return end
    rotatePadded(t,math.rad(degrees))
    t:Show()
end

-- Bearings supplied clockwise from screen north. Each caller supplies prepared
-- display values and replaces the nearby list when its contents change.
function Compass:Paint(s)
    local alpha=s.opacity or 1
    local dirty=false
    if self.targetAngle~=s.target then
        rotate(self.target,s.target)
        self.targetAngle=s.target
        dirty=true
    end
    if self.runAngle~=s.run or self.onRun~=s.onRun then
        local active=s.onRun and self.following or self.seeking
        local other=s.onRun and self.seeking or self.following
        other:Hide()
        rotate(active,s.run)
        self.runAngle,self.onRun=s.run,s.onRun
        dirty=true
    end
    if self.closeness~=s.closeness or self.opacity~=alpha or self.mobAngle~=s.mob then
        self:Proximity(s.closeness,alpha,s.mob)
        self.mobAngle=s.mob
        self.closeness,self.opacity=s.closeness,alpha
        dirty=true
    end
    if self.yards~=s.yards or self.message~=s.status then
        if (self.yards==nil)~=(s.yards==nil) or not self.message then
            self.status:ClearAllPoints()
            self.status:SetPoint("CENTER",self.frame,"CENTER",0,s.yards and -123 or 0)
        end
        self.distance:SetText(s.yards and string.format("%d yd",s.yards) or "")
        self.status:SetText(s.status or "")
        self.yards,self.message=s.yards,s.status
        dirty=true
    end
    if N.PaintMaterials(self,s) then dirty=true end
    if dirty then self.changes=self.changes+1 end
    return dirty
end
