local _,N=...
local NS=N.engine
local GetTime,UnitIsDeadOrGhost,UnitIsGhost=NS.now,NS.dead,NS.ghost
local M,L=NS.SeekerModel,NS.L
local A,F=NS.MaterialActivity,NS.CreatureSeeking
local function settings()
    local db=NS.settings
    db.seeker=type(db.seeker)=="table" and db.seeker or {}
    local o=db.seeker
    o.mode=o.mode=="path" and "path" or "nearest";o.scope=o.scope=="posts" and "posts" or "zone"
    o.radius=math.max(5,math.min(200,tonumber(o.radius) or 20))
    o.cooldown=math.max(30,math.min(1800,tonumber(o.cooldown) or 600))
    return o
end
NS.SeekerSettings=settings
function NS.SeekerPosition(mapID,width,height)
    if NS.MapID()~=mapID then return end
    local p=C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID,"player")
    if not p then return end
    local x,y=p:GetXY()
    if type(x)~="number" or type(y)~="number" or x~=x or y~=y or x<0 or y<0 or x>1 or y>1 then return end
    return {x=x*width,y=y*height}
end
local function alive()
    return {dead=not not UnitIsDeadOrGhost("player"),ghost=not not UnitIsGhost("player")}
end
function NS.StopSeeking(reason)
    local run=NS.seekerRun
    if run then run.active=false;run.status=reason or L.SK_STOPPED;run.activityUpdate=nil end
    if NS.seekerArrow then NS.seekerArrow:SetScript("OnUpdate",nil) end
    if NS.activityWorker then NS.activityWorker:SetScript("OnUpdate",nil) end
    if NS.DrawSeeker then NS.DrawSeeker() end
    if NS.SeekerMessage then NS.SeekerMessage(reason or L.SK_STOPPED) end
end
local function refreshActivity(r,reason)
    reason=reason or "activity"
    r.activityRevision=A.revision;r.nextSearch=0;r.areaAt=0;r.areaError=nil
    local flags={};for id,value in pairs(NS.settings.tracking or {}) do flags[id]=value end
    local revision=r.activityRevision
    local held=r.area or r.activityHeld;local cue=r.creatureCue or r.activityCue
    local farm=r.farm or r.activityFarm;local oldAreas=r.areas;local oldModel=r.farmModel
    local position=NS.SeekerPosition(r.mapID,r.width,r.height)
    r.areaGeneration=(r.areaGeneration or 0)+1;local generation=r.areaGeneration
    r.activityHeld=held;r.activityCue=cue
    r.activityFarm=farm;r.activityPending=true
    local mapShown=NS.mapView and NS.mapView.activeCreatureRun==r
    r.areas={};r.area=nil;r.farm=nil;r.creatureCue=nil;r.creatureAim=nil;r.glow=nil
    if mapShown then NS.DrawCreatureMap(r.areas,r.mapID) end
    local job=coroutine.create(function()
        local work=NS.FrameWork.Checkpoint(1024)
        local areas=reason=="reassess" and oldAreas or NS.CreatureBlobs.Filter(r.baseAreas,function(id)return flags[id]~=false end,work)
        local model=reason=="reassess" and oldModel or F.ForRun(areas,r.selections,flags,r.progress.nodes,work)
        return {areas=areas,model=model,farm=model and N.Kill.Prepare(model,position,farm,reason,work)}
    end)
    NS.activityWorker=NS.activityWorker or CreateFrame("Frame",nil,UIParent)
    r.activityUpdate=function(self)
        if NS.seekerRun~=r or not r.active or A.revision~=revision or r.areaGeneration~=generation or NS.MapID()~=r.mapID then self:SetScript("OnUpdate",nil);r.activityUpdate=nil;return end
        local actor=alive()
        if r.paused or actor.dead or actor.ghost or not NS.SeekerPosition(r.mapID,r.width,r.height) then return end
        local ok,result,resumed=NS.FrameWork.Resume(job)
        if not resumed then return end
        if not ok then self:SetScript("OnUpdate",nil);r.activityUpdate=nil;NS.lastError=tostring(result);r.areaError=true;r.activityPending=false;return end
        if coroutine.status(job)~="dead" then return end
        self:SetScript("OnUpdate",nil);r.activityUpdate=nil
        r.areas=result.areas;r.farmModel=result.model;r.farm=result.farm;r.farming=result.model~=nil
        r.activityPending=false
        if r.farming then
            r.area=r.farm and r.farm.area
            if r.area and cue and farm and not r.farm.changed then cue.area=r.area;r.creatureCue=cue end
        else for _,area in ipairs(result.areas) do
            if held and area.key==held.key then
                r.area=area
                if cue then cue.area=area;r.creatureCue=cue end
                break
            end
        end end
        r.activityHeld=nil;r.activityCue=nil;r.activityFarm=nil;r.areaAt=0
        if NS.mapView and NS.mapView.activeCreatureRun==r then
            local limited=NS.DrawCreatureMap(result.areas,r.mapID)
            if NS.mapBar then NS.mapBar.title:SetText(NS.CreatureSummary(result.areas,limited)) end
        end
        NS.TickSeeker(true)
    end
    NS.activityWorker:SetScript("OnUpdate",r.activityUpdate)
end
function NS.ReassessSeeker()
    local r=NS.seekerRun;if not r or not r.active or r.paused then return end
    local actor=alive();if actor.dead or actor.ghost then return end
    local pos=NS.SeekerPosition(r.mapID,r.width,r.height);if not pos then return end
    if r.activityRevision~=A.revision then NS.TickSeeker(true);return end
    if r.activityPending then return end
    if r.farming then refreshActivity(r,"reassess");NS.DrawSeeker();return end
    local now=GetTime();local p=r.progress
    if p.mode=="nearest" then p:SelectNearest(pos,now,true)
    else
        local choice,changed=M.Rank(p,pos,now)
        if choice and (changed or not p:Target(now)) then p:Commit(choice.passID,choice.index,choice.direction,now) end
    end
    r.area=nil;r.areaAt=0;r.nextSearch=now+2;NS.TickSeeker(true)
end
function NS.SkipSeeker()
    local r=NS.seekerRun;if not r or not r.active or r.paused then return end
    if not NS.SeekerPosition(r.mapID,r.width,r.height) then return end
    if r.progress:Check(GetTime(),alive(),"skipped") then r.nextSearch=0;NS.TickSeeker(true) end
end
function NS.PauseSeeking()
    local r=NS.seekerRun;if not r or not r.active then return end
    if r.paused then
        r.progress:Resume(GetTime());r.paused=false
        if r.activityUpdate and NS.activityWorker then NS.activityWorker:SetScript("OnUpdate",r.activityUpdate) end
        NS.RunSeekerUpdates();NS.TickSeeker(true)
    else
        r.progress:Pause();r.paused=true;r.status=L.SK_PAUSED;NS.seekerArrow:SetScript("OnUpdate",nil)
        if NS.activityWorker then NS.activityWorker:SetScript("OnUpdate",nil) end
        NS.DrawSeeker()
    end
    NS.RefreshSeekerControls()
end
function NS.TickSeeker(manual)
    local r=NS.seekerRun;if not r or not r.active or r.paused then return end
    if NS.MapID()~=r.mapID then NS.Invalidate();return end
    local now=GetTime();local p=r.progress;local o=settings()
    p:SetCooldown(o.cooldown)
    local pos=NS.SeekerPosition(r.mapID,r.width,r.height);local actor=alive()
    r.position=pos
    if not pos or actor.dead or actor.ghost then
        r.suspended=true;r.status=pos and L.SK_DEAD or L.SK_POSITION;NS.DrawSeeker();return
    end
    r.suspended=false
    if r.activityRevision~=A.revision then refreshActivity(r) end
    local target,checkedPass
    if r.farming or (r.activityPending and F.Needs(r.selections,NS.settings.tracking)) then
        r.encounter=nil
    else
    if p.mode=="path" then p:Target(now) end
    if p.mode=="nearest" then
        if not p:Target(now) and now>=(r.nextSearch or 0) then p:SelectNearest(pos,now);r.nextSearch=now+2 end
    elseif p.phase=="complete" then p:Continue(now) end
    target=p:Target(now)
    -- At most one arrival per update. Crossing/abandoning a pass is not a check.
    if target and not manual and M.Distance(pos,target)<=o.radius then
        if p.phase=="approach" then p:Join(now) end
        if p:Check(now,actor) then checkedPass=p.passID end
        r.nextSearch=0
        if p.mode=="nearest" then p:SelectNearest(pos,now);r.nextSearch=now+2 end
        if p.mode=="path" and p.phase=="complete" then p:Continue(now) end
        target=p:Target(now)
    end
    end
    r.target=target;r.heading=nil
    if target and p.mode=="path" then
        r.heading=target
        if p.phase=="following" then
            local pass=p.navigation.passes[p.passID];local finish=p.direction==1 and #pass.nodes or 1
            for i=p.index,finish,p.direction do
                if p:Useful(pass.nodes[i]) then
                    r.heading=pass.nodes[i]
                    if math.abs(pass.distanceAt[i]-pass.distanceAt[p.index])>=120 then break end
                end
            end
        end
    end
    if p.navigation and p.navigation.mixedLegs and not r.farming then N.Mixed.Tick(r,now,checkedPass)
    elseif p.mode=="path" and p.phase=="approach" and not r.farming then
        r.area,r.creatureCue,r.creatureAim=nil,nil,nil
    else
    if not r.farming and now>=(r.areaAt or 0) then r.area=M.Area(r.areas,pos,r.area);r.areaAt=now+1 end
    if r.creatureCue and r.creatureCue.area~=r.area then r.glow=nil end
    r.creatureCue=M.CreatureCue(r.creatureCue,r.area,pos,now)
    if r.area then local _,point=M.AreaDistance(r.area,pos);r.creatureAim=point else r.creatureAim=nil end
    end
    r.status=target and (p.mode=="nearest" and L.SK_NEAREST or p.phase=="approach" and L.SK_TRANSFER or L.SK_FOLLOWING)
        or (p.circuit and p.phase=="finished" and L.SK_CIRCUIT or #r.areas>0 and L.SK_CREATURES or p.mode=="path" and L.SK_FINISHED or L.SK_WAITING)
    if r.farming then
        r.status=r.area and (r.creatureCue.arrivedAt and L.SK_FARM_STAY or L.SK_FARM_APPROACH) or L.SK_FARM_EMPTY

    end
    if r.activityPending and not target then r.status=L.TR_LOADING end
    if r.areaError then r.status=L.TR_ERROR end
    NS.DrawSeeker()
end
function NS.RunSeekerUpdates()
    NS.seekerArrow:SetScript("OnUpdate",function(_,elapsed)
        local r=NS.seekerRun;if not r or not r.active or r.paused then return end
        r.elapsed=(r.elapsed or 0)+elapsed;r.paint=(r.paint or 0)+elapsed
        if r.elapsed>=0.2 then r.elapsed=0;NS.TickSeeker()
        elseif r.paint>=0.05 then NS.DrawSeeker() end
        if r.paint>=0.05 then r.paint=0 end
    end)
end
function NS.StartSeeking()
    if NS.state.job then NS.SeekerMessage(L.TR_LOADING);return end
    local o=settings();local snapshot=NS.state.snapshot
    if not snapshot or snapshot.mapID~=NS.MapID() then
        if o.mode=="path" then NS.SeekerMessage(L.SK_NEED_PLAN);return end
        NS.panel:Show();NS.Build(function()NS.StartSeeking() end);return
    end
    local width,height=NS.ZoneSize(snapshot.mapID)
    if not width then NS.SeekerMessage(L.TR_PLAN_SCALE);return end
    local position=NS.SeekerPosition(snapshot.mapID,width,height)
    if not position then NS.SeekerMessage(L.SK_POSITION);return end
    local plan=NS.state.plan
    if o.mode=="path" and (not plan or not plan.navigation or plan.mapID~=snapshot.mapID) then NS.SeekerMessage(L.SK_NEED_PLAN);return end
    NS.StopSeeking();NS.CreateSeekerArrow()
    NS.MaterialLabels.Retain(NS.settings.selections)
    NS.seekerChecks=NS.seekerChecks or {}
    local mode,scope=o.mode,o.scope
    local posts
    if mode=="path" or scope=="posts" then
        posts={};for i,p in ipairs(NS.Posts()) do posts[i]={x=p.x,y=p.y,radius=p.radius} end
    end
    NS.seekerWorker=NS.seekerWorker or CreateFrame("Frame",nil,UIParent)
    NS.seekerWorker.status=NS.seekerControls.status
    NS.SeekerMessage(L.TR_LOADING)
    local activityRevision=A.revision
    local activityFlags={};for id,value in pairs(NS.settings.tracking or {}) do activityFlags[id]=value end
    local selections={};for i,s in ipairs(NS.settings.selections) do selections[i]={itemID=s.itemID,method=s.method,provider=s.provider} end
    NS.Work(function(work)
        local progress=mode=="path" and NS.SeekerProgress.NewPath(plan.navigation,o.cooldown,NS.seekerChecks)
            or NS.SeekerProgress.NewNearest(snapshot,{width=width,height=height,scope=scope,posts=posts,cooldown=o.cooldown,checks=NS.seekerChecks},work)
        progress:SetActivity(A.Active,NS.settings.priority)
        local areas=mode=="path" and plan.creatureAreas or M.Areas(snapshot,width,height,posts,work)
        local filtered=NS.CreatureBlobs.Filter(areas,function(id)return activityFlags[id]~=false end,work)
        local model=F.ForRun(filtered,selections,activityFlags,progress.nodes,work)
        return {progress=progress,baseAreas=areas,areas=filtered,model=model,
            farm=model and N.Kill.Prepare(model,position,nil,"start",work)}
    end,function(result)
        -- Position may have changed while preparing; only explicit Start joins.
        local pos=NS.SeekerPosition(snapshot.mapID,width,height)
        if not pos then result.progress:Invalidate("position");NS.SeekerMessage(L.SK_POSITION);return end
        NS.state.progress=result.progress
        NS.seekerRun={active=true,progress=result.progress,mapID=snapshot.mapID,width=width,height=height,
            areas=result.areas,baseAreas=result.baseAreas,activityRevision=activityRevision,position=pos,
            selections=selections,farmModel=result.model,farming=result.model~=nil,farm=result.farm,area=result.farm and result.farm.area}
        if mode=="path" and NS.state.joinFromPosition and not result.model then
            local entry=M.Rank(result.progress,pos,GetTime())
            if entry then N.Circuit.Begin(result.progress,entry,GetTime()) end
        elseif mode=="path" then
            for _,pass in ipairs(plan.navigation.passes) do
                if result.progress:Health(pass.id,GetTime()).ready>0 then result.progress:Commit(pass.id,1,1,GetTime());break end
            end
        else result.progress:SelectNearest(pos,GetTime()) end
        NS.seekerArrow:Show();NS.RunSeekerUpdates();NS.TickSeeker(true);NS.RefreshSeekerControls()
    end,NS.seekerWorker,1024)
end
function NS.SeekerClick(button,control)
    if control then
        if button=="RightButton" then
            if NS.state.snapshot then NS.OpenPlanning() else NS.OpenSeekerControls();NS.SeekerMessage(L.SK_BUILD_FIRST) end
        else NS.OpenSeekerControls() end
    elseif button=="RightButton" then NS.ReassessSeeker()
    else NS.SkipSeeker() end
end
