-- Creature-only destinations. Keep the controller's initial usefulness
-- ranking, but navigate one filtered population at a time. No herb pass.
local _,N=...
local E=N.engine
local K={}
N.Kill=K

function K.Prepare(model,pos,held,reason,work)
    local farm=E.CreatureSeeking.Select(model,pos,held,reason,work)
    if not farm then return end
    local order={}
    local previous=held and held.order and held.origin
    local origin=previous or pos
    local first=previous and held.first or farm.point.areaKeys
    for _,area in ipairs(model.areas) do
        work()
        order[#order+1]={area=area,first=first[area.key] or false,
            distance=E.SeekerModel.AreaDistance(area,origin,true)}
    end
    E.WorkSort(order,function(a,b)
        if a.first~=b.first then return a.first end
        if a.distance~=b.distance then return a.distance<b.distance end
        return a.area.key<b.area.key
    end,work)
    if #order==0 then return end
    farm.order,farm.origin,farm.first=order,origin,first
    -- Keep an explicit choice through a filter refresh while it still exists.
    local key=previous and held.area.key
    local index=1
    for i,entry in ipairs(order) do
        work()
        if entry.area.key==key then index=i;break end
        if farm.point.areaKeys[entry.area.key] then index=i end
    end
    farm.index,farm.area=index,order[index].area
    farm.changed=not previous or farm.area.key~=key
    return farm
end

function K.Index(r,step)
    local farm=r.farm
    if not farm or r.area~=farm.area then return end
    local nextIndex=farm.index+step
    if farm.order[nextIndex] then return nextIndex end
end

function K.Move(r,index)
    local farm=r.farm
    farm.index,farm.area=index,farm.order[index].area
    r.area,r.creatureCue,r.creatureAim,r.glow=farm.area,nil,nil,nil
    E.TickSeeker(true)
    return true
end
