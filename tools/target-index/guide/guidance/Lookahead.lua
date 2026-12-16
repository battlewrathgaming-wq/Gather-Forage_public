-- Only the controller commits or checks a site. This cursor borrows the
-- controller's eligibility and transfer rules without modifying progress.
local _,G,N=...
local A={}
N.Lookahead=A
local function Ready(cursor,key,now)
    local p=cursor.progress
    local node=p.nodes[key]
    local stampKey=node.checkKey or key
    if stampKey==cursor.first or stampKey==cursor.second then return false end
    if p:Ready(key,now) then return true end
    local stamp=p.checks[stampKey]
    if stamp and stamp.at+p.cooldown>now then
        cursor.expires=math.min(cursor.expires,stamp.at+p.cooldown)
    end
    return false
end
local function step(c,now)
    local nodes=c.navigation.passes[c.passID].nodes
    local dir=c.direction
    for i=c.index+dir,dir==1 and #nodes or 1,dir do
        if c.circuit.tail and i==c.circuit.index then return end
        if c:Ready(nodes[i].key,now) then c.index=i;return nodes[i] end
    end
    local id,i,d=N.Circuit.Next(c,now)
    if not id then return end
    c.passID,c.index,c.direction=id,i,d
    c.circuit.tail=id==c.circuit.passID
    return c.navigation.passes[id].nodes[i]
end
function A.Reset()
    A.progress,A.current,A.next,A.last=nil,nil,nil,nil
end
function A.Read(r,now)
    local p=r.progress
    local node=r.target
    if not node or not p or not p.circuit or p.mode~="path" or
        (p.phase~="following" and p.phase~="approach") then A.Reset();return end
    local c=p.circuit
    if A.progress==p and A.current==node and A.revision==r.activityRevision and
        A.direction==p.direction and A.cooldown==p.cooldown and now<A.expires and
        A.entry==c.index and A.pass==c.passID and A.entryDir==c.direction and A.tail==c.tail then
        return A.next,A.last
    end
    local cursor={progress=p,navigation=p.navigation,passID=p.passID,index=p.index,
        direction=p.direction,Ready=Ready,first=node.checkKey or node.key,expires=math.huge,
        circuit={tail=c.tail,passID=c.passID,index=c.index,direction=c.direction}}
    local b=step(cursor,now)
    local third
    if b then cursor.second=b.checkKey or b.key;third=step(cursor,now) end
    A.progress,A.current,A.next,A.last=p,node,b,third
    A.direction,A.revision,A.cooldown,A.expires=p.direction,r.activityRevision,p.cooldown,cursor.expires
    A.entry,A.pass,A.entryDir,A.tail=c.index,c.passID,c.direction,c.tail
    return b,third
end
