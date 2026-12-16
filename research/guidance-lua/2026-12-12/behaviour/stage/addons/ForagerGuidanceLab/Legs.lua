-- Bench hypothesis. Associate whole creature groups after the herb route is final.
local _,N=...
local E=N.engine
local X={corridor=150,reach=150,fade=.8,arrivalMargin=0,exitMargin=0}
N.Mixed=X
-- Field Kit policy. Standalone historical replays use exact outline crossings.
function X.FieldGuidePolicy()
    X.arrivalMargin,X.exitMargin=40,75
    X.lookAhead=true
end
local function closest(a,b,p)
    local dx,dy=b.x-a.x,b.y-a.y
    local len=dx*dx+dy*dy
    local t=len>0 and math.max(0,math.min(1,((p.x-a.x)*dx+(p.y-a.y)*dy)/len)) or 0
    return (p.x-a.x-t*dx)^2+(p.y-a.y-t*dy)^2,t
end
function X.Attach(plan,work)
    local nav=plan.navigation
    local runs,segments,isolated,stops={},{},{},{}
    for _,pass in ipairs(nav.passes)do
        local legs={}
        for i=1,#pass.nodes-1 do
            legs[i]={}
            segments[#segments+1]={a=pass.nodes[i],b=pass.nodes[i+1],pass=pass.id,leg=i,order=#segments+1}
        end
        runs[pass.id]=legs
        if #pass.nodes==1 then
            isolated[#isolated+1]={pass=pass.id,node=pass.nodes[1]}
        end
    end
    for _,area in ipairs(plan.creatureAreas) do
        -- One vote per recorded location for its closest run. Keep a bend
        -- from splitting a run's votes, then use its closest approach leg.
        local votes,best={}
        for _,member in ipairs(area.members)do
            local nearest,d
            for _,segment in ipairs(segments)do
                if work then work() end
                local distance,along=closest(segment.a,segment.b,member)
                if distance<=X.corridor^2 then
                    local v=votes[segment.pass]
                    if not v then
                        v={key=area.key,pass=segment.pass,votes=0,d=math.huge}
                        votes[segment.pass]=v
                    end
                    if distance<v.d or (distance==v.d and (segment.order<v.order
                        or (segment.order==v.order and along<v.t))) then
                        v.d,v.t,v.order,v.leg=distance,along,segment.order,segment.leg
                    end
                    if not nearest or distance<d then nearest,d=v,distance end
                end
            end
            if nearest then nearest.votes=nearest.votes+1 end
        end
        for _,v in pairs(votes) do
            if work then work() end
            if not best or v.votes>best.votes or (v.votes==best.votes and
                (v.d<best.d or (v.d==best.d and v.order<best.order))) then best=v end
        end
        if best then
            local leg=runs[best.pass][best.leg]
            leg[#leg+1]=best
        else
            -- Keep every existing leg assignment. Only unclaimed groups may
            -- use a single stop, never the line between two runs.
            local owner,d
            for _,stop in ipairs(isolated) do
                for _,member in ipairs(area.members) do
                    if work then work() end
                    local dist=closest(stop.node,stop.node,member)
                    if dist<=X.corridor^2 and (not d or dist<d) then owner,d=stop,dist end
                end
            end
            if owner then
                stops[owner.pass]=owner
                owner[#owner+1]={key=area.key,pass=owner.pass,d=d}
            end
        end
    end
    for _,legs in ipairs(runs)do for _,leg in ipairs(legs)do
        if #leg>1 then
            E.WorkSort(leg,function(a,b)if a.t~=b.t then return a.t<b.t end;return a.key<b.key end,work or function()end)
        end
    end end
    for _,stop in pairs(stops) do
        if #stop>1 then
            E.WorkSort(stop,function(a,b)if a.d~=b.d then return a.d<b.d end;return a.key<b.key end,work or function()end)
        end
    end
    nav.mixedLegs,nav.mixedStops=runs,stops
    return runs
end

local function activeRun()
    local r=E.seekerRun
    if not r or not r.active or r.paused or r.suspended or r.activityPending
        or r.activityRevision~=E.MaterialActivity.revision or E.state.job or E.dead() or E.ghost()
        or E.MapID()~=r.mapID or not E.SeekerPosition(r.mapID,r.width,r.height) then return end
    return r
end
local function activePath(r)
    if not r or r.farming then return end
    local p=r.progress
    if p.mode~="path" or (p.phase~="following" and p.phase~="approach")
        or not E.state.plan or E.state.plan.navigation~=p.navigation then return end
    return r
end

-- Explicit run advance uses the prepared route order. Preserve the current
-- commitment if none of the remaining runs has a ready gathering site.
function X.NextID()
    local r=activePath(activeRun())
    if not r then return end
    local p=r.progress
    local now=E.now()
    if p.circuit then return (N.Circuit.Next(p,now)) end
    for id=p.passID+1,#p.navigation.passes do
        for _,node in ipairs(p.navigation.passes[id].nodes) do
            if p:Ready(node.key,now) then return id end
        end
    end
end

function X.NextRun()
    local id=X.NextID()
    if not id then return false end
    local r=E.seekerRun
    if r.progress.circuit then
        if not N.Circuit.Advance(r.progress,E.now()) then return false end
    elseif not r.progress:Commit(id,1,1,E.now()) then return false end
    r.encounter,r.area,r.creatureCue,r.creatureAim,r.lookahead=nil,nil,nil,nil,nil
    E.TickSeeker(true)
    return true
end
function X.Build(snapshot,options,work)
    local plan=E.PlanModel.Build(snapshot,options,work)
    plan.creatureAreas=E.SeekerModel.Areas(snapshot,options.width,options.height,options.posts,work)
    X.Attach(plan,work)
    return plan
end

local function currentLeg(p)
    local pass=p.mode=="path" and p.phase=="following" and p.passID
    local i=pass and (p.direction==1 and p.index-1 or p.index)
    local runs=p.navigation and p.navigation.mixedLegs
    return i and runs and runs[pass] and runs[pass][i],i
end
-- A check can consume an entire one-site pass before the observer samples
-- it. Carry only that local opportunity into the next approach.
local function opportunities(r,checkedPass)
    local p,s=r.progress,r.encounter
    local stops=p.navigation and p.navigation.mixedStops
    if p.mode=="path" and stops then
        if checkedPass and stops[checkedPass] then return stops[checkedPass] end
        if p.phase=="approach" or p.phase=="finished" then
            if s and s.transfer==p.passID and s.leg[s.index] then return s.leg end
            if p.phase=="approach" then return stops[p.passID] end
        end
    end
    return currentLeg(p)
end
local function activeArea(r,link)
    local area=r.encounterIndex[link.key]
    if area and E.MaterialActivity.Any(area.itemIDs) then return area end
end

-- A group still belongs to one leg. Its first local warning may precede
-- that leg, including while finishing the preceding run. Resolve the next
-- eligible owner on route changes, never by scanning positions each tick.
local function upcoming(r,now,checkedPass)
    local p,s=r.progress,r.encounter
    local c,nav=p.circuit,p.navigation
    if p.phase~="following" and p.phase~="approach" then return end
    if s and s.cue and (s.cue.arrivedAt or s.cue.exit) then
        return s.leg,s.legIndex,s.direction
    end
    local checked=checkedPass and nav.mixedStops and nav.mixedStops[checkedPass]
    if checked and s and s.leg==checked and checked[s.index] then
        return checked,nil,1
    end
    local cache=r.lookahead
    if cache and cache.pass==p.passID and cache.index==p.index and cache.phase==p.phase
        and cache.direction==p.direction and cache.areas==r.areas and cache.revision==r.activityRevision then
        return cache.leg,cache.legIndex,cache.dir
    end
    cache={pass=p.passID,index=p.index,phase=p.phase,direction=p.direction,
        areas=r.areas,revision=r.activityRevision}
    r.lookahead=cache
    local function available(leg)
        if not leg or #leg==0 then return false end
        local spent=r.visitedGroups[leg]
        for i,link in ipairs(leg) do
            if not (spent and spent[i]) and activeArea(r,link) then return true end
        end
    end
    local function find(id,index,dir,following,tail)
        local stop=nav.mixedStops and nav.mixedStops[id]
        if available(stop) then return stop,nil,1 end
        local nodes=nav.passes[id].nodes
        local last=tail and c.index-dir or (dir==1 and #nodes or 1)
        for i=following and index or index+dir,last,dir do
            local n=dir==1 and i-1 or i
            local leg=nav.mixedLegs[id][n]
            if available(leg) and p:Ready(nodes[i].key,now) then return leg,n,dir end
        end
    end
    cache.leg,cache.legIndex,cache.dir=find(p.passID,p.index,p.direction,p.phase=="following",c.tail)
    if not cache.leg then
        local id,index,dir=N.Circuit.Next(p,now)
        if id then cache.leg,cache.legIndex,cache.dir=find(id,index,dir,false,id==c.passID) end
    end
    return cache.leg,cache.legIndex,cache.dir
end

-- A step is relative to travel order. A deliberate selection can bring
-- back a departed group. Passive progression cannot do so.
function X.GroupIndex(step)
    if step~=1 and step~=-1 then return end
    local r=activeRun()
    if r and r.farming then return N.Kill.Index(r,step) end
    r=activePath(r)
    local s=r and r.encounter
    if not s or r.encounterAreas~=r.areas then return end
    if r.progress.circuit and X.lookAhead then
        if s.leg~=upcoming(r,E.now()) then return end
    elseif s.leg~=opportunities(r) or (not s.leg.node and s.direction~=r.progress.direction) then return end
    local delta=step*s.direction
    local index=s.index+delta
    while s.leg[index] do
        if activeArea(r,s.leg[index]) then return index end
        index=index+delta
    end
end
function X.MoveGroup(step)
    local index=X.GroupIndex(step)
    if not index then return false end
    local r=E.seekerRun
    if r.farming then return N.Kill.Move(r,index) end
    local s=r.encounter
    if s.leg[s.index] and (step==1 or s.cue and (s.cue.arrivedAt or s.cue.exit)) then
        s.spent[s.index]=true
    end
    s.index,s.cue,s.spent[index]=index,nil,nil
    -- Reproject the last sample only. No herb check or route resolution.
    X.Tick(r,E.now())
    E.DrawSeeker()
    return true
end
function X.Enabled(action)
    if action=="Next Run" then return X.NextID()~=nil end
    if action=="Next Group" then return X.GroupIndex(1)~=nil end
    if action=="Previous Group" then return X.GroupIndex(-1)~=nil end
    return true
end

-- Only the outer cue and local reminders belong to this observer.
function X.Tick(r,now,checkedPass)
    local p=r.progress
    r.area,r.creatureCue,r.creatureAim=nil,nil,nil
    if r.activityPending then return end
    if r.encounterAreas~=r.areas then
        r.encounterAreas=r.areas;r.encounterIndex={}
        for _,a in ipairs(r.areas)do r.encounterIndex[a.key]=a end
    end
    local ahead=p.circuit and X.lookAhead
    local leg,legIndex,direction
    if ahead then
        if #r.areas==0 then r.encounter=nil;r.lookahead=nil;return end
        r.visitedGroups=r.visitedGroups or {}
        leg,legIndex,direction=upcoming(r,now,checkedPass)
    else
        leg,legIndex=opportunities(r,checkedPass)
    end
    if not leg or #leg==0 then r.encounter=nil;return end
    local s=r.encounter
    direction=direction or (leg.node and 1 or p.direction)
    if not s or s.leg~=leg or s.direction~=direction then
        s={leg=leg,legIndex=legIndex,direction=direction,index=direction==1 and 1 or #leg,
            spent=ahead and r.visitedGroups[leg] or {}}
        if ahead then r.visitedGroups[leg]=s.spent end
        r.encounter=s
    end
    if leg.node and checkedPass==leg.pass then s.transfer=p.passID end
    local outside=not ahead and leg.node and E.SeekerModel.Distance(leg.node,r.position)>X.reach
    if outside then
        -- Outside the departure window, finish an arrival but never start
        -- a new bearing. A bypass stays spent even if the player turns back.
        local cue=s.cue
        if not (cue and (cue.arrivedAt or cue.exit)) then
            if s.transfer or (cue and cue.shown) then s.index=#leg+1;s.cue=nil end
            return
        end
    end
    while leg[s.index] do
        local link=leg[s.index]
        local area=not s.spent[s.index] and activeArea(r,link)
        if area then
            local distance,point=E.SeekerModel.AreaDistance(area,r.position)
            local cue=s.cue
            -- Filtering can replace the footprint of the same group. A
            -- departure in progress must still finish before advancing.
            if not cue then cue={area=area};s.cue=cue else cue.area=area end
            -- An optional diversion is close enough before the player has to
            -- cross a particular footprint edge. Give them room to roam.
            local margin=cue.arrivedAt and X.exitMargin or X.arrivalMargin
            -- Picking up a leg already in the outer margin should still give
            -- a brief direction cue. Crossing the footprint itself is immediate.
            if not cue.shown and not cue.arrivedAt and distance>0 and distance<=X.arrivalMargin then
                cue.introUntil=now+.6
            end
            if not cue.exit and (distance==0 or distance<=margin and now>=(cue.introUntil or 0)) then
                cue.arrivedAt=cue.arrivedAt or now
                cue.introUntil=nil
                cue.depth=1
                r.area,r.creatureCue=area,cue
                return
            elseif not cue.exit and not cue.arrivedAt then
                if distance<=X.reach then
                    cue.shown=true
                    -- Reserve the last gap for the target card appearing.
                    local fill=X.lookAhead and .94 or .45
                    cue.depth=fill*math.min(1,(X.reach-distance)/(X.reach-X.arrivalMargin))
                    r.area,r.creatureCue,r.creatureAim=area,cue,point
                    return
                end
                -- A bypassed group must not block the rest of the leg.
                -- Never retire one just because it has yet to come into range.
                if not cue.shown then return end
                if not leg.node and (not ahead or leg==currentLeg(p)) then
                    local nodes=p.navigation.passes[p.passID].nodes
                    local _,along=closest(nodes[legIndex],nodes[legIndex+1],r.position)
                    if (along-link.t)*s.direction<=0 then return end
                end
            else
                -- Retract in place on departure. Never steer back into the group.
                cue.exit=cue.exit or now;cue.arrivedAt=nil
                local left=1-(now-cue.exit)/X.fade
                if left>0 then
                    cue.depth,cue.opacity=left,left
                    r.creatureCue=cue
                    return
                end
            end
            s.spent[s.index]=true
        end
        s.index=s.index+s.direction;s.cue=nil
        if outside then s.index=#leg+1;return end
    end
    if ahead then r.lookahead=nil end
end
