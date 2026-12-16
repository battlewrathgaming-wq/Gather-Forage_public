-- One non-interactive minimap marker. The gathering controller owns all checks.
local _,G,N=...
local E=N.engine
local C={}
N.Clockwork=C
local art="Interface\\AddOns\\GatherNext_FieldGuideLab\\Art\\"
local outdoor={[0]=700/3,200,500/3,400/3,100,200/3}
local indoor={[0]=150,120,90,60,40,25}
local function valid(n) return type(n)=="number" and n>0 and n<math.huge end
local function radius(map)
    local v=C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
    if not valid(v) and map.GetViewRadius then v=map:GetViewRadius() end
    if valid(v) then return v end
    local zoom=map.GetZoom and map:GetZoom()
    return (IsIndoors and IsIndoors() and indoor or outdoor)[zoom]
end
local function rotates()
    local get=C_CVar and C_CVar.GetCVar or GetCVar
    return get and get("rotateMinimap")=="1"
end
-- Read the next ready site in travel order without resolving or advancing p.
local function following(p,now)
    local nodes=p.navigation.passes[p.passID].nodes
    local dir=p.direction
    for i=p.index+dir,dir==1 and #nodes or 1,dir do
        if p:Ready(nodes[i].key,now) then return nodes[i] end
    end
    if p.circuit then
        local id,i=N.Circuit.Next(p,now)
        if id then return p.navigation.passes[id].nodes[i] end
    end
end
local function texture(parent,file)
    local t=parent:CreateTexture(nil,"ARTWORK")
    t:SetTexture(art..file..".tga")
    return t
end
local function create(map)
    local frame=CreateFrame("Frame",nil,map)
    frame:Hide()
    frame:SetSize(1,1)
    C.frame=frame
    C.ring=texture(frame,"ClockRing")
    C.ring:SetPoint("CENTER")
    C.stem=texture(frame,"ClockStem")
    C.tip=texture(frame,"ClockTip")
    C.short=texture(frame,"ClockShort")
end
-- Padded art occupies the middle half of each texture. Rotate around its
-- own centre and move the centre along the bearing, outside the fixed rim.
local function place(t,x,y,offset,size)
    if not offset then t:Hide();return end
    local a,b=.25*(y+x),.25*(y-x)
    t:SetTexCoord(.5-a,.5-b,.5-b,.5+a,.5+b,.5-a,.5+a,.5+b)
    t:SetSize(size,size)
    t:ClearAllPoints()
    t:SetPoint("CENTER",C.frame,"CENTER",offset*x,offset*y)
    t:Show()
end
function C.Hide()
    if C.frame then C.frame:Hide() end
    C.target,C.next,C.progress=nil,nil,nil
end
function C.Reset()
    C.Hide()
    if N.Lookahead then N.Lookahead.Reset() end
    C.radius,C.rotating=nil,nil
end
function C.Update(r,facing,map)
    map=map or Minimap
    local p=r and r.progress
    if not map or not r or not r.active or r.farming or r.paused or r.suspended or r.activityPending
        or not p or p.mode~="path" or (p.phase~="approach" and p.phase~="following")
        or not r.target or not r.position or not map:IsVisible() then return C.Hide() end
    local node=r.target
    local d=E.SeekerModel.Distance(r.position,node)
    if d>250 or d<=E.settings.seeker.radius then return C.Hide() end
    if N.Lookahead and p.circuit then
        C.target,C.progress,C.next=node,p,N.Lookahead.Read(r,E.now())
    elseif C.target~=node or C.progress~=p or C.dir~=p.direction or C.revision~=r.activityRevision then
        C.target,C.progress,C.dir,C.revision=node,p,p.direction,r.activityRevision
        C.next=following(p,E.now())
    end
    C.radius=C.radius or radius(map)
    if not valid(C.radius) then return C.Hide() end
    if C.rotating==nil then C.rotating=rotates() end
    local w,h=map:GetWidth(),map:GetHeight()
    if not valid(w) or not valid(h) then return C.Hide() end
    local unit=math.min(1,math.min(w,h)/180)
    local limit=math.min(w,h)*.5-5*unit
    local angle=C.rotating and facing or 0
    local dx,dy=E.SeekerModel.Direction(r.position,node,angle)
    local x,y=dx*d*w/(2*C.radius),dy*d*h/(2*C.radius)
    local dist=math.sqrt(x*x+y*y)
    if dist+14*unit>limit then
        if C.frame then C.frame:Hide() end
        return
    end
    if not C.frame then create(map) end
    C.frame:ClearAllPoints()
    C.frame:SetPoint("CENTER",map,"CENTER",x,y)
    C.ring:SetSize(32*unit,32*unit)
    local ux,uy=-x/dist,-y/dist
    -- Tuck the incoming hand away before it covers the player arrow.
    local reach=math.min(13*unit,dist-16*unit-9)
    place(C.short,ux,uy,reach>=7*unit and 16*unit+reach/2,32*reach/13)
    local nextSite=C.next
    if nextSite and E.SeekerModel.Distance(node,nextSite)>0 then
        local vx,vy=E.SeekerModel.Direction(node,nextSite,angle)
        local scale=math.sqrt((vx*w)^2+(vy*h)^2)
        vx,vy=vx*w/scale,vy*h/scale
        -- Ray/circle intersection gives the available room in this bearing.
        local dot=x*vx+y*vy
        local room=math.sqrt(dot*dot+limit*limit-dist*dist)-dot
        local aligned=vx*ux+vy*uy>.94 and C.short:IsShown()
        local length=math.min(room,(aligned and 46 or 42)*unit)
        local base=length-13*unit
        if base>=(aligned and 32 or 16)*unit then
            local shaft=base-16*unit
            place(C.stem,vx,vy,not aligned and shaft>=3*unit and 16*unit+shaft/2,32*shaft/13)
            place(C.tip,vx,vy,length-6.5*unit,32*unit)
        else C.stem:Hide();C.tip:Hide() end
    else C.stem:Hide();C.tip:Hide() end
    C.frame:Show()
end
