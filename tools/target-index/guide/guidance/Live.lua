-- Player sampling belongs to the running session, never to an open map.
local _,G,N,bind=...
local E,X,L=N.engine,N.Mixed,G.L
local player={}
local kitStats=G.PrintKitStats
function G.PrintKitStats()
    kitStats()
    print(string.format(L.SK_MAP_STATS,G.targets.MapStats()))
    if N.RouteMarks then N.RouteMarks.Stats() end
end
local ticker=E.seekerArrow
local view,control,adapter
local elapsed,turn,interval,loading=0,0,0,false
local function finite(v)return type(v)=="number" and v>-math.huge and v<math.huge end
local function sample(plan)
    player.position,player.facing,player.mapID=nil,nil,nil
    if loading then return L.SK_ZONE end
    local id=C_Map.GetBestMapForUnit("player")
    player.mapID=id
    if not id then return L.SK_ZONE end
    if id~=plan.mapID then return string.format(L.K_TRAVEL,player.zoneName) end
    if E.dead() or E.ghost() then return L.SK_DEAD end
    local p=C_Map.GetPlayerMapPosition(id,"player")
    if not p or not p.GetXY then return L.SK_POSITION end
    local x,y=p:GetXY()
    if not finite(x) or not finite(y) or x<0 or y<0 or x>1 or y>1 or x+y==0 then return L.SK_POSITION end
    local facing=GetPlayerFacing()
    if not finite(facing) then return L.SK_FACING end
    player.facing=facing
    player.position={x=x*plan.width,y=y*plan.height}
end
function player.sample(plan)
    player.zoneName=G.targets.data.zones[G.targets.zone].name
    player.issue=sample(plan)
end
local function listen(off)
    if N.RouteMarks then N.RouteMarks.Reset() end
    if N.Clockwork then N.Clockwork.Reset() end
    if off then
        ticker:SetScript("OnUpdate",nil)
        ticker:SetScript("OnEvent",nil)
        ticker:UnregisterAllEvents()
        loading=false
    else
        elapsed,turn,interval=0,0,0
        ticker:SetScript("OnEvent",N.event)
        if N.Clockwork then ticker:RegisterEvent("MINIMAP_UPDATE_ZOOM");ticker:RegisterEvent("CVAR_UPDATE") end
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_LEAVING_WORLD","ZONE_CHANGED_NEW_AREA",
            "ZONE_CHANGED","PLAYER_DEAD","PLAYER_ALIVE","PLAYER_UNGHOST"}) do ticker:RegisterEvent(event) end
        ticker:SetScript("OnUpdate",N.update)
    end
end
-- The adaptive ticker replaces the default controller driver.
function E.RunSeekerUpdates()end
local function paint(state,pose)
    if control.state~=state then control:Close(false);control.state=state;N.Behaviour.Refresh() end
    view:Paint(pose)
    if N.RouteMarks then
        if state=="running" then N.RouteMarks.Update(E.seekerRun,E.state.plan) else N.RouteMarks.Reset() end
    end
    if N.Clockwork then
        if state=="running" then N.Clockwork.Update(E.seekerRun,player.facing) else N.Clockwork.Reset() end
    end
    N.Arrival(view,state=="running" and pose.readout and pose.readout.area,pose.nearby)
    if control.open then N.RefreshMixedMenu(control) end
end
local function hold(reason)
    local r=E.seekerRun
    r.suspended=true;r.position=nil
    player.issue=reason
    interval=1
    paint("missing",{status=reason})
end
-- A completed material can remove either half of a mixed route. Update the
-- menu only after the activity worker has published the filtered areas.
local function goalsMet(r)
    if not G.goals or r.activityPending then return false end
    if r.checkedRevision~=r.activityRevision then
        r.checkedRevision=r.activityRevision
        r.goalsMet=#r.selections>0
        for _,s in ipairs(r.selections) do
            if E.MaterialActivity.Active(s.itemID) then r.goalsMet=false;break end
        end
    end
    return r.goalsMet
end
local function render()
    local r=E.seekerRun
    if goalsMet(r) then
        listen(true)
        paint("finished",{status=L.GOALS_MET})
        return
    end
    if G.goals and not r.activityPending then
        local scope=r.farming and "Kill" or #r.areas>0 and "mixed" or "Gather"
        if control.scope~=scope then control:Close(false);control.scope=scope end
    end
    if r.progress.phase=="finished" and not r.farming then
        listen(true)
        paint("finished",adapter.pose)
        return
    end
    local d=r.target and E.SeekerModel.Distance(r.position,r.target) or math.huge
    local enc=r.encounter
    local area=r.area or enc and enc.cue and enc.cue.area
    if area then
        local edge=E.SeekerModel.AreaDistance(area,r.position,true)
        d=math.min(d,edge)
    end
    interval=(d<=60 or r.creatureCue and r.creatureCue.exit) and .1 or d<=250 and .2 or .5
    paint("running",adapter.pose)
end
local function poll(manual)
    elapsed,turn=0,0
    local r=E.seekerRun
    player.issue=sample(E.state.plan)
    if player.issue then hold(player.issue);return false end
    if r.paused then E.PauseSeeking() else E.TickSeeker(manual or r.suspended or false) end
    render()
    return control.state=="running"
end
function N.update(_,dt)
    if loading then return end
    elapsed,turn=elapsed+dt,turn+dt
    if elapsed>=interval then poll(false)
    elseif not player.issue and turn>=.05 then
        turn=0
        local f=GetPlayerFacing()
        if not finite(f) then hold(L.SK_FACING)
        elseif f~=player.facing then
            player.facing=f;E.DrawSeeker();view:Paint(adapter.pose)
            if N.Clockwork and N.Clockwork.rotating then N.Clockwork.Update(E.seekerRun,f) end
        end
    end
end
function N.event(_,event,name)
    if event=="CVAR_UPDATE" and (not name or name:lower()~="rotateminimap") then return end
    if N.Clockwork then N.Clockwork.Reset() end
    if N.RouteMarks then N.RouteMarks.Reset() end
    if event=="PLAYER_LEAVING_WORLD" then loading=true;hold(L.SK_ZONE)
    elseif event=="PLAYER_ENTERING_WORLD" then loading=false
    elseif event=="PLAYER_DEAD" then hold(L.SK_DEAD) end
    elapsed=math.huge
end
function player.cancel()
    listen(true)
    N.Behaviour.Close()
    N.ClearArrival()
    if control then control:Close(false);view.frame:Hide() end
    E.StopSeeking()
    -- Keep timestamps through the longest supported delay. The current
    -- preference decides readiness even if the delay changes after Stop.
    local now=E.now()
    for key,check in pairs(E.seekerChecks or {}) do
        if now-check.at>=1800 then E.seekerChecks[key]=nil end
    end
    E.state,E.seekerRun,E.settings=nil,nil,nil
    E.DrawSeeker,E.Invalidate,E.ZoneSize,E.Posts,E.SeekerPosition=nil,nil,nil,nil,nil
    if adapter then adapter.pose={} end
    E.MaterialLabels.Retain({})
    N.Behaviour.Refresh()
end
local function dispatch(action)
    local r=E.seekerRun
    if not r then return end
    if action=="Stop" then player.cancel();return end
    if action=="Finder" then G.Show("materials");return end
    if action=="Seeker" then G.Show("setup");return end
    if action=="Goals" then G.Show("goals");return end
    if action=="Targets" then G.Show("targets");return end
    if action=="Planning" or action=="Planner" then
        if G.Show("targets") then G.OpenMap(true) end
        return
    end
    if action=="Seeker controls" then
        N.Behaviour.Toggle(view.frame)
        return
    end
    if control.state=="finished" then return end
    if action=="Pause" then
        listen(true)
        if not r.paused then E.PauseSeeking() end
        paint("paused",{status=L.SK_PAUSED})
        return
    end
    if action=="Resume" then listen(false);poll(true);return end
    if r.paused or not poll(true) then return end
    if action=="Next Group" then X.MoveGroup(1)
    elseif action=="Previous Group" then X.MoveGroup(-1)
    elseif not r.farming then
        if action=="Next" then E.SkipSeeker()
        elseif action=="Next Run" then X.NextRun()
        elseif action=="Find Best" then E.ReassessSeeker() end
    end
    render()
end
function player.started()
    local r=E.seekerRun
    if goalsMet(r) then return L.GOALS_MET end
    if not r.farming and not r.target then return L.SK_WAITING end
    if r.farming and not r.farm then return L.SK_FARM_EMPTY end
    if not view then
        view=N.cue.Create(UIParent)
        control=N.cue.Attach(view,"mixed","running",dispatch)
        if G.AnchorCompass then G.AnchorCompass(control)
        else view.frame:SetPoint("CENTER",UIParent,"TOPLEFT",UIParent:GetWidth()*.763,-UIParent:GetHeight()*.208) end
        G.guidance.controls=control
    end
    control.scope=r.farming and "Kill" or #r.areas>0 and "mixed" or "Gather"
    G.EndMap()
    if G.root then G.root:Hide() end
    view.frame:Show()
    listen(false)
    render()
end
local build=G.BuildMapControls
function G.BuildMapControls()
    build()
    if not adapter then
        adapter=bind(G,N,player)
        G.guidance={ticker=ticker,adapter=adapter,clockwork=N.Clockwork~=nil}
        N.Behaviour.Bind(adapter,player.cancel)
    end
end
