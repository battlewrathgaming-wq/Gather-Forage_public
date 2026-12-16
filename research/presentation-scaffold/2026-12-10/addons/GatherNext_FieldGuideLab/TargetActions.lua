local _,Guide=...
local N=Guide.targets
if not N then return end
local W,L,D,J=Guide.W,N.L,N.data,Guide.journey
local E=Guide.expanded
local function button(p,s,x,y,w,h,fn,paper)
    local b=W.Button(p,s,x,y,w,fn,paper and "paper" or "leather",h)
    b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","BLEND")
    b:GetHighlightTexture():SetVertexColor(paper and .16 or 1,paper and .09 or .81,paper and .04 or .51,.16)
    return b
end
local function tip(b,get)
    W.Bind(b,"OnEnter","hint",function()
        if GameTooltip then
            GameTooltip:SetOwner(b,"ANCHOR_BOTTOM")
            GameTooltip:SetText(get(),1,.85,.55,1,true)
            GameTooltip:Show()
        end
    end)
    W.Bind(b,"OnLeave","hint",function()if GameTooltip and GameTooltip:GetOwner()==b then GameTooltip:Hide() end end)
end
local function check(p,x,y,fn)
    local b=button(p,"",x,y,32,32,fn,true)
    b.role="inset"
    local tick=W.Frame("Frame",b,0,0,32,32)
    for i=0,16 do
        local t=tick:CreateTexture(nil,"ARTWORK")
        t:SetColorTexture(.19,.1,.04,1)
        t:SetSize(3,4)
        t:SetPoint("TOPLEFT",tick,"TOPLEFT",7+i,-(20-math.abs(i-5)))
    end
    function b:Mark(value) W.Select(self,value==true);tick:SetShown(value==true) end
    tip(b,function()return L.includeHint end)
    return b
end
local function icon(t,m)t:SetTexture(Guide.ItemTexture and Guide.ItemTexture(m.item) or "Interface\\Icons\\"..m.item.icon)end
local function wheel(b,fn)
    b:EnableMouseWheel(true)
    W.Bind(b,"OnMouseWheel","wheel",function(_,d)fn(-d)end)
end
local function starIcon(b,x,y,s)
    local t=b:CreateTexture(nil,"ARTWORK")
    t:SetPoint("TOPLEFT",x,-y);t:SetSize(s,s);t:SetTexture("Interface\\COMMON\\ReputationStar");t:SetTexCoord(0,.5,0,.5)
    return t
end

N.Button,N.Tip,N.Wheel,N.Check,N.Icon,N.StarIcon=button,tip,wheel,check,icon,starIcon
local indices,byMap={},{}
for i,z in ipairs(D.zones) do byMap[z.id]=i end
for i,mat in ipairs(D.materials) do
    indices[mat.id]=i
    local found=false
    for _,item in ipairs(J.items) do if item.id==mat.id then found=true end end
    if not found then
        J.items[#J.items+1]={id=mat.id,name=mat.name,icon=mat.icon,kind=mat.primary=="herbalism" and "node" or "creature"}
    end
end
function N.Zone(index)return byMap[Guide.ZoneMapIDs[index]] end
function N.Sync(force)
    if E and not force and Guide.current~="targets" then return end
    local zone=N.Zone(J.seekerZone)
    local selected={}
    for _,entry in ipairs(J.selected)do
        local i=indices[entry.id]
        if i then selected[i]=true end
    end
    N.supported=zone~=nil
    local map
    if E and zone and next(selected) then
        map=E.open(zone,"seeker")
        if not map then return false end
    end
    N.Build(zone or 1,zone and selected or {},map)
    if E and Guide.current~="targets" then E.release("seeker") end
    return true
end
function N.FinderMaterial(zone)
    local z=N.Zone(zone or J.zone)
    local i=J.item and indices[J.item.id]
    if z and i then return N.BrowseMaterial(z,i) end
end
local function current()return N.FinderMaterial()end
local function tableFor(m)
    if m.node then return m.tabs[m.tab] end
    if not m.combined then
        local t={rows={}}
        for _,tab in ipairs(m.tabs)do
            for _,r in ipairs(tab.rows)do t.rows[#t.rows+1]=r end
        end
        N.Sort(t,1)
        m.combined=t
    end
    return m.combined
end
local function eligible(m)
    if E then
        if m.zone~=N.Zone(J.seekerZone) then return false end
        for _,entry in ipairs(J.selected) do if entry.id==m.item.id then return true end end
        return false
    end
    return N.supported and m.zone==N.zone and N.chosen[m.index]==true
end

local function focus(m)
    return J.source<=0 and m.nodes[1-J.source] or tableFor(m).rows[J.source]
end
local function describe(m,r)
    local label=r.name
    if r.duplicate or m.item.primary=="skinning" and r.source.kind=="npc" then label=label.."  ·  "..L.method[r.method] end
    r.display=label
    r.inspectKey=r.duplicate and r.key or r.source.key
end
function N.Locations(m)
    if m.locations then return m.locations end
    local z=D.zones[m.zone]
    local d={revision=D.revision,mapID=z.id,zone=z.name,sources={},material={id=m.item.id,name=m.item.name,icon=Guide.ItemTexture and Guide.ItemTexture(m.item) or "Interface\\Icons\\"..m.item.icon}}
    local function coordinates(r)
        local points,seen={},{}
        for _,alias in ipairs(r.aliases) do
            for _,coord in ipairs(N.Points and N.Points(r,alias) or alias.points)do
                if not seen[coord]then
                    seen[coord]=true
                    points[#points+1]={math.floor(coord/1001)/1000,coord%1001/1000,tostring(coord)}
                end
            end
        end
        return points
    end
    local function source(r)
        describe(m,r)
        local entry={key=r.inspectKey,kind=r.source.kind,id=r.source.id,name=r.display,
            rate=r.rate>=(E and 0 or 1) and r.rate/100 or nil,method=L.method[r.method]}
        -- The inspection worker filters sources and checks its cache before reading positions.
        if E then
            setmetatable(entry,{__index=function(self,key)
                if key=="positions" then
                    self.positions=coordinates(r)
                    return self.positions
                end
            end})
        else entry.positions=coordinates(r) end
        d.sources[#d.sources+1]=entry
    end
    for _,node in ipairs(m.nodes)do source(node) end
    for _,t in ipairs(m.tabs)do for _,r in ipairs(t.rows)do source(r)end end
    table.sort(d.sources,function(a,b)if a.name==b.name then return a.key<b.key end;return a.name<b.name end)
    if not E then m.locations=d end
    return d
end
function Guide.InspectionRows()
    if E and (not J.item or J.resolvedKind or J.item.kind=="empty") then return end
    local m=current()
    if not m then return end
    m.tab=J.alternative
    local t=tableFor(m)
    if not t.display then
        local rows={}
        local function add(i,r)
            describe(m,r)
            rows[i]={entry=r,key=r.inspectKey,name=r.display,rate=r.rate>=(E and 0 or 1) and string.format("%.2f%%",r.rate/100) or L.unknown,rank=r.rate,seen=r.seen}
        end
        for k,r in ipairs(m.nodes)do add(1-k,r);rows[1-k].rate=L.method[r.method] end
        rows.nodeCount=#m.nodes
        for i,r in ipairs(t.rows)do add(i,r) end
        t.display=rows
    end
    return t.display
end
function Guide.InspectionZoneMetric(index)
    if E then local _,label=E.zoneLine(index);return label end
    local m=N.FinderMaterial(index)
    if not m then return end
    if m.node then return tostring(m.node.seen) end
    local best=0
    for _,e in ipairs(D.zones[m.zone].items[m.index])do best=math.max(best,e.rate)end
    return best>0 and string.format("%.2f%%",best/100) or L.unknown
end
function N.Link(r)
    if not N.link then
        local panel=W.Panel(Guide.root,309,309,622,167,"paper")
        panel:SetFrameLevel(Guide.root:GetFrameLevel()+40)
        panel:EnableMouse(true);N.link=panel
        W.Text(panel,L.link,20,12,580,34,20)
        local url=W.Edit(panel,"",20,54,582)
        N.url=url
        local function dismiss()panel:Hide()end
        panel:SetScript("OnHide",function()url:ClearFocus()end)
        url:SetScript("OnEscapePressed",dismiss);url:SetScript("OnEnterPressed",dismiss)
        button(panel,L.close,398,107,204,38,dismiss)
    end
    N.link:Show()
    N.url:SetText("https://www.wowhead.com/forever/"..r.source.kind.."="..r.source.id)
    N.url:SetFocus();N.url:HighlightText()
end
local function tile(f,x,y,w,h,depth,r,g,b)
    local t=f:CreateTexture(nil,"BACKGROUND",nil,depth)
    t:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y)
    t:SetSize(w,h)
    t:SetColorTexture(r,g,b,1)
    return t
end
local function bronze(parent,x,fn,hint)
    local f=W.Frame("Button",parent,x,0,35,35)
    tile(f,0,1,35,33,0,.20,.10,.04)
    tile(f,1,0,33,35,0,.20,.10,.04)
    tile(f,1,1,33,33,1,.51,.28,.11)
    tile(f,1,1,33,2,2,.93,.70,.40)
    tile(f,1,2,2,30,2,.78,.48,.21)
    tile(f,3,3,29,29,3,.12,.07,.04)
    tile(f,3,31,29,1,4,.84,.54,.24)
    tile(f,31,4,1,27,4,.74,.42,.17)
    f:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","BLEND")
    f:GetHighlightTexture():SetVertexColor(1,.8,.5,.2)
    W.Bind(f,"OnClick","Finder action",fn)
    W.Bind(f,"OnHide","Finder hint",function()
        if GameTooltip and GameTooltip:GetOwner()==f then GameTooltip:Hide() end
    end)
    tip(f,hint)
    return f
end
local function bookmark(b,key)
    local on=N.stars[key]
    b.starKey=key
    b.starArt:SetTexCoord(on and 0 or .5,on and .5 or 1,0,.5)
end
local function flip(b)
    N.stars[b.starKey]=not N.stars[b.starKey] or nil
    Guide.RefreshJourney()
end
local function actions(b,y)
    local a=W.Frame("Frame",b,435,y,164,35)
    b.actions=a
    b.star=bronze(a,0,function()flip(b)end,function()return N.stars[b.starKey] and L.starred or L.starHint end)
    tile(b.star,4,4,27,27,5,.84,.73,.52)
    b.starArt=N.StarIcon(b.star,5,5,26)
    b.wow=bronze(a,43,function()N.Link(b.entry)end,function()return L.wowHint end)
    W.Text(b.wow,L.wh,3,8,29,23,14,"cream","CENTER")
    tile(b.wow,21,6,8,2,5,.95,.71,.36)
    tile(b.wow,27,6,2,7,5,.95,.71,.36)
    for i=0,5 do tile(b.wow,26-i,7+i,2,2,5,.95,.71,.36)end
    b.loc=bronze(a,86,function()Guide.OpenInspection("source")end,function()return L.loc end)
    W.Icon(b.loc,4,4,"INV_Misc_Spyglass_01",27)
    local function hint()
        return string.format(N.Included(b.entry) and L.inTarget or L.addTarget,current().item.name)
    end
    b.target=bronze(a,129,function()
        local m,r=current(),b.entry
        if not b.target:IsVisible() or not eligible(m) or focus(m)~=r or N.Included(r) then return end
        if E and not N.Sync(true) then return end
        local context={provider="slim",revision=D.revision,mapID=r.mapID,itemID=r.itemID,
                       method=r.method,sourceKey=r.source.key}
        if N.FinderChoice(context,true) then
            Guide.RefreshJourney()
            if GameTooltip and GameTooltip:GetOwner()==b.target then GameTooltip:SetText(hint(),1,.85,.55,1,true) end
        end
    end,hint)
    b.face=W.Icon(b.target,4,4,"Ability_Hunter_FocusedAim",27)
    local badge=W.Frame("Frame",b.target,18,18,17,17)
    b.badge=badge
    tile(badge,0,0,17,17,0,.33,.17,.07)
    tile(badge,1,1,15,15,1,.94,.71,.33)
    tile(badge,2,2,13,13,2,.14,.08,.04)
    local tick=badge:CreateTexture(nil,"OVERLAY")
    tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    tick:SetSize(19,19);tick:SetPoint("CENTER")
end
local function bind(b,m,r)
    b.entry=r
    local selected=focus(m)==r
    W.Select(b,selected)
    b.actions:SetShown(selected)
    b.name:SetWidth(selected and 411 or 590)
    if not selected then return end
    bookmark(b,r.mapID.."/"..m.item.id.."/"..r.key)
    b.target:SetShown(eligible(m))
    local on=N.Included(r)
    b.badge:SetShown(on)
    local v=on and .72 or 1
    b.face:SetVertexColor(v,v,v)
end
function N.DrawSource(b,record)
    if not b.actions then
        actions(b,b.primary and 10 or 4)
        if not b.primary then
            for _,control in ipairs({b.star,b.wow,b.loc,b.target})do
                wheel(control,function(delta)(b.nodeList or Guide.pages[Guide.current].sourceScroll):Step(delta)end)
            end
        end
    end
    if record and record.entry then bind(b,current(),record.entry)
    else b.actions:Hide();b.entry=nil end
end
function N.SortFinder(which)
    local m=current()
    if not m then return end
    local t=tableFor(m)
    N.Sort(t,which);t.display=nil
    J.source=m.node and 0 or 1
    local scroll=Guide.pages[Guide.current].sourceScroll
    scroll:Step(-scroll.offset)
    Guide.RefreshJourney()
end
