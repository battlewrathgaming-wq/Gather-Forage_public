-- Inert foundation: prepared records and explicit transitions, no frames,
-- timers, game-state reads, provider calls, bindings or automatic joining.
local _,N=...
local NS=N.engine
local M={};NS.SeekerProgress=M
local S={};S.__index=S
local function finite(n)return type(n)=="number" and n==n and n>-math.huge and n<math.huge end
local function nodeKind(n)local k=n.sourceKind or n.site and n.site.sourceKind;return k=="gathering" or k=="object" end
local function new(mode,nodes,mapID,cooldown,checks)
    assert(cooldown==nil or finite(cooldown) and cooldown>0,"invalid cooldown")
    return setmetatable({mode=mode,nodes=nodes,mapID=mapID,cooldown=cooldown or 600,
        checks=checks or {},phase="idle",direction=1,completed={}},S)
end
function M.NewPath(navigation,cooldown,checks)
    assert(navigation and navigation.passes and navigation.nodes,"path requires pass data")
    local self=new("path",navigation.nodes,navigation.mapID,cooldown,checks);self.navigation=navigation;return self
end
-- Independent of PassModel/PlanModel. Everywhere means this snapshot's zone.
function M.NewNearest(snapshot,options,work)
    options=options or {};work=work or function()end
    local width,height=options.width,options.height
    assert(finite(width) and width>0 and finite(height) and height>0,"nearest requires zone scale")
    local scope=options.scope or "zone";assert(scope=="zone" or scope=="posts","invalid nearest scope")
    assert(scope~="posts" or type(options.posts)=="table","post scope requires posts")
    local nodes,positions,ordered={},{},{}
    for _,site in ipairs(snapshot.targets) do
        work()
        if nodeKind(site) and (not site.mapID or site.mapID==snapshot.mapID) and finite(site.x) and finite(site.y)
            and site.x>=0 and site.x<=1 and site.y>=0 and site.y<=1 then
            local x,y=site.x*width,site.y*height;local included=scope=="zone"
            if not included then for _,post in ipairs(options.posts) do
                work();local dx,dy=x-post.x*width,y-post.y*height
                if dx*dx+dy*dy<=post.radius*post.radius then included=true;break end
            end end
            if included then
                local position=string.format("%.9f:%.9f",site.x,site.y)
                local n=positions[position]
                if not n then
                    n={key=site.key,checkKey=tostring(snapshot.mapID)..":"..position,x=x,y=y,mx=site.x,my=site.y,site=site,itemIDs={},sourceKeys={}}
                    positions[position]=n;ordered[#ordered+1]=n;nodes[n.key]=n
                end
                n.sourceKeys[site.key]=true;for id in pairs(site.itemIDs or {}) do n.itemIDs[id]=true end
            end
        end
    end
    NS.WorkSort(ordered,function(a,b)return a.key<b.key end,work)
    local self=new("nearest",nodes,snapshot.mapID,options.cooldown,options.checks)
    self.scope=scope;self.candidates=ordered;self.count=#ordered;return self
end
function S:Invalidate(reason)
    self.phase="invalid";self.reason=reason;self.navigation=nil;self.nodes={};self.candidates=nil
    self.passID=nil;self.index=nil;self.targetKey=nil;self.resumePhase=nil
end
function S:SetCooldown(seconds)
    if not finite(seconds) or seconds<=0 then return false end
    self.cooldown=seconds;return true
end
function S:SetActivity(active,priority)
    self.active=active;self.priorityID=priority
end
function S:Useful(node)
    if not self.active then return true end
    for id in pairs(node.itemIDs or {}) do if self.active(id) then return true end end
    return false
end
function S:Priority(node)
    if not self.active then return node.priority end
    return self.priorityID and (node.itemIDs or {})[self.priorityID] and self.active(self.priorityID) or false
end
function S:Ready(key,now)
    if self.phase=="invalid" or not finite(now) or not self.nodes[key] or not nodeKind(self.nodes[key]) then return false end
    if not self:Useful(self.nodes[key]) then return false end
    local stamp=self.checks[self.nodes[key].checkKey or key];return not stamp or now-stamp.at>=self.cooldown
end
function S:_resolve(now)
    if self.mode~="path" or (self.phase~="approach" and self.phase~="following") then return end
    local pass=self.navigation.passes[self.passID]
    while pass.nodes[self.index] do
        local node=pass.nodes[self.index]
        if self:Ready(node.key,now) then self.targetKey=node.key;return end
        self.index=self.index+self.direction
    end
    self.completed[self.passID]=true;self.phase="complete";self.targetKey=nil
end
function S:Commit(passID,index,direction,now)
    if self.mode~="path" or self.phase=="invalid" or self.phase=="paused" or not finite(now) then return false end
    local pass=self.navigation.passes[passID];direction=direction or 1
    if not pass or (direction~=1 and direction~=-1) then return false end
    index=index or (direction==1 and 1 or #pass.nodes)
    if type(index)~="number" or index%1~=0 or not pass.nodes[index] then return false end
    self.passID,self.index,self.direction=passID,index,direction
    self.completed[passID]=nil;self.targetKey=nil;self.phase="approach";self:_resolve(now);return true
end
function S:Join(now)
    if self.phase~="approach" or not finite(now) then return false end
    self:_resolve(now);if self.phase~="approach" then return false end
    self.phase="following";return true
end
function S:Target(now)
    if not finite(now) or self.phase=="invalid" or self.phase=="paused" then return nil end
    self:_resolve(now)
    if self.targetKey and self:Ready(self.targetKey,now) then return self.nodes[self.targetKey] end
end
function S:SelectNearest(position,now,reassess)
    if self.mode~="nearest" or self.phase=="invalid" or self.phase=="paused" or not finite(now)
        or not position or not finite(position.x) or not finite(position.y) then return nil end
    local held=self:Target(now);if held and not reassess then return held end
    local best,distance=nil,math.huge
    for _,node in ipairs(self.candidates) do
        if self:Ready(node.key,now) then
            local d=(node.x-position.x)^2+(node.y-position.y)^2
            if d<distance then best,distance=node,d end
        end
    end
    self.targetKey=best and best.key or nil;self.phase=best and "following" or "waiting"
    return best
end
function S:Check(now,actor,reason)
    -- A future controller must explicitly supply the live death/ghost guard.
    if not actor or actor.dead~=false or actor.ghost~=false or not finite(now) or now<0
        or (self.phase~="approach" and self.phase~="following") then return false end
    reason=reason or "checked";if reason~="checked" and reason~="skipped" then return false end
    local node=self:Target(now);if not node then return false end
    self.checks[node.checkKey or node.key]={at=now,reason=reason}
    if self.circuit then self.circuit.visited[node.key]=true end;self.targetKey=nil
    if self.mode=="path" then self.index=self.index+self.direction;self:_resolve(now)
    else self.phase="waiting" end
    return true
end
function S:Health(passID,now)
    if self.mode~="path" or not self.navigation or not finite(now) then return nil end
    local pass=self.navigation.passes[passID];if not pass then return nil end
    local h={total=#pass.nodes,ready=0,cooling=0,inactive=0,readyAhead=0,priorityReady=0}
    for i,node in ipairs(pass.nodes) do
        if self:Ready(node.key,now) then
            h.ready=h.ready+1;if self:Priority(node) then h.priorityReady=h.priorityReady+1 end
            local ahead=not self.completed[passID]
            if passID==self.passID then ahead=self.direction==1 and i>=self.index or self.direction==-1 and i<=self.index end
            if ahead then h.readyAhead=h.readyAhead+1 end
        elseif not self:Useful(node) then h.inactive=h.inactive+1
        else h.cooling=h.cooling+1 end
    end
    return h
end
function S:Continue(now)
    if self.mode~="path" or self.phase~="complete" or not finite(now) then return false end
    for id=self.passID+1,#self.navigation.passes do
        if self:Health(id,now).ready>0 then return self:Commit(id,1,1,now) end
    end
    self.phase="finished";self.targetKey=nil;return false
end
function S:Pause()
    if self.phase=="invalid" or self.phase=="paused" then return false end
    self.resumePhase=self.phase;self.phase="paused";return true
end
function S:Resume(now)
    if self.phase~="paused" or not finite(now) then return false end
    self.phase=self.resumePhase;self.resumePhase=nil;self:_resolve(now);return true
end
