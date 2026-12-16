local _, N = ...
local P = { version = "0.5.2", enabled = true }
N.Performance = P
local unpackArgs = unpack or table.unpack
local active
local MAX_RUNS, MAX_SAMPLES = 20, 256
-- Milliseconds per synchronous slice. Provisional engineering budgets, not FPS grades.
local budgets = { load = {2,4}, bucket = {2,4}, cluster = {2,4}, reconcile = {2,4}, points = {1,2}, draw = {1,2}, hover = {0.5,1} }
budgets.prepare={1,2};budgets.fade={1,2};budgets.restore={1,2};budgets.layout={1,2}
local counts = { records=true, resources=true, clusters=true, points=true, lines=true,
    framesCreated=true, framesReused=true, cacheHits=true, groupsPrepared=true, groupsRestored=true, groupsRetained=true,resumes=true,fadeUpdates=true,layoutMoved=true,layoutUnresolved=true }
local function finite(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
local function text(v) return type(v)=="string" and v:sub(1,160) or "unspecified" end
local function clock()
    local v = debugprofilestop and debugprofilestop()
    return finite(v) and v or nil
end
local function memory()
    if not collectgarbage then return nil end
    local ok,v=pcall(collectgarbage,"count")
    return ok and finite(v) and v or nil
end
local function copy(v)
    if type(v)~="table" then return v end
    local out={}; for k,x in pairs(v) do out[k]=copy(x) end; return out
end
local function db()
    if type(GatherNextResourceMapLabDB)~="table" or GatherNextResourceMapLabDB.schema~=1 then
        GatherNextResourceMapLabDB={schema=1,runs={}}
    end
    local d=GatherNextResourceMapLabDB
    if type(d.runs)~="table" then d.runs={} end
    while #d.runs>MAX_RUNS do table.remove(d.runs,1) end
    return d
end
local function rate(worst,b)
    if worst>b[2] then return "OVER_BUDGET",3 end
    if worst>b[1] then return "WATCH",2 end
    return "WITHIN_BUDGET",1
end
local function report(status)
    local r=copy(active.meta)
    r.status=status; r.stages={}; r.counts=copy(active.counts);r.milestones=copy(active.milestones)
    r.timedMS=0; r.slices=0; r.rating="UNRATED"; local severity=0
    local now=clock()
    r.elapsedMS=now and active.started and now>=active.started and now-active.started or nil
    local mem=memory()
    r.sharedLuaHeapDeltaKB=mem and active.memory and mem-active.memory or nil
    r.error=active.error
    for name,s in pairs(active.stages) do
        local values={}; for i,v in ipairs(s.samples) do values[i]=v end; table.sort(values)
        local row={calls=s.calls,valid=s.valid,invalid=s.invalid,totalMS=s.total,
            meanMS=s.valid>0 and s.total/s.valid or nil,maxMS=s.max,
            recentP95MS=#values>0 and values[math.ceil(#values*0.95)] or nil,
            percentileWindow=#values,budgetMS=copy(budgets[name]),rating="UNRATED"}
        if s.valid>0 then
            local rating,level=rate(s.max,budgets[name]); row.rating=rating
            if level>severity then severity=level;r.rating=rating end
        end
        if s.invalid>0 then row.rating="UNRATED" end
        r.stages[name]=row; r.timedMS=r.timedMS+s.total; r.slices=r.slices+s.calls
    end
    for _,s in pairs(active.stages) do if s.invalid>0 then r.rating="UNRATED" end end
    if status~="completed" then r.rating="UNRATED" end
    return r
end
function P.Snapshot(status)
    if not active then return nil end
    local r=report(status or "running"); local d=db()
    if not active.slot then
        if #d.runs>=MAX_RUNS then table.remove(d.runs,1) end
        active.slot=#d.runs+1
    end
    d.runs[active.slot]=r
    return copy(r)
end
function P.Finish(status)
    if not active then return nil end
    assert(not active.measuring,"Finish outside a measured slice")
    assert(status==nil or status=="completed" or status=="cancelled" or status=="interrupted" or status=="error","Invalid finish status")
    local r=P.Snapshot(status or "completed"); active=nil; return r
end
function P.Start(meta)
    if not P.enabled then return false end
    assert(not active,"Finish the current performance run before starting another")
    meta=meta or {}
    local version,build,_,interface
    if GetBuildInfo then version,build,_,interface=GetBuildInfo() end
    local environment=meta.environment
    if environment~="native" and environment~="simulator" and environment~="offline" then environment="unverified" end
    active={started=clock(),memory=memory(),counts={},stages={},milestones={},meta={
        recorderVersion=P.version,budgetVersion=2,environment=environment,
        fixture=text(meta.fixture),algorithm=text(meta.algorithm),parameters=text(meta.parameters),
        dataRevision=text(meta.dataRevision),client=text(version),build=text(build),interface=interface,
        timestamp=date and date("%Y-%m-%d %H:%M:%S") or "unknown",
        mapID=finite(meta.mapID) and meta.mapID or nil,zoom=finite(meta.zoom) and meta.zoom or nil,
    }}
    if UIParent then
        active.meta.viewport={UIParent:GetWidth(),UIParent:GetHeight()}
        active.meta.uiScale=UIParent:GetEffectiveScale()
    end
    P.Snapshot("running"); return true
end
function P.Count(name,value)
    if not active then return end
    assert(counts[name] and finite(value) and value>=0 and value==math.floor(value),"Invalid workload counter")
    active.counts[name]=value
end
-- Wall-clock latency includes time yielded between chunks, unlike summed timedMS.
function P.Mark(name)
    if not active then return end
    assert(name=="firstDots" or name=="settledGroups" or name=="preparedGroups","Unknown presentation milestone")
    if active.milestones[name]~=nil then return end
    local now=clock()
    active.milestones[name]=now and active.started and now>=active.started and now-active.started or false
end
-- Measure synchronous chunks only. Never wrap a yield, timer wait or nested Measure.
-- Record bookkeeping occurs after the timed callback; no global profiling reset or GC.
function P.Measure(name,fn,...)
    if not active then return fn(...) end
    assert(budgets[name],"Unknown performance stage")
    assert(not active.measuring,"Nested performance measurements would double-count work")
    active.measuring=true
    local args,n={...},select("#",...)
    local result,started
    local function pack(...) return {n=select("#",...),...} end
    local ok,err=xpcall(function()
        started=clock()
        result=pack(fn(unpackArgs(args,1,n)))
    end,function(e) return tostring(e):sub(1,2000) end)
    local ended=clock(); active.measuring=false
    local s=active.stages[name]
    if not s then s={calls=0,valid=0,invalid=0,total=0,max=0,samples={},cursor=0};active.stages[name]=s end
    s.calls=s.calls+1
    if started and ended and ended>=started then
        local ms=ended-started
        s.valid=s.valid+1;s.total=s.total+ms;s.max=math.max(s.max,ms)
        s.cursor=s.cursor%MAX_SAMPLES+1;s.samples[s.cursor]=ms
    else s.invalid=s.invalid+1 end
    if not ok then
        active.error=err;P.Finish("error");error(err,0)
    end
    return unpackArgs(result,1,result.n)
end
function P.SetEnabled(value)
    if active then P.Finish("interrupted") end
    P.enabled=value==true
end
function P.Latest()
    if active then return report("running") end
    local d=GatherNextResourceMapLabDB
    return type(d)=="table" and type(d.runs)=="table" and copy(d.runs[#d.runs]) or nil
end
