-- Session choices shared by Finder, Targets and the Field Kit.
local _,Guide=...
if not GatherNextMapInspectionLab then return end
local N=Guide.targets
local E=Guide.expanded
N.L=Guide.L.targets
local function base(zone,row)
    local mode=zone.defaults[row.section]
    if mode~=nil then return mode end
    return row.primary
end
local function choice(zone,row)
    local target=zone.targets[row.identity]
    local item=target and target[row.itemID]
    if item then return item[row.method] end
end
local function write(zone,row,value)
    local targets,key,id=zone.targets,row.identity,row.itemID
    local target=targets[key]
    if value==nil then
        if not target or not target[id] then return end
        target[id][row.method]=nil
        if not next(target[id]) then target[id]=nil end
        if not next(target) then targets[key]=nil end
    else
        target=target or {}
        targets[key]=target
        target[id]=target[id] or {}
        target[id][row.method]=value
    end
end
function N.NewChoices()
    return {header={revision=1,selectionVersion=0},targets={},defaults={}}
end
function N.Included(row)
    local zone=N.choices[row.mapID]
    local value=choice(zone,row)
    if value==nil then return base(zone,row) end
    return value
end
function N.IncludedCount(t)
    local count=0
    for _,row in ipairs(t.rows) do if N.Included(row) then count=count+1 end end
    return count
end
local function changed(zone)
    zone.header.selectionVersion=zone.header.selectionVersion+1
    N.Invalidate()
end
function N.SetChoice(row,value)
    if row.mapID~=N.data.zones[N.zone].id or not N.chosen[row.index] or type(value)~="boolean" then return false end
    local zone=N.choices[row.mapID]
    if N.Included(row)==value then return false end
    N.state.held[row.section]=nil
    if value==base(zone,row) then value=nil end
    write(zone,row,value)
    changed(zone)
    return true
end
-- All off suspends a sparse policy. Both UI views read the same policy and
-- any new choice in this table replaces the suspended one. The node is separate.
function N.Bulk(t,clear)
    if #t.rows==0 or t.mapID~=N.data.zones[N.zone].id or not N.chosen[t.index] then return end
    local zone,key=N.choices[t.mapID],t.section
    local count=N.IncludedCount(t)
    local held=N.state.held[key]
    N.state.held[key]=nil
    if clear or count>0 then
        local save={count=count,mode=zone.defaults[key],overrides={}}
        for _,r in ipairs(t.rows) do
            if not clear then save.overrides[r.key]=choice(zone,r) end
            write(zone,r,nil)
        end
        if not clear then N.state.held[key]=save end
        zone.defaults[key]=false
    elseif held then
        zone.defaults[key]=held.mode
        for _,r in ipairs(t.rows) do write(zone,r,held.overrides[r.key]) end
    else
        zone.defaults[key]=true
        for _,r in ipairs(t.rows) do write(zone,r,nil) end
    end
    if not clear or count>0 then changed(zone) end
end
function N.Clear(t) N.Bulk(t,true) end
function N.Toggle(t,r)
    if r.section==t.section and r.mapID==t.mapID then return N.SetChoice(r,not N.Included(r)) end
end
function N.Node(m) return N.SetChoice(m.node,not N.Included(m.node)) end

local D=N.data
local function copy(set)
    local t={}
    for k,v in pairs(set) do t[k]=v end
    return t
end
local function reported(a,b)
    if a.rate~=b.rate then return a.rate>b.rate end
    if a.seen~=b.seen then return a.seen>b.seen end
    return a.key<b.key
end
local function seen(a,b)
    if a.seen~=b.seen then return a.seen>b.seen end
    return reported(a,b)
end
function N.Sort(t,mode)
    local rows=t.rows
    t.sort=mode
    table.sort(rows,mode==2 and seen or reported)
    if mode==3 then
        -- Freeze the rate bands before reordering within each one.
        local i=1
        while i<=#rows do
            local band,highest={},rows[i].rate
            local j=i
            while j<=#rows and (rows[j].rate==highest or rows[j].rate*2>=highest)
              and (j-i<6 or rows[j].rate==rows[j-1].rate) do
                band[#band+1]=rows[j]
                j=j+1
            end
            table.sort(band,seen)
            for k,r in ipairs(band) do rows[i+k-1]=r end
            i=j
        end
    end
    t.offset=0
    t.focus=rows[1]
end
local function material(zone,index,entries)
    local z,mat=D.zones[zone],D.materials[index]
    local function newTable(kind)
        return {rows={},offset=0,mapID=z.id,index=index,section=mat.id.."/"..kind}
    end
    local m={item=mat,index=index,zone=zone,tabs={newTable("npc"),newTable("object")},tab=1,lookup={}}
    local names,families={},{}
    m.nodes={}
    for _,entry in ipairs(entries or z.items[index]) do
        local s=entry.source or z.sources[entry.key]
        local r={source=s,name=s.name,rate=entry.rate,seen=s.seen or #s.points,
            key=entry.method.."/"..s.key,method=entry.method,aliases={s}}
        r.itemID,r.index,r.mapID=mat.id,index,z.id
        r.identity,r.primary=s.key,entry.method==mat.primary
        if entry.family or entry.method=="mining" or entry.method=="herbalism" then
            local family=entry.family or r.method..":"..mat.id
            local node=families[family]
            if not node then
                node=r
                families[family]=node
                m.nodes[#m.nodes+1]=r
                r.section=mat.id.."/node"
                r.identity="family:"..family
                r.aliases={}
                r.seen=entry.familySeen or r.seen
            end
            table.insert(node.aliases,s)
            m.lookup[r.key]=node
        else
            local t=m.tabs[s.kind=="npc" and 1 or 2]
            names[r.name]=(names[r.name] or 0)+1
            t.rows[#t.rows+1]=r
            r.section=t.section
            m.lookup[r.key]=r
        end
    end
    table.sort(m.nodes,seen)
    m.node=m.nodes[1]
    if m.node and not E then
        local coords={}
        for _,s in ipairs(m.node.aliases) do
            for _,p in ipairs(s.points) do coords[p]=true end
        end
        m.node.seen=0
        for _ in pairs(coords) do m.node.seen=m.node.seen+1 end
    end
    for _,t in ipairs(m.tabs) do
        for _,r in ipairs(t.rows) do r.duplicate=names[r.name]>1 end
        N.Sort(t,1)
    end
    if #m.tabs[1].rows==0 then m.tab=2 end
    return m
end
function N.Total(m)
    local n=0
    for _,r in ipairs(m.nodes) do if N.Included(r) then n=n+1 end end
    return n+N.IncludedCount(m.tabs[1])+N.IncludedCount(m.tabs[2])
end
function N.Invalidate()
    if N.CancelPreview then N.CancelPreview() end
    if Guide.kit then Guide.kit.dirty=true;Guide.kit.notice=nil end
    N.preview=nil
    N.revision=N.revision+1
    N.snapshot=nil
end
function N.Build(zone,chosen,map)
    local z=D.zones[zone]
    local state=N.zones[zone]
    local rail={}
    local changed=zone~=N.zone or not N.chosen
    for i in ipairs(D.materials) do
        if not changed and N.chosen[i]~=chosen[i] then changed=true end
    end
    if E and N.state and N.state~=state then
        N.state.last=N.state.current and N.state.current.index
        N.state.current,N.state.items=nil,{}
    end
    N.zone,N.state,N.list=zone,state,rail
    N.chosen=copy(chosen)
    for i,mat in ipairs(D.materials) do
        if E and not chosen[i] then state.items[i]=nil end
        local v
        if chosen[i] and not state.items[i] then
            if E then v=E.entries(map,mat) else v=z.items[i] end
        end
        if chosen[i] and (state.items[i] or v and #v>0) then
            state.items[i]=state.items[i] or material(zone,i,v)
            rail[#rail+1]=state.items[i]
        end
    end
    local index=1
    for k,m in ipairs(rail) do if state.current==m or not state.current and state.last==m.index then index=k end end
    state.current=rail[index]
    state.offset=math.min(math.max(0,#rail-4),math.max(0,index-4,math.min(index-1,state.offset)))
    if changed then N.Invalidate() end
end
function N.Reset()
    N.zones,N.stars,N.choices,N.finders={},{},{},{}
    N.revision=N.revision or 0
    N.chosen,N.finder=nil,nil
    for i,z in ipairs(D.zones) do
        N.zones[i]={items={},offset=0,held={}}
        N.choices[z.id]=N.NewChoices()
    end
    N.Build(1,{})
end
-- Independent Finder scroll, sort and focus. Only the decision table is shared.
local function browser(zone)
    local f=N.finders[zone]
    if not f then
        f={zone=zone,list={},offset=0}
        for i,entries in ipairs(D.zones[zone].items) do
            if #entries>0 then f.list[#f.list+1]=material(zone,i) end
        end
        f.current=f.list[1]
        N.finders[zone]=f
    end
    return f
end
function N.BrowseMaterial(zone,index)
    if E then
        local active=N.finder
        if active and active.zone==zone and active.index==index then return active.current end
        local map=E.open(zone)
        if not map then return end
        local v=E.entries(map,D.materials[index])
        if not v then return end
        local m=material(zone,index,v)
        N.finder={zone=zone,index=index,current=m}
        return m
    end
    for _,m in ipairs(browser(zone).list) do
        if m.index==index then return m end
    end
end
function N.Browse(zone,index)
    if E then return N.BrowseMaterial(zone,index) and N.finder end
    local f=browser(zone)
    if index then f.current=N.BrowseMaterial(zone,index) or f.current end
    N.finder=f
    return f
end
function N.FinderChoice(c,value)
    if type(c)~="table" or type(c.sourceKey)~="string" or type(c.method)~="string" then return false end
    if c.provider~="slim" or c.mapID~=D.zones[N.zone].id or c.revision~=D.revision then return false end
    for _,m in ipairs(N.list) do
        if m.item.id==c.itemID then
            local r=m.lookup[c.method.."/"..c.sourceKey]
            if not r or not N.SetChoice(r,value) then return false end
            N.state.current=m
            for i,t in ipairs(m.tabs) do
                for j,v in ipairs(t.rows) do
                    if v==r then
                        m.tab,t.focus=i,r
                        local visible=#m.nodes>1 and 3 or m.node and 5 or 6
                        if j<=t.offset or j>t.offset+visible then t.offset=math.max(0,j-visible) end
                    end
                end
            end
            return true
        end
    end
    return false
end
-- Store each contributing source per material and method, even when two
-- sources coincide. Only the included associations enter the two engines.
function N.Project(inspect,only,work)
    work=work or function()end
    local z=D.zones[inspect and inspect.zone or N.zone]
    local targets,byCoord={},{}
    local snap={mapID=z.id,targets=targets,revision=N.revision,rows=0,byItem={},selectionVersion=N.choices[z.id].header.selectionVersion}
    local function include(m,r)
        local id=m.item.id
        snap.rows=snap.rows+1
        for _,s in ipairs(r.aliases) do
            for _,p in ipairs(N.Points and N.Points(r,s) or s.points) do
                work()
                local k=s.kind.."/"..p
                local site=byCoord[k]
                if not site then
                    site={key=z.id.."/"..k,sourceKind=s.kind,mapID=z.id,
                        x=math.floor(p/1001)/1000,y=p%1001/1000,itemIDs={},methods={},links={}}
                    byCoord[k]=site
                    targets[#targets+1]=site
                end
                if not site.itemIDs[id] then snap.byItem[id]=(snap.byItem[id] or 0)+1 end
                site.itemIDs[id],site.methods[r.method]=true,true
                site.links[#site.links+1]={sourceKey=s.key,itemID=id,method=r.method,name=E and s.name or nil}
            end
        end
    end
    for _,m in ipairs(inspect and {inspect} or N.list) do
        if only then include(m,only)
        else
            for _,r in ipairs(m.nodes) do if inspect or N.Included(r) then include(m,r) end end
            for _,t in ipairs(m.tabs) do
                for _,r in ipairs(t.rows) do
                    if inspect or N.Included(r) then include(m,r) end
                end
            end
        end
    end
    -- UI sort, scroll and focus must never change route tie-breaking.
    N.WorkSort(targets,function(a,b)return a.key<b.key end,work)
    return snap
end

N.Reset()
