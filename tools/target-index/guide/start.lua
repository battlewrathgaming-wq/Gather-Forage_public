-- Shared adapter for the existing Field Kit and guidance controller. The host
-- supplies a player map and a position in zone yards, separate from the map UI.
local G,N,player=...
N.Mixed.FieldGuidePolicy()
local K,T,L,E=G.kit,G.targets,G.L,N.engine
local B={pose={}}
local worker=CreateFrame("Frame")
local function running() return E.seekerRun and E.seekerRun.active end
local function blocked(plan)
    local z=T.data.zones[T.zone]
    if plan and plan.nearest then return N.Behaviour.CheckStart(plan) end
    if not G.mapActive or not G.controller:IsShown() or not K.planning or K.armed or K.dirty or T.job or not plan
        or plan~=T.preview or not T.supported or not z or z.id~=plan.mapID
        or K.mapKey~=plan.mapID or WorldMapFrame:GetMapID()~=plan.mapID
        or plan.snapshot~=T.snapshot or plan.snapshot.revision~=T.revision
        or plan.snapshot.selectionVersion~=T.choices[z.id].header.selectionVersion then
        return L.K_DIRTY
    end
    local count=0
    for _,post in ipairs(K.posts) do
        if post.awake then
            count=count+1
            local saved=plan.posts[count]
            local x,y=G.PostCentre(post)
            if not saved or saved.id~=post.id or saved.x~=x or saved.y~=y or saved.radius~=post.radius then
                return L.K_DIRTY
            end
        end
    end
    if count==0 or count~=#plan.posts then return L.K_DIRTY end
    if plan.nodes==0 and #plan.creatureAreas==0 then return T.L.previewEmpty end
end
local function travel(plan,zoneName)
    if player.issue then return player.issue end
    if player.mapID and player.mapID~=plan.mapID then
        return string.format(L.K_TRAVEL,zoneName or T.data.zones[T.zone].name)
    end
    local p=player.position
    if not player.mapID or not p or type(p.x)~="number" or type(p.y)~="number"
        or not (p.x>=0 and p.x<=plan.width and p.y>=0 and p.y<=plan.height) then return L.K_POSITION end
end
local function prepare(plan)
    local work=E.FrameWork.Checkpoint(128)
    local selections,added={},{}
    local creatureSites={}
    for _,site in ipairs(plan.eligible) do
        if site.sourceKind=="npc" then creatureSites[site.key]=site end
        for _,link in ipairs(site.links) do
            work()
            local key=link.itemID.."/"..link.method
            if not added[key] then
                selections[#selections+1]={itemID=link.itemID,method=link.method}
                added[key]=true
            end
        end
    end
    if not plan.nearest and not plan.navigation.mixedLegs then N.Mixed.Attach(plan,work) end
    if N.SetCreatureSites then N.SetCreatureSites(creatureSites) end
    return selections
end
local function launch(plan,selections)
    -- The preview owns geometry. The player only supplies the entry point.
    local zoneName=T.data.zones[T.zone].name
    E.state={snapshot=plan.snapshot,plan=plan,joinFromPosition=true}
    E.settings={tracking={},selections=selections,seeker=E.preferences or {mode="path"}}
    E.ZoneSize=function() return plan.width,plan.height end
    E.Posts=function() return plan.posts end
    E.MapID=function() return player.mapID end
    E.SeekerPosition=function(mapID)
        if player.mapID==mapID and not travel(plan,zoneName) then return player.position end
    end
    E.DrawSeeker=function() N.ProjectCompass(B.pose,E.seekerRun,player.facing) end
    -- A running session can temporarily lose its zone. Keep its progress
    -- held, suppress both bearings and let normal sampling resume on return.
    E.L.SK_POSITION=L.K_POSITION
    E.L.SK_CIRCUIT=L.K_CIRCUIT
    E.Invalidate=function()
        local r=E.seekerRun
        r.suspended=true
        r.status=travel(plan,zoneName)
        E.DrawSeeker()
    end
    E.StartSeeking()
end
local function finish(message)
    worker:SetScript("OnUpdate",nil)
    B.pending=nil
    B.message=message
    G.RefreshKit()
    if N.Behaviour then N.Behaviour.Refresh(message) end
end
function B.Step()
    local task=B.pending
    if not task then return end
    if player.sample then player.sample(task.plan) end
    local reason=blocked(task.plan) or travel(task.plan)
    if reason then
        if player.cancel then player.cancel() end
        finish(reason);return
    end
    local ok,items=E.FrameWork.Resume(task.co)
    if not ok then
        if player.cancel then player.cancel() end
        finish(L.K_START_ERROR);error(items)
    end
    if coroutine.status(task.co)~="dead" then return end
    if player.started then
        worker:SetScript("OnUpdate",nil)
        if running() then
            local ok,message=pcall(player.started,B)
            if not ok or message then
                player.cancel()
                finish(ok and message or L.K_START_ERROR)
                if not ok then error(message) end
                return
            end
        else player.cancel() end
    end
    finish(running() and L.K_ACTIVE or L.K_START_ERROR)
end
local function start(fromPage)
    if running() or B.pending then return end
    local plan=T.preview
    if E.preferences and E.preferences.mode=="nearest" then
        local reason
        plan,reason=N.Behaviour.Nearest(fromPage==true)
        if reason then finish(reason);return end
    end
    if plan and player.sample then player.sample(plan) end
    local reason=blocked(plan) or travel(plan)
    if reason then finish(reason);return end
    B.pending={plan=plan,co=coroutine.create(function() launch(plan,prepare(plan)) end)}
    B.message=L.K_STARTING
    G.RefreshKit()
    if N.Behaviour then N.Behaviour.Refresh(B.message) end
    worker:SetScript("OnUpdate",B.Step)
end
function B.StartNearest()
    if E.preferences and E.preferences.mode=="nearest" then start(true) end
end
local refresh=G.RefreshTargetSummary
local stop=E.StopSeeking
function E.StopSeeking(reason)
    stop(reason)
    if not B.pending then
        B.message=nil
        G.RefreshKit()
    end
end
function G.RefreshTargetSummary(post)
    refresh(post)
    local ready=not blocked(T.preview)
    if E.preferences then
        local nearest=E.preferences.mode=="nearest"
        G.kitStart.label:SetText(nearest and L.BH_START or L.START)
        if nearest then ready=G.mapActive and K.planning and not K.armed and not T.job and T.supported
            and K.mapKey==T.data.zones[T.zone].id end
    end
    G.kitPreview:SetWidth(K.planning and 156 or 324)
    G.kitPreview.label:SetWidth(K.planning and 140 or 308)
    G.kitStart:SetShown(K.planning)
    G.kitStart:SetEnabled(ready and not running() and not B.pending)
    if B.pending then G.kitPreview:SetEnabled(false) end
    if not ready then B.message=nil end
    if B.message then G.kitStatus:SetText(B.message) end
end
G.kitStart=G.W.Button(G.kitLower,L.START,186,115,156,start,"leather",34)
G.RefreshKit()
return B
