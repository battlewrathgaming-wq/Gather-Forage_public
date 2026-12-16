-- Per-character settings. WoW loads these before ADDON_LOADED and writes after
-- PLAYER_LOGOUT. Keep the last saved copy intact until a full snapshot succeeds.
local addon,G=...
local T,J,K=G.targets,G.journey,G.kit
if not (T and G.expanded and G.appliedBehaviour) then return end
local schema=1
local maps={}
for i,z in ipairs(T.data.zones) do maps[z.id]=i end
local function records(v) return type(v)=="table" and v or {} end
local function number(n,min,max)
    return type(n)=="number" and n>=min and n<=max
end
local function integer(n,min,max) return number(n,min,max) and n%1==0 end
local function id(n) return integer(n,1,2147483647) end
local function token(s) return type(s)=="string" and #s>0 and #s<=256 end
local function text(s,max)
    return type(s)=="string" and #s<=max*4 and not s:find("%z") and
        (not strlenutf8 or strlenutf8(s)<=max)
end
local function materials(list)
    local result,seen={},{}
    for _,entry in ipairs(records(list)) do
        if type(entry)=="table" and id(entry.id) and G.expanded.catalog[entry.id] and not seen[entry.id] then
            seen[entry.id]=true
            result[#result+1]={id=entry.id,goal=integer(entry.goal,1,1000000) and entry.goal or nil}
        end
    end
    return result
end
local function posts(bucket,drag)
    local result,seen={},{}
    local serial=id(bucket.serial) and bucket.serial or 0
    for _,p in ipairs(records(bucket.posts)) do
        if type(p)=="table" and id(p.id) and not seen[p.id] then
            -- During a drag the marker follows the cursor before release.
            local at=drag and drag.record==p and drag or p
            if number(at.x,0,1) and number(at.y,0,1) then
                seen[p.id]=true
                serial=math.max(serial,p.id)
                local name=text(p.name,64) and p.name:find("%S") and not p.name:find("[\r\n]") and p.name
                result[#result+1]={
                    id=p.id,name=name or string.format(G.L.K_POST_NUMBER,p.id),
                    note=text(p.note,320) and p.note or "",
                    x=at.x,y=at.y,east=integer(at.east,-100000,100000) and at.east or 0,
                    north=integer(at.north,-100000,100000) and at.north or 0,
                    radius=integer(p.radius,50,2500) and p.radius%25==0 and p.radius or 625,
                    awake=p.awake==true
                }
            end
        end
    end
    return {posts=result,serial=serial}
end
local function flags(src)
    local result={}
    for key,v in pairs(records(src)) do
        if token(key) and type(v)=="boolean" then result[key]=v end
    end
    return result
end
-- Keys are typed source/family, item ID and method. False is a deliberate
-- exclusion. Store the suspended table policy alongside its All off default.
local function policy(zone,held)
    local defaults,targets,restore=flags(zone.defaults),{},{}
    for source,items in pairs(records(zone.targets)) do
        if token(source) then
            for item,methods in pairs(records(items)) do
                if id(item) and G.expanded.catalog[item] then
                    local choices=flags(methods)
                    if next(choices) then
                        targets[source]=targets[source] or {}
                        targets[source][item]=choices
                    end
                end
            end
        end
    end
    for k,v in pairs(records(held)) do
        if defaults[k]==false and type(v)=="table" and integer(v.count,1,1000000) then
            local entry={count=v.count,overrides=flags(v.overrides)}
            if type(v.mode)=="boolean" then entry.mode=v.mode end
            restore[k]=entry
        end
    end
    if next(defaults) or next(targets) then return {targets=targets,defaults=defaults,held=restore} end
end
local function preferences(src)
    local p=records(src)
    return {mode=p.mode=="nearest" and "nearest" or "path",scope=p.scope=="posts" and "posts" or "zone",
        radius=integer(p.radius,5,200) and p.radius or 20,
        cooldown=integer(p.cooldown,30,1800) and p.cooldown or 600}
end
local function position(x,y)
    if number(x,0,1) and number(y,0,1) then return {x=x,y=y} end
end
local anchor
function G.CompassPosition() return anchor end
function G.SetCompassPosition(p) anchor=p end
function G.AnchorCompass(control)
    local frame=control.view.frame
    local function place()
        local w,h=UIParent:GetWidth(),UIParent:GetHeight()
        frame:ClearAllPoints()
        frame:SetPoint("CENTER",UIParent,"TOPLEFT",w*(anchor and anchor.x or .763),-h*(anchor and anchor.y or .208))
    end
    control.onMoved=function(f)
        local x,y=f:GetCenter()
        local w,h=UIParent:GetWidth(),UIParent:GetHeight()
        if x and y and w>0 and h>0 then anchor=position(x/w,1-y/h) or anchor end
        place()
    end
    G.ResetCompass=function() anchor=nil;place() end
    G.SetCompassPosition=function(p) anchor=p;place() end
    place()
end
function G.ResetCompass() anchor=nil end

local function restore(db)
    J.selected=materials(db.materials)
    J.seekerZone=maps[db.mapID] or 1
    K.buckets={}
    for key,bucket in pairs(records(db.maps)) do
        if id(key) and type(bucket)=="table" then
            local saved=posts(bucket)
            saved.selected=math.min(1,#saved.posts)
            K.buckets[key]=saved
        end
    end
    for key,v in pairs(records(db.choices)) do
        local index=maps[key]
        if index and type(v)=="table" then
            local restored=policy(v,v.held)
            if restored then
                local zone=T.choices[key]
                zone.targets,zone.defaults=restored.targets,restored.defaults
                T.zones[index].held=restored.held
            end
        end
    end
    T.stars=flags(db.stars)
    for k,v in pairs(preferences(db.behaviour)) do G.appliedBehaviour[k]=v end
    local p=records(db.compass)
    anchor=position(p.x,p.y)
    if G.displays then G.displays.Load(records(db.displays),position) end
end
local function snapshot()
    local db={schema=schema,materials=materials(J.selected),mapID=G.ZoneMapIDs[J.seekerZone],
        maps={},choices={},stars=flags(T.stars),behaviour=preferences(G.appliedBehaviour),compass=anchor}
    local drag=G.postIdentity.drag
    if G.displays then db.displays=G.displays.Save() end
    for key,bucket in pairs(records(K.buckets)) do
        if id(key) and key~=K.mapKey and bucket.serial>0 then db.maps[key]=posts(bucket,drag) end
    end
    -- The active map may never have been left, or its last post was deleted.
    if id(K.mapKey) and K.serial>0 then db.maps[K.mapKey]=posts(K,drag) end
    for key,index in pairs(maps) do db.choices[key]=policy(T.choices[key],T.zones[index].held) end
    return db
end
local events=CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent",function(self,event,name)
    if event=="ADDON_LOADED" and name==addon then
        self:UnregisterEvent(event)
        local db=GatherNextFieldGuideCharDB
        if db~=nil and (type(db)~="table" or db.schema~=schema) then
            print(G.L.CHAR_UNSUPPORTED)
            return
        end
        restore(db or {})
        self:RegisterEvent("PLAYER_LOGOUT")
    elseif event=="PLAYER_LOGOUT" then
        GatherNextFieldGuideCharDB=snapshot()
    end
end)
