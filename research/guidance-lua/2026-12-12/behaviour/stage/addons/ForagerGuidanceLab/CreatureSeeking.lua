-- Stable creature-only farming. Preparation and explicit decisions only;
-- movement never ranks candidates or infers population depletion.
local _,N=...
local NS=N.engine
local F={reach=700,support=3,densityCap=12,travelScale=1200,stayMargin=1.15};NS.CreatureSeeking=F
local function noop()end
local function d2(a,b)return (a.x-b.x)^2+(a.y-b.y)^2 end
function F.Needs(selections,flags)
    local needs={}
    for _,s in ipairs(selections or {}) do if flags[s.itemID]~=false then
        if s.method~="drop" and s.method~="skinning" then return nil end
        needs[s.itemID]=true
    end end
    return next(needs) and needs or nil
end

-- Nearest supported access for a missing material is a modest tie influence.
-- A k-d tree avoids scanning every population for every candidate. All anchors
-- still belong to recorded positions; no midpoint or synthetic destination.
local function tree(points,depth,work)
    if #points==0 then return end
    work();local axis=depth%2==0 and "x" or "y"
    NS.WorkSort(points,function(a,b)return a[axis]==b[axis] and a.key<b.key or a[axis]<b[axis] end,work)
    local mid=math.floor(#points/2)+1;local left,right={},{}
    for i,p in ipairs(points) do work();if i<mid then left[#left+1]=p elseif i>mid then right[#right+1]=p end end
    return {p=points[mid],axis=axis,left=tree(left,depth+1,work),right=tree(right,depth+1,work)}
end
local function nearest(t,p,best,work)
    if not t then return best end
    work();best=math.min(best,d2(t.p,p));local delta=p[t.axis]-t.p[t.axis]
    local first,second=t.left,t.right;if delta>0 then first,second=second,first end
    best=nearest(first,p,best,work)
    if delta*delta<best then best=nearest(second,p,best,work) end
    return best
end
function F.Prepare(areas,selections,flags,work)
    work=work or noop;local needs=F.Needs(selections,flags);if not needs then return end
    local model=NS.CreatureCoverage.Prepare(areas,needs,F.reach,work)
    model.areas=areas;model.needs=needs;model.byKey={}
    local trees={}
    for _,id in ipairs(model.needIDs) do
        local supported,fallback={},{}
        for _,p in ipairs(model.points) do
            work();local n=p.byMaterial[id].positions
            if n>=F.support then supported[#supported+1]=p end
            if n>0 then fallback[#fallback+1]=p end
        end
        trees[id]={root=tree(#supported>0 and supported or fallback,0,work),supported=#supported>0}
    end
    for _,p in ipairs(model.points) do
        work();p.utility=0;p.nearbyAccess={};p.onward=nil
        for _,id in ipairs(model.needIDs) do
            work();local n=p.byMaterial[id].positions
            if n>0 then
                local localValue=math.min(1,n/F.support)+.25*math.min(n,F.densityCap)/F.densityCap
                local spread=p.byMaterial[id].meanDistance/F.reach
                p.utility=p.utility+localValue*(1-.1*math.min(1,spread))
            elseif trees[id].root then
                local distance=math.sqrt(nearest(trees[id].root,p,math.huge,work))
                p.nearbyAccess[id]=distance
                p.utility=p.utility+.15/(1+distance/F.reach)
                if trees[id].supported and (not p.onward or distance<p.onward) then p.onward=distance;p.onwardItem=id end
            end
        end
        model.byKey[p.key]=p
    end
    return model
end
function F.ForRun(areas,selections,flags,nodes,work)
    work=work or noop
    -- Presence/eligibility, never Ready(): cooldown and route exhaustion do
    -- not turn node-led play into creature-only farming.
    for _,node in pairs(nodes or {}) do for id in pairs(node.itemIDs or {}) do
        work();if flags[id]~=false then return end
    end end
    return F.Prepare(areas,selections,flags,work)
end
local function journey(p,position)return math.sqrt(d2(p,position))+(p.onward or 0) end
local function score(p,position)return p.utility/(1+journey(p,position)/F.travelScale) end
local function better(p,s,best,bestScore)
    if not best or s>bestScore+.000001 then return true end
    if math.abs(s-bestScore)>.000001 then return false end
    if (p.onward or 0)~=(best.onward or 0) then return (p.onward or 0)<(best.onward or 0) end
    return p.key<best.key
end
local function betterOnward(model,current,alternative,position)
    if not current.onward or not alternative.onward or alternative.utility<current.utility*.9 then return false end
    for _,id in ipairs(model.needIDs) do
        if (current.byMaterial[id].positions>0)~=(alternative.byMaterial[id].positions>0) then return false end
    end
    return current.onward-alternative.onward>=math.max(100,current.onward*.15)
        and journey(alternative,position)<=journey(current,position)*1.05
end
function F.Select(model,position,held,reason,work)
    if not model then return end
    work=work or noop
    local old=held and held.point
    local current=old and model.byKey[old.key]
    -- A completed-only anchor may disappear while its nearby farming pocket
    -- remains useful. Re-anchor locally without treating that as relocation.
    if old and not current then
        local bestDistance=math.huge
        for _,p in ipairs(model.points) do
            work();local d=d2(p,old);local shared=false
            for key in pairs(p.areaKeys) do if (held.blobKeys or old.areaKeys)[key] then shared=true;break end end
            if shared and d<=F.reach^2 and (d<bestDistance or d==bestDistance and p.key<current.key) then current=p;bestDistance=d end
        end
    end
    local best,bestScore=nil,-math.huge
    for _,p in ipairs(model.points) do
        work()
        -- Next advances to a different useful blob. Local access points are
        -- ways into a population, never a checklist of entities/pockets in it.
        local sameBlob=false
        if old then for key in pairs(p.areaKeys) do
            work();if (held.blobKeys or old.areaKeys)[key] then sameBlob=true;break end
        end end
        if reason~="reassess" or not old or not sameBlob then
            local s=score(p,position);if better(p,s,best,bestScore) then best,bestScore=p,s end
        end
    end
    local stayed=false
    if current and (not best or reason~="reassess" and bestScore<=score(current,position)*F.stayMargin
        and not betterOnward(model,current,best,position)) then best=current;stayed=true end
    if not best then return end
    if old and best.key==old.key then stayed=true end
    local area=NS.CreatureBlobs.LocalArea(model.areas,best,model.reach,model.needs,work)
    area.roamAnchor=best;area.roamRadius=model.reach
    return {model=model,point=best,area=area,blobKeys=area.blobKeys,score=score(best,position),changed=not stayed,reason=reason}
end
