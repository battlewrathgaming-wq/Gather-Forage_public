-- One per-character flag index. Never keep a map or its source rows in a bookmark.
local _,G=...
if not G.expanded then return end
local T,J,L,W=G.targets,G.journey,G.L,G.W
local items,indices,zones={},{},{}
for _,entry in ipairs(J.items) do
    if G.expanded.catalog[entry.id] then items[entry.id]=entry end
end
for i,m in ipairs(T.data.materials) do indices[m.id]=i end
for i,id in ipairs(G.ZoneMapIDs) do zones[id]=i end
T.starNames={}

function T.ToggleStar(key,row)
    T.stars[key]=not T.stars[key] or nil
    T.starNames[key]=T.stars[key] and row and row.name or nil
end

local function entries(sources)
    local list={}
    for key,on in pairs(T.stars) do
        if on then
            local map,id,method,source=key:match("^(%d+)/(%d+)/([^/]+)/(.+)$")
            local material=key:match("^item:(%d+)$")
            if (sources and map) or (not sources and material) then
                local item=items[tonumber(id or material)]
                local name=item and item.name or ("#"..(id or material))
                local zone=zones[tonumber(map)]
                local title=sources and (T.starNames[key] or source) or name
                local context=sources and string.format(L.STAR_CONTEXT,name,
                    L.ZONE_NAMES[zone] or map,L.targets.method[method] or method) or ""
                list[#list+1]={key=key,item=item,title=title,context=context,zone=zone,
                    rowKey=sources and method.."/"..source}
            end
        end
    end
    table.sort(list,function(a,b)
        if a.title~=b.title then return a.title<b.title end
        return a.key<b.key
    end)
    return list
end

local function review(b)
    local record=b.record
    if not record.item then G.Feedback(L.ITEM_MISSING);return end
    local id,zone=record.item.id,record.zone
    local row
    if record.rowKey then
        -- Resolve only the requested zone, including aliases of gathering families.
        local m=zone and T.BrowseMaterial(T.Zone(zone),indices[id])
        row=m and m.lookup[record.rowKey]
        if not row then G.Feedback(L.STAR_MISSING);return end
        T.starNames[record.key]=row.name
    end
    G.Show("materials") -- Restore the Finder search context, even from Seeker.
    G.SelectFixtureMaterial(id,zone)
    if not row then return end
    local p=G.pages[G.current]
    for i,v in ipairs(J.order) do
        if v.index==zone then p.zoneScroll:Step(i-1-p.zoneScroll.offset);break end
    end
    J.alternative=row.source.kind=="npc" and 1 or 2
    local rows=G.InspectionRows()
    for index=1-rows.nodeCount,#rows do
        if rows[index] and rows[index].entry==row then
            J.source=index
            G.RefreshJourney()
            local list=index>0 and p.sourceScroll or p.nodeList
            if list and list:IsShown() then
                list:Step((index>0 and index-1 or -index)-list.offset)
            end
            return
        end
    end
    G.Feedback(L.STAR_MISSING)
end

local function build(p,sources)
    p.tabs=W.Tabs(p,{L.MATERIALS,L.RESULTS},12,8,210,function(i)
        G.Show(i==1 and "starred" or "starredSources")
    end)
    W.Select(p.tabs[sources and 2 or 1],true)
    p.empty=W.Text(p,sources and L.EMPTY_SOURCES or L.EMPTY_STARS,14,80,1140,45,17,"muted")
    p.rows={}
    local records={}
    p.list=W.Scroll(p,1170,68,24,448,0,7,function(offset)
        for i,b in ipairs(p.rows) do
            local entry=records[offset+i]
            b.record=entry
            b:SetShown(entry~=nil)
            if entry then
                b.title:SetText(entry.title)
                b.context:SetText(entry.context)
                b.icon:SetTexture(G.ItemTexture(entry.item or {}))
            end
        end
    end)
    for i=1,7 do
        local b=W.Frame("Frame",p,12,68+(i-1)*64,1146,62)
        b.icon=W.Icon(b,8,14,"INV_Misc_QuestionMark",32)
        b.title=W.Text(b,"",55,sources and 2 or 14,780,30,17)
        b.context=W.Text(b,"",55,31,780,24,14,"muted")
        b.review=W.Button(b,L.REVIEW,847,12,138,function()review(b)end)
        b.remove=W.Button(b,L.REMOVE,998,12,140,function()
            T.ToggleStar(b.record.key)
            p.refreshStars()
        end,"paper")
        W.Rule(b,0,61,1140)
        for _,frame in ipairs({b,b.review,b.remove}) do
            T.Wheel(frame,function(d)p.list:Step(d)end)
        end
        p.rows[i]=b
    end
    function p.refreshStars()
        records=entries(sources)
        p.empty:SetShown(#records==0)
        p.list.total=#records
        p.list:SetShown(#records>7)
        p.list:Step(0)
    end
end
G.builders.starred=function(p) build(p,false) end
G.builders.starredSources=function(p) build(p,true) end

function G.StarShelf(p,card,bind)
    local parent=p.collections
    W.Text(parent,L.SAVED,12,0,1100,28,20)
    W.Rule(parent,12,31,1180)
    local empty=W.Text(parent,L.EMPTY_STARS,12,44,1100,40,16,"muted")
    local cards,offset={},0
    local prev,nextPage
    for i=1,4 do cards[i]=card(parent,12+(i-1)*280,42,266,78) end
    local function draw(delta)
        local list={}
        for _,record in ipairs(entries(false)) do
            if record.item then list[#list+1]=record.item end
        end
        if not delta then offset=0 end
        offset=math.max(0,math.min(math.max(0,#list-4),offset+(delta or 0)))
        for i,b in ipairs(cards) do bind(b,list[offset+i]) end
        empty:SetShown(#list==0)
        prev:SetShown(#list>4);nextPage:SetShown(#list>4)
        prev:SetEnabled(offset>0);nextPage:SetEnabled(offset+4<#list)
    end
    prev=W.Button(parent,"<",1146,42,36,function()draw(-4)end,"paper",34)
    nextPage=W.Button(parent,">",1146,84,36,function()draw(4)end,"paper",34)
    p.starCards=cards
    p.refreshStars=function()if J.query=="" then draw() end end
end

local refresh=G.RefreshJourney
function G.RefreshJourney()
    refresh()
    local p=G.pages[G.current]
    if p and p.refreshStars then p.refreshStars() end
    if G.materialHeader and G.materialHeader:IsShown() and J.item then
        local on=T.stars["item:"..J.item.id]
        G.materialHeader.star.icon:SetTexCoord(on and 0 or .5,on and .5 or 1,0,.5)
    end
end
