-- Read one controller sample. This module never selects, checks or advances a site.
local _,N=...
local model=N.engine.SeekerModel
local now=N.now or N.engine.now
local function finite(v)
    return type(v)=="number" and v>-math.huge and v<math.huge
end
local function point(p)
    return p and finite(p.x) and finite(p.y)
end
local function bearing(p,q,facing)
    if not point(q) or (q.x==p.x and q.y==p.y) then return end
    local x,y=model.Direction(p,q,facing)
    local degrees=math.deg(math.acos(math.max(-1,math.min(1,y))))
    return (x<0 and 360-degrees or degrees)%360
end
function N.ProjectCompass(out,r,facing)
    out.status=r and r.status or nil
    out.target,out.run,out.onRun,out.yards=nil,nil,nil,nil
    out.item,out.nearby,out.closeness,out.opacity,out.mob=nil,nil,nil,nil,nil
    if not r or not r.active or r.paused or r.suspended
        or not point(r.position) or not finite(facing) then
        out.readout=nil
        return false
    end
    local cue=r.creatureCue
    if cue and cue.depth and (cue.area==r.area or cue.exit) then
        out.closeness,out.opacity=cue.depth*100,cue.opacity
        if r.creatureAim and not cue.arrivedAt then out.mob=bearing(r.position,r.creatureAim,facing) end
    end
    -- A mixed run can have an arrived area while no gathering site is ready.
    N.ReadMaterials(out,r,now())
    if r.farming then
        if out.mob then
            out.yards=math.floor(model.AreaDistance(r.area,r.position,true)+.5)
        end
        return out.mob~=nil
    end
    if not point(r.target) then return false end
    local p,t=r.position,r.target
    out.yards=math.floor(model.Distance(p,t)+.5)
    out.target=bearing(p,t,facing)
    if r.progress and r.progress.mode=="path" then
        out.run=r.heading==t and out.target or bearing(p,r.heading,facing)
        out.onRun=out.run~=nil and r.progress.phase=="following"
    end
    return true
end
