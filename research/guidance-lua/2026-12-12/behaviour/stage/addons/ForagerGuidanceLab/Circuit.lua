-- One traversal of a prepared path from a ranked entry. Only the integrated
-- bench opts in. The preview, pass IDs, leg indices and check store stay intact.
local _,N=...
local C={}
N.Circuit=C

-- The first and last stretches can share a pass. The last one runs in
-- the original direction and stops just before the bookmarked site.
local function remaining(c,index)
    return (index-c.index)*c.direction<0
end

-- A read-only query, also used to enable Next Run. Never mark an
-- unavailable run checked, and never cross the entry boundary twice.
function C.Next(p,now)
    local c=p.circuit
    if c.tail then return end
    local passes=p.navigation.passes
    local id=p.passID
    for _=1,#passes do
        id=id%#passes+1
        local tail=id==c.passID
        local nodes=passes[id].nodes
        local dir=tail and c.direction or 1
        local first=dir==1 and 1 or #nodes
        local last=tail and c.index-dir or #nodes
        for i=first,last,dir do
            if p:Ready(nodes[i].key,now) then return id,i,dir end
        end
        if tail then return end
    end
end

function C.Advance(p,now)
    local id,index,dir=C.Next(p,now)
    if not id then return false end
    local c=p.circuit
    c.tail=id==c.passID
    return c.commit(p,id,index,dir,now)
end

local function advanceAfterPass(p,now)
    if p.phase~="complete" or type(now)~="number" or not (now>-math.huge and now<math.huge) then return false end
    if C.Advance(p,now) then return true end
    p.phase="finished";p.targetKey=nil
    return false
end

local function useful(p,node)
    local c=p.circuit
    if c.visited[node.key] then return false end
    if c.tail then
        local slot=p.navigation.membership[node.key]
        if slot.passID==c.passID and not remaining(c,slot.index) then return false end
    end
    return c.useful(p,node)
end

-- Explicit Find Best may choose a different entry. Keep the sites actually
-- checked or skipped this circuit, even if their cooldown has since expired.
local function commit(p,id,index,dir,now)
    local c=p.circuit
    local old=c.tail
    c.tail=false
    if not c.commit(p,id,index,dir,now) then c.tail=old;return false end
    c.passID,c.index,c.direction=p.passID,p.index,p.direction
    return true
end

function C.Begin(p,entry,now)
    assert(p.mode=="path" and p.phase=="idle" and not p.circuit)
    p.circuit={commit=p.Commit,useful=p.Useful,visited={}}
    p.Continue,p.Useful,p.Commit=advanceAfterPass,useful,commit
    return p:Commit(entry.passID,entry.index,entry.direction,now)
end
