-- Pure choices over prepared data. Called on explicit actions, not each frame.
local _,N=...
local NS=N.engine
local M={};NS.SeekerModel=M
local function distance(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
M.Distance=distance
function M.Rank(progress,position,now)
    local best,current
    for _,pass in ipairs(progress.navigation.passes) do
        for _,direction in ipairs({1,-1}) do
            local ready,priority,tail,last,eligible=0,0,nil,nil,0
            local first,finish,step=#pass.nodes,1,-1
            if direction==-1 then first,finish,step=1,#pass.nodes,1 end
            for i=first,finish,step do
                local node=pass.nodes[i]
                if progress:Useful(node) then eligible=eligible+1 end
                if progress:Ready(node.key,now) then
                    ready=ready+1;priority=priority+(progress:Priority(node) and 1 or 0)
                    if not tail then tail=i;eligible=1 end;last=i
                end
                local same=pass.id==progress.passID
                -- Explicit reassessment may choose another run, but must not
                -- rewind the current pass over already traversed positions.
                local allowed=not same or (not progress.completed[pass.id] and direction==progress.direction and
                    (direction==1 and i>=progress.index or direction==-1 and i<=progress.index))
                if ready>0 and last==i and allowed then
                    local travel=math.abs(pass.distanceAt[tail]-pass.distanceAt[i])
                    local fraction=ready/eligible
                    local score=(ready+priority)*fraction/(150+distance(position,node)+travel)
                    local candidate={passID=pass.id,index=i,direction=direction,score=score}
                    if not best or score>best.score then best=candidate end
                end
            end
        end
        if pass.id==progress.passID and not progress.completed[pass.id] then
            local node=progress:Target(now)
            if node then
                local ready,priority,tail,eligible,tailEligible=0,0,progress.index,0,0
                local finish=progress.direction==1 and #pass.nodes or 1
                for i=progress.index,finish,progress.direction do
                    local n=pass.nodes[i]
                    if progress:Useful(n) then eligible=eligible+1 end
                    if progress:Ready(n.key,now) then ready=ready+1;priority=priority+(progress:Priority(n) and 1 or 0);tail=i;tailEligible=eligible end
                end
                current={passID=pass.id,index=progress.index,direction=progress.direction,
                    score=(ready+priority)*(ready/tailEligible)/(150+distance(position,node)+math.abs(pass.distanceAt[tail]-pass.distanceAt[progress.index]))}
            end
        end
    end
    -- Ten percent hysteresis applies only on a requested reassessment.
    if current and (not best or best.score<=current.score*1.1) then return current,false end
    return best,best~=nil
end
function M.Areas(snapshot,width,height,posts,work)
    return NS.CreatureBlobs.Build(snapshot,width,height,posts,work)
end
function M.AreaDistance(area,position,distanceOnly)
    if area.cells then
        -- Prepared footprints are immutable; replacement identity invalidates
        -- this one-entry cache. Facing/arrival timers do not change geometry.
        local c=area.distanceCache
        if not c or c.x~=position.x or c.y~=position.y then
            local d,p=NS.CreatureBlobs.Distance(area,position)
            c={x=position.x,y=position.y,d=d,point=p and {x=p.x,y=p.y}};area.distanceCache=c
        end
        return c.d,not distanceOnly and c.point or nil
    end
    return math.max(0,distance(area,position)-area.radius),area
end
function M.Area(areas,position,held)
    local best,bestDistance=nil,math.huge
    for _,a in ipairs(areas) do local d=M.AreaDistance(a,position,true)
        if d<bestDistance then best,bestDistance=a,d end
    end
    if held and M.AreaDistance(held,position,true)<=bestDistance+100 then return held end
    return best
end
-- Arrival is a visual acknowledgement, not a creature visit/depletion record.
function M.CreatureCue(cue,area,position,now)
    if not area then return nil end
    if not cue or cue.area~=area then cue={area=area} end
    local d=M.AreaDistance(area,position,true)
    if cue.arrivedAt then
        if area.roamAnchor then d=math.max(0,distance(area.roamAnchor,position)-area.roamRadius) end
        if d>75 then
            cue.leavingAt=cue.leavingAt or now
            if now-cue.leavingAt>=2 then cue.arrivedAt=nil;cue.leavingAt=nil end
        else cue.leavingAt=nil end
    elseif d<=0 then cue.arrivedAt=now end
    cue.depth=cue.arrivedAt and 1 or math.max(0,math.min(1,(150-d)/150))
    -- Brief full-red acknowledgement, then fade to a quiet warm pale ring.
    cue.pale=cue.arrivedAt and math.max(0,math.min(1,(now-cue.arrivedAt-0.6)/0.8)) or 0
    return cue
end
-- Map-local X points east and Y south; player facing increases towards west.
function M.Direction(position,target,facing)
    local dx,dy=target.x-position.x,position.y-target.y
    local d=math.sqrt(dx*dx+dy*dy);if d==0 then return 0,1 end
    local c,s=math.cos(facing),math.sin(facing)
    return (dx*c+dy*s)/d,(-dx*s+dy*c)/d
end
