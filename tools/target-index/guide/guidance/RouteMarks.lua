-- Passive world and zone map marks. Called by the guidance sample only.
local _,G,N=...
local M={world={},zone={}}
N.RouteMarks=M
local L=G.L
-- Like the Field Kit's post layer, stay in the map's strata and clear the
-- map tile and exploration pins. ARTWORK only orders textures in our frame.
local function pinLevel(manager,key)
    local ok,level=pcall(manager.GetValidFrameLevel,manager,key)
    if ok and type(level)=="number" and level>0 and level<10000 then return level end
end
local function overlayLevel(map,canvas)
    local base=canvas:GetFrameLevel()
    local manager=map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
    if manager and manager.GetValidFrameLevel then
        local level=pinLevel(manager,"PIN_FRAME_LEVEL_TOPMOST")
            or pinLevel(manager,"PIN_FRAME_LEVEL_GROUP_MEMBER")
            or pinLevel(manager,"PIN_FRAME_LEVEL_AREA_POI")
        if level then return math.max(base,level)+1 end
        local tiles=pinLevel(manager,"PIN_FRAME_LEVEL_MAP_EXPLORATION")
        if tiles then return math.max(base,tiles)+3 end
    end
    return base+5
end
local art="Interface\\AddOns\\GatherNext_FieldGuideLab\\Art\\Route"
local function texture(layer,kind,i,level)
    local t=layer:CreateTexture(nil,"ARTWORK",nil,level)
    t:SetTexture(art..(i==1 and "Gold" or "Silver")..kind..".tga")
    t:Hide()
    return t
end
local function attach(pool,canvas)
    if not pool.layer then
        local layer=CreateFrame("Frame",nil,canvas)
        layer:Hide()
        layer:EnableMouse(false)
        pool.layer=layer
        for i=1,3 do
            local mark={peg=texture(layer,"Peg",i,2),dots={}}
            if i<3 then
                mark.tip=texture(layer,"Tip",i,1)
                for j=1,5 do mark.dots[j]=texture(layer,"Dot",i,0) end
            end
            pool[i]=mark
        end
    end
    local layer=pool.layer
    layer:ClearAllPoints()
    if layer:GetParent()~=canvas then layer:SetParent(canvas) end
    layer:SetAllPoints(canvas)
    pool.canvas=canvas
end
local function clear(pool,reason)
    if pool.layer then pool.layer:Hide() end
    pool.reason=reason
    pool.a,pool.b,pool.c=nil,nil,nil
end
function M.Reset(reason)
    M.mapID=nil
    clear(M.world,reason);clear(M.zone,reason)
    N.Lookahead.Reset()
end
local function place(pool,t,x,y,size,alpha)
    local s=pool.unit
    t:ClearAllPoints()
    t:SetPoint("CENTER",pool.layer,"TOPLEFT",x*s,-y*s)
    t:SetSize(size*s,size*s)
    t:SetAlpha(alpha);t:Show()
end
local function fits(pool,x,y,r)
    return x-r>=pool.left and x+r<=pool.right and y-r>=pool.top and y+r<=pool.bottom
end
local function close(x,y,u,v,r)
    return (x-u)^2+(y-v)^2<r*r
end
local function occupied(pool,x,y,r,ignore)
    for i=1,3 do
        local p=pool[i]
        if p.visible and i~=ignore and close(x,y,p.x,math.max(p.y-2*p.r,math.min(p.y,y)),p.r*1.35+r) then return true end
        if p.tx and close(x,y,p.tx,p.ty,p.len*.6+r) then return true end
    end
end
local function arrow(pool,i)
    local a,b=pool[i],pool[i+1]
    if not a.visible or not b.visible then return end
    local dx,dy=b.x-a.x,b.y-a.y
    local d=math.sqrt(dx*dx+dy*dy)
    if d==0 then return end
    dx,dy=dx/d,dy/d
    local len=i==1 and 8 or 5.6
    local down=math.max(0,math.min(1,(dy-.4)*2.5))
    local reach=a.r*(1+down*1.45)+len/2
    if d<reach+len/2+b.r+1 then return end
    local x,y=a.x+dx*reach,a.y-2*a.r+dy*reach
    if not fits(pool,x,y,len*.65) or occupied(pool,x,y,len*.55+1,i) then return end
    a.tx,a.ty,a.dx,a.dy,a.len=x,y,dx,dy,len
    local u,v=.25*(-dy+dx),.25*(-dy-dx)
    a.tip:SetTexCoord(.5-u,.5-v,.5-v,.5+u,.5+v,.5-u,.5+u,.5+v)
    place(pool,a.tip,x,y,len*32/13,i==1 and .95 or .81)
end
local function trail(pool,i)
    local a,b=pool[i],pool[i+1]
    if not a.tx then return end
    local start=a.len/2+5
    local room=(b.x-a.tx)*a.dx+(b.y-2*b.r-a.ty)*a.dy-b.r-5-2*math.max(0,-a.dy)
    if room<start+24 then return end
    -- Reject the whole set before showing any of it. Gold takes precedence.
    for j=0,4 do
        local x,y=a.tx+a.dx*(start+6*j),a.ty+a.dy*(start+6*j)
        if not fits(pool,x,y,2.5) or occupied(pool,x,y,2) then return end
        local first=pool[1]
        if i==2 and first.trail then
            for k=0,4 do
                local offset=first.trail+6*k
                if close(x,y,first.tx+first.dx*offset,first.ty+first.dy*offset,5) then return end
            end
        end
    end
    a.trail=start
    for j=0,4 do
        local offset=start+j*6
        place(pool,a.dots[j+1],a.tx+a.dx*offset,a.ty+a.dy*offset,5*(1-j*.042),.82*(1-j*.065))
    end
end
local function layout(pool,a,b,c)
    for i=1,3 do
        local mark=pool[i]
        local node=select(i,a,b,c)
        mark.visible,mark.tx,mark.trail=false,nil,nil
        mark.peg:Hide()
        if mark.tip then mark.tip:Hide() end
        for _,dot in ipairs(mark.dots) do dot:Hide() end
        if node and node.mx and node.my then
            mark.x,mark.y=node.mx*pool.w,node.my*pool.h
            mark.visible=fits(pool,mark.x,mark.y,0)
        end
    end
    for i=1,3 do
        local p=pool[i]
        if p.visible then
            local r=i==1 and 4.2 or i==2 and 3.65 or 3.15
            for j=1,3 do
                local q=pool[j]
                if i~=j and q.visible then
                    local d=math.sqrt((p.x-q.x)^2+(p.y-q.y)^2)
                    r=math.min(r,math.max(i==1 and 2.6 or 2,d*.36))
                end
            end
            p.r=r
            p.visible=fits(pool,p.x,p.y-1.4*r,1.7*r)
            if p.visible then place(pool,p.peg,p.x,p.y-1.4*r,16*r/3.5,i==1 and .95 or i==2 and .81 or .68) end
        end
    end
    arrow(pool,1);arrow(pool,2)
    trail(pool,1);trail(pool,2)
end
local function positive(n)return n and n>0 and n<math.huge end
local function project(pool,map,plan,r,now)
    if not map or not map.GetCanvas or not map.GetMapID then return clear(pool,L.RM_UNAVAILABLE) end
    if not map:IsVisible() then return clear(pool,L.RM_CLOSED) end
    if map:GetMapID()~=plan.mapID then return clear(pool,L.RM_ZONE) end
    local canvas=map:GetCanvas()
    if not canvas or not canvas:IsVisible() then return clear(pool,L.RM_CANVAS) end
    local unit=UIParent:GetEffectiveScale()/canvas:GetEffectiveScale()
    local cw,ch=canvas:GetWidth(),canvas:GetHeight()
    if not positive(unit) or not positive(cw) or not positive(ch) then return clear(pool,L.RM_BOUNDS) end
    local w,h=cw/unit,ch/unit
    local left,top,right,bottom=0,0,w,h
    local clip=map.ScrollContainer
    if clip then
        local l,t,cl,ct=clip:GetLeft(),clip:GetTop(),canvas:GetLeft(),canvas:GetTop()
        local width,height=clip:GetWidth(),clip:GetHeight()
        if not l or not t or not cl or not ct or not positive(width) or not positive(height) then return clear(pool,L.RM_BOUNDS) end
        local scale=clip:GetEffectiveScale()/UIParent:GetEffectiveScale()
        left,top=l*scale-cl/unit,ct/unit-t*scale
        right,bottom=math.min(w,left+width*scale),math.min(h,top+height*scale)
        left,top=math.max(0,left),math.max(0,top)
    end
    local a=r.target
    local b,c=N.Lookahead.Read(r,now)
    if pool.canvas~=canvas then attach(pool,canvas) end
    local level=overlayLevel(map,canvas)
    if pool.layer:GetFrameLevel()~=level then pool.layer:SetFrameLevel(level) end
    if pool.layer:IsShown() and pool.a==a and pool.b==b and pool.c==c and pool.unit==unit
        and pool.w==w and pool.h==h and pool.left==left and pool.top==top
        and pool.right==right and pool.bottom==bottom then return end
    pool.reason=nil
    pool.a,pool.b,pool.c,pool.unit,pool.w,pool.h=a,b,c,unit,w,h
    pool.left,pool.top,pool.right,pool.bottom=left,top,right,bottom
    layout(pool,a,b,c)
    pool.layer:Show()
end
function M.Update(r,plan,world,zone)
    local p=r and r.progress
    if G.mapActive and G.kit.planning then return M.Reset(L.RM_PLANNING) end
    if GatherNextMapInspectionLab and GatherNextMapInspectionLab.current then return M.Reset(L.RM_INSPECTION) end
    if not plan or not plan.mapID or not p or not p.circuit or p.mode~="path"
        or not r.active or r.paused or r.suspended or r.farming or r.activityPending or not r.target
        or (p.phase~="approach" and p.phase~="following") then return M.Reset(L.RM_INACTIVE) end
    M.mapID=plan.mapID
    local now=N.engine.now()
    project(M.world,world or WorldMapFrame,plan,r,now)
    project(M.zone,zone or BattlefieldMapFrame,plan,r,now)
end
-- On demand only. A shown texture can still be obscured by another addon.
local function report(label,pool,map)
    local seen=map and map.GetMapID and map:GetMapID()
    local status=pool.reason or L.RM_INACTIVE
    if pool.a then
        local layer=pool.layer
        local count=0
        for _,mark in ipairs(pool)do if mark.peg:IsShown() then count=count+1 end end
        status=string.format(L.RM_LAYER,count,layer:IsVisible() and L.RM_VISIBLE or L.RM_HIDDEN,
            layer:GetFrameStrata(),layer:GetFrameLevel(),pool.canvas:GetFrameLevel())
        if count==0 then
            status=status..string.format(L.RM_CLIP,pool.a.mx or -1,pool.a.my or -1,
                pool.left/pool.w,pool.top/pool.h,pool.right/pool.w,pool.bottom/pool.h)
        end
    end
    print(string.format(L.RM_STATS,label,tostring(seen or "-"),tostring(M.mapID or "-"),status))
end
function M.Stats()
    report("M",M.world,WorldMapFrame)
    report("Shift+M",M.zone,BattlefieldMapFrame)
end
