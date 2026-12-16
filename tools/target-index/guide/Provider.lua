-- Field Guide data adapter. No player state is stored on evidence records.
local _,G=...
local T,E,L,J=G.targets,G.expanded,G.L,G.journey
if not E then return end
L.LAB,L.FOOT,L.CAVEAT=L.targets.profile,L.targets.session,L.targets.sharedSites
local D=T.data
local stats={loads={},actions=0,peak=0}
local function clock() return debugprofilestop and debugprofilestop() end
local function load(name)
    local loader=C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
    if not loader then return end
    if not _G[name.."_Data"] then
        local start=clock()
        if not loader(name) then return end
        if start then stats.loads[name]=clock()-start end
    end
    return _G[name.."_Data"]
end
local db=G.session(E.config,load,E.directory,GetTime,C_Timer.After)
E.reader=db

-- One summary per session, with no per-frame work or saved history.
-- Nested exact matches run inside SearchFixture and count as one action.
local function observe(key)
    local fn=G[key]
    G[key]=function(...)
        if stats.busy or not debugprofilestop then return fn(...) end
        stats.busy=true
        local start=clock()
        local ok,result=pcall(fn,...)
        stats.busy=nil
        if not ok then error(result,0) end
        stats.last=clock()-start
        stats.peak=math.max(stats.peak,stats.last)
        stats.actions=stats.actions+1
        return result
    end
end
observe("SearchFixture")
observe("SelectFixtureMaterial")
observe("SelectFixtureZone")
local modules={"GatherNext_FieldGuideLab","GatherNext_MapInspectionLab","GatherNext_Data_Kalimdor","GatherNext_Data_EasternKingdoms"}
local function measure()
    local refresh=UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
    local usage=GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
    if not refresh or not usage then return end
    refresh()
    local total=0
    for _,name in ipairs(modules) do
        if name==modules[1] or name==modules[2] or _G[name.."_Data"] then
            total=total+usage(name)
        end
    end
    return total/1024
end
local slash=SlashCmdList.GATHERNEXTFIELDGUIDELAB
SlashCmdList.GATHERNEXTFIELDGUIDELAB=function(cmd)
    if not (cmd or ""):match("^%s*data%s*$") then return slash(cmd) end
    local z,r=db.counts()
    print(string.format(T.L.dataCounts,z,r))
    if stats.last then print(string.format(T.L.dataAction,stats.actions,stats.last,stats.peak)) end
    for i=3,4 do
        local name=modules[i]
        if stats.loads[name] then print(string.format(T.L.dataLoad,name,stats.loads[name])) end
    end
    local ok,total=pcall(measure)
    print(ok and total and string.format(T.L.dataHeap,total) or T.L.dataUnknown)
end
local function access(fn,...)
    local ok,value=pcall(fn,...)
    if ok then return value end
    G.Feedback(L.targets.unavailable)
end
local zoneIDs,known={},{}
for i,id in ipairs(G.ZoneMapIDs) do known[id]=i end
for id in pairs(E.config.zones) do zoneIDs[#zoneIDs+1]=id end
table.sort(zoneIDs,function(a,b)
    local x,y=E.config.zones[a].name,E.config.zones[b].name
    if x==y then return a<b end
    return x<y
end)
E.menu={}
for i,id in ipairs(zoneIDs) do
    if not known[id] then
        known[id]=#G.ZoneMapIDs+1
        G.ZoneMapIDs[known[id]]=id
    end
    local z=E.config.zones[id]
    L.ZONE_NAMES[known[id]]=z.name
    E.menu[i]=known[id]
end
for i,id in ipairs(G.ZoneMapIDs) do
    local z=assert(E.config.zones[id])
    D.zones[i]={id=id,name=z.name,width=z.width,height=z.height}
end

local entries,reviewed={},{}
for _,v in ipairs(J.items) do entries[v.id]=v end
for _,v in ipairs(D.materials) do reviewed[v.id]=v end
local ids={}
for id in pairs(E.catalog) do ids[#ids+1]=id end
table.sort(ids,function(a,b)
    local x,y=E.catalog[a].name,E.catalog[b].name
    if x==y then return a<b end
    return x<y
end)
for _,id in ipairs(ids) do
    local meta=E.catalog[id]
    local mat=reviewed[id]
    if not mat then
        mat={id=id,name=meta.name,primary=meta.primary,icon=entries[id] and entries[id].icon or "INV_Misc_QuestionMark"}
        D.materials[#D.materials+1]=mat
    end
    mat.method=mat.primary or meta.method
    local entry=entries[id]
    if not entry then entry={id=id};J.items[#J.items+1]=entry end
    entry.name,entry.icon,entry.kind,entry.method=mat.name,mat.icon,meta.kind,mat.method
end
-- Keep the example collection slots intact. Only real catalogue items enter search.
function G.ItemTexture(item)
    if item.icon=="INV_Misc_QuestionMark" then
        local entry=E.catalog[item.id]
        if entry and entry.iconID then return entry.iconID end
        local lookup=C_Item and C_Item.GetItemIconByID or GetItemIcon
        local icon=lookup and lookup(item.id)
        if icon then return icon end
    end
    return "Interface\\Icons\\"..(item.icon or "INV_Misc_QuestionMark")
end
function E.prepare(item)
    local summary=db.rank(item.id)
    local order={}
    for id,row in pairs(summary) do
        order[#order+1]={index=known[id],value=item.kind=="node" and row.nodeLocations or row.highest or -1}
    end
    table.sort(order,function(a,b)
        if a.value~=b.value then return a.value>b.value end
        return a.index<b.index
    end)
    J.order=order
    return order[1] and order[1].index or 1
end
function E.zoneLine(k)
    local row=J.order and J.order[k]
    if not row then return end
    local amount=row.value
    local label=J.item.kind=="node" and tostring(amount) or amount<0 and L.targets.unknown or string.format("%.2f%%",amount/100)
    return row.index,label
end
function E.open(index,owner)
    local id=D.zones[index].id
    if owner then return access(db.protect,owner,id) end
    return access(db.zone,id)
end
function E.release(owner) db.protect(owner,nil) end

-- Copy just the view fields. An old row or inspection must never retain a decoded map.
function E.entries(map,mat)
    local item=db.item(map,mat.id)
    if not item then return end
    local families,result={},{}
    for _,f in ipairs(item.nodes) do
        for _,key in ipairs(f.keys) do families[f.method.."/"..key]=f end
    end
    for i=1,#item.links,3 do
        local key,method,rate=item.links[i],item.links[i+1],item.links[i+2]
        local s=map.rows.sources[key]
        local f=families[method.."/"..key]
        result[#result+1]={key=key,method=method,rate=rate or -1,
            family=f and f.family,familySeen=f and f.seen,
            source={key=key,kind=s.kind,seen=s.seen,name=s.name,id=tonumber(key:match(":(%d+)$"))}}
    end
    return result
end
function T.Points(r,s)
    return db.points(db.zone(r.mapID),s.key)
end
function E.zoneMenu(p)
    local W=G.W
    local menu=W.Panel(p,208,140,348,298,"leather")
    p.zoneMenu=menu;menu:EnableMouse(true);menu:SetFrameLevel(p:GetFrameLevel()+20);menu:Hide()
    local rows={}
    local scroll=W.Scroll(menu,322,5,23,288,#E.menu,8,function(offset)
        for i,b in ipairs(rows) do
            b.zone=E.menu[offset+i]
            b.label:SetText(L.ZONE_NAMES[b.zone])
            W.Select(b,b.zone==J.seekerZone)
        end
    end)
    p.zoneList=scroll
    for i=1,8 do
        local b=W.Button(menu,"",5,5+(i-1)*36,312,nil,"paper",34)
        rows[i]=b
        W.Bind(b,"OnClick","commit zone",function()menu:Hide();G.SetFixtureSeekerZone(b.zone)end)
        T.Wheel(b,function(d)scroll:Step(d)end)
    end
    W.Bind(p.zoneChoice,"OnClick","select zone",function()
        if not menu:IsShown() then
            for i,v in ipairs(E.menu)do if v==J.seekerZone then scroll:Step(i-1-scroll.offset);break end end
        end
        menu:SetShown(not menu:IsShown())
    end)
    W.Bind(p,"OnHide","close zones",function()menu:Hide()end)
end

-- Keep two rows above alternate sources. Node-only materials can use the free space.
local W=G.W
local function nodeList(parent,x,y,width,finder)
    local pool,list={}
    local function draw(offset)
        local m=finder and T.FinderMaterial() or T.state.current
        for i=1,list.visible do
            local b=pool[i]
            local index=i+offset
            local r=m.nodes[index]
            b.entry=r
            b.name:SetText(r.name.." / "..T.L.method[r.method])
            b.count:SetText(string.format(T.L.positions,r.seen))
            if finder then
                b.index=1-index
                T.DrawSource(b,{entry=r})
            else
                b.tick:Mark(T.Included(r))
            end
        end
    end
    list=W.Scroll(parent,x,y,width,90,2,2,draw)
    local function make(i)
        local b=W.Button(list,"",0,(i-1)*45,width-24,nil,"paper",43)
        b.label:Hide()
        b.name=W.Text(b,"",14,4,430,35,17)
        b.count=W.Text(b,"",width-190,4,150,35,16,"ink","RIGHT")
        if not finder then
            b.count:ClearAllPoints();b.count:SetPoint("TOPLEFT",b,"TOPLEFT",845,-4)
            b.tick=T.Check(b,1076,5,function()
                T.SetChoice(b.entry,not T.Included(b.entry));T.Targets()
            end)
        end
        W.Bind(b,"OnClick","gathering family",function()
            if finder then G.SelectFixtureSource(b.index) else G.OpenInspection("source",b.entry) end
        end)
        b.nodeList=list
        T.Wheel(b,function(delta)list:Step(delta)end)
        pool[i]=b
    end
    function list:Fit(m)
        local alone=#m.tabs[1].rows+#m.tabs[2].rows==0
        self.total=#m.nodes
        self.visible=math.min(self.total,alone and (finder and 8 or 6) or 2)
        for i=#pool+1,self.visible do make(i) end
        for i,b in ipairs(pool) do
            b:SetShown(i<=self.visible)
            if i>self.visible then b.entry=nil end
        end
        self:SetHeight(45*self.visible)
        self.rail:SetShown(self.total>self.visible)
    end
    list.rows=pool
    return list
end
local function showList(parent,m,finder)
    local list=parent.nodeList
    if not m or #m.nodes<2 then
        if list then list:Hide();for _,b in ipairs(list.rows) do b.entry=nil end end
        return
    end
    if not list then
        list=nodeList(parent,finder and 368 or 0,finder and 69 or 44,finder and 820 or 1180,finder)
        parent.nodeList=list
    end
    local key=m.zone.."/"..m.index
    if key~=list.key then list.offset=0;list.key=key end
    list:Fit(m);list:Show();list:Refresh()
end
function E.finderNodes(p,rows) showList(p,rows and T.FinderMaterial(),true) end
function E.targetNodes(body,m) showList(body,m,false) end
