-- Targets is a page in the existing Field Guide. Materials owns the list and quantities.
local _,G=...
local N=G.targets
if not N then return end
local W,L,D=G.W,N.L,N.data
local button,tip,wheel,starIcon,check,icon=N.Button,N.Tip,N.Wheel,N.StarIcon,N.Check,N.Icon
function G.builders.targets(p)
G.SeekerTabs(p,2)
local root,status=G.root,G.status
local page=W.Frame("Frame",p,-16,46,1240,504)
local U={rows={},tiles={}}
N.ui=U
local function view() return N.state,N.list,N.zone end
local function toggle(r)
    N.SetChoice(r,not N.Included(r))
    N.Targets()
end

local function current()
    local m=view().current
    return m,m and m.tabs[m.tab]
end
local function hideMenu()
    if U.menu and U.menu:IsShown() then
        U.menu:Hide();U.shield:Hide()
        for _,row in ipairs(U.rows) do row.actions:SetShown(row.selected) end
    end
end

local function selectTile(m)
    N.state.current=m
    N.Targets()
end
U.zone=W.Text(page,"",32,0,850,31,21)
U.range=W.Text(page,"",910,0,291,31,15,"muted","RIGHT")
local function shift(delta)
    local state,list=view()
    state.offset=math.min(math.max(0,#list-4),math.max(0,state.offset+delta))
    N.DrawRail()
end
for i=1,4 do
    local tile=button(page,"",30+(i-1)*297,33,289,60,function(b)selectTile(b.material)end,true)
    U.tiles[i]=tile
    tile.art=W.Icon(tile,12,9,nil,42)
    tile.name=W.Text(tile,"",66,4,215,28,17)
    tile.count=W.Text(tile,"",66,30,215,25,15,"muted")
    wheel(tile,shift)
end
U.rail=W.Frame("Frame",page,30,95,1180,24)
U.left=button(U.rail,"<",0,0,28,24,function()shift(-1)end,true)
U.right=button(U.rail,">",1152,0,28,24,function()shift(1)end,true)
local track=W.Panel(U.rail,32,2,1116,20,"inset")
local slider=CreateFrame("Slider",nil,track);U.slider=slider
slider:SetOrientation("HORIZONTAL");slider:SetValueStep(1)
slider:SetPoint("TOPLEFT",4,-2);slider:SetSize(1108,16)
local thumb=slider:CreateTexture(nil,"ARTWORK")
thumb:SetColorTexture(.48,.29,.11,1);slider:SetThumbTexture(thumb)
slider:EnableMouse(true);wheel(slider,shift)
W.Bind(slider,"OnValueChanged","rail",function(_,v)
    if not U.sync then view().offset=math.floor(v+.5);N.DrawRail(true)end
end)
function N.DrawRail(drag)
    local state,list,zone=view()
    local offset,total=state.offset,#list
    U.zone:SetText(G.L.ZONE_NAMES[G.journey.seekerZone])
    U.range:SetText(total>4 and string.format(L.range,offset+1,offset+4,total)or string.format(L.zone,total))
    U.rail:SetShown(total>4)
    for i,b in ipairs(U.tiles) do
        local m=list[offset+i]
        b.material=m;b:SetShown(m~=nil)
        if m then
            icon(b.art,m);b.name:SetText(m.item.name)
            b.count:SetText(string.format(L.total,N.Total(m)))
            W.Select(b,m==state.current)
        end
    end
    U.left:SetEnabled(offset>0);U.right:SetEnabled(offset+4<total)
    if not drag and total>4 then
        U.sync=true
        if U.max~=total then
            thumb:SetSize(1108*4/total,14)
            slider:SetMinMaxValues(0,total-4);U.max=total
        end
        slider:SetValue(offset);U.sync=nil
    end
end
local body=W.Frame("Frame",page,30,120,1180,342)
U.body=body
U.title=W.Text(body,"",4,0,338,40,22)
U.node=button(body,"",0,44,1180,44,function()local m=current();G.OpenInspection("source",m.node)end,true)
U.node.art=W.Icon(U.node,12,6,nil,32)
U.node.name=W.Text(U.node,"",58,1,615,42,18)
U.node.seen=W.Text(U.node,"",720,1,275,42,16,"muted","RIGHT")
U.node.tick=check(U.node,1076,6,function()toggle(current().node)end)
tip(U.node,function()return L.loc end)
local tableFrame=W.Frame("Frame",body,0,44,1180,295)
U.sort=button(tableFrame,"",593,0,166,34,function()
    for _,row in ipairs(U.rows) do row.actions:Hide() end
    U.menu:Show();U.shield:Show()
end,true)
W.Text(tableFrame,L.sort,499,0,85,34,15,"muted","RIGHT")
U.bulk=button(tableFrame,"",849,0,142,34,function()local _,t=current();N.Bulk(t);N.Targets()end)
U.clear=button(tableFrame,L.clear,998,0,182,34,function()local _,t=current();N.Clear(t);N.Targets()end,true)
tip(U.clear,function()return L.clearHint end)
U.kinds={}
for i=1,2 do
    U.kinds[i]=button(tableFrame,"",(i-1)*246,0,238,34,function()
        local m=current();m.tab=i;N.Targets()
    end,true)
end
local headers={}
for i,v in ipairs({L.target,L.reported,L.seen,L.include})do
    headers[i]=W.Text(tableFrame,v,({12,716,900,1030})[i],37,({275,139,92,124})[i],28,16,"muted",
        i==1 and "LEFT" or i==4 and "CENTER" or "RIGHT")
end
local function drawRows(offset)
    local m,t=current()
    if not m then return end
    t.offset=offset
    for i,b in ipairs(U.rows) do
        local r=t.rows[offset+i]
        b.entry=r
        b:SetShown(i<=U.list.visible and r~=nil)
        if b:IsShown() then
            local focused=r==t.focus
            W.Select(b,focused)
            b.title:SetWidth(focused and 348 or 675)
            local suffix=r.duplicate and ("  ·  "..r.source.id)or ""
            if m.item.primary=="skinning" and r.source.kind=="npc" then suffix="  ·  "..L.method[r.method] end
            b.title:SetText(r.name..suffix)
            b.rate:SetText(r.rate>=(G.expanded and 0 or 1) and string.format("%.2f%%",r.rate/100)or L.unknown)
            b.seen:SetText(r.seen)
            b.tick:Mark(N.Included(r))
            b.actions:SetShown(focused and not U.menu:IsShown())
            b.starKey=r.mapID.."/"..m.item.id.."/"..r.key
            b.starArt:SetTexCoord(N.stars[b.starKey] and 0 or .5,N.stars[b.starKey] and .5 or 1,0,.5)
        end
    end
    U.count:SetText(#t.rows>0 and string.format(L.count,offset+1,math.min(offset+U.list.visible,#t.rows),#t.rows)or "")
end
U.list=W.Scroll(tableFrame,1160,67,20,228,0,6,drawRows)
local function scroll(d)U.list:Step(d)end
for i=1,6 do
    local b=button(tableFrame,"",0,67+(i-1)*38,1156,37,function(self)
        local _,t=current();t.focus=self.entry;drawRows(t.offset)
    end,true)
    U.rows[i]=b
    b.title=W.Text(b,"",12,0,348,37,16);b.title:SetWordWrap(false)
    b.rate=W.Text(b,"",720,0,135,37,16,"ink","RIGHT")
    b.seen=W.Text(b,"",905,0,87,37,16,"ink","RIGHT")
    b.tick=check(b,1076,2,function()toggle(b.entry)end)
    b.actions=W.Frame("Frame",b,365,1,345,35)
    b.star=button(b.actions,"",0,0,38,35,function()
        N.stars[b.starKey]=not N.stars[b.starKey] or nil;N.Targets()
    end)
    b.star.role="paper";W.Select(b.star,false)
    b.starArt=starIcon(b.star,6,5,25)
    tip(b.star,function()return N.stars[b.starKey] and L.starred or L.starHint end)
    b.wow=button(b.actions,L.wow,44,0,118,35,function()N.Link(b.entry)end)
    b.loc=button(b.actions,L.loc,168,0,166,35,function()G.OpenInspection("source",b.entry)end)
    tip(b,function()return b.entry.name.."  ·  "..b.entry.source.id end)
    for _,w in ipairs({b,b.tick,b.star,b.wow,b.loc})do wheel(w,scroll)end
end
U.shield=W.Frame("Button",root,0,0,1240,800)
U.shield:SetFrameLevel(root:GetFrameLevel()+30)
U.shield:SetScript("OnClick",hideMenu);U.shield:Hide()
U.menu=W.Panel(tableFrame,593,35,164,119,"leather")
U.menu:SetFrameLevel(root:GetFrameLevel()+34);U.menu:EnableMouse(true);U.menu:Hide()
U.orders={}
for i,text in ipairs(L.sorts) do
    U.orders[i]=button(U.menu,text,5,5+(i-1)*36,154,36,function()
        local _,t=current();N.Sort(t,i);N.Targets()
    end)
end
tip(U.orders[3],function()return L.sortHint end)
U.empty=W.Text(page,"",30,171,1180,150,21,"muted","CENTER")
W.Rule(page,30,464,1180)
U.count=W.Text(page,"",346,466,336,34,14,"muted")
U.explain=W.Text(page,L.seenHint,495,122,440,34,14,"muted","RIGHT")
U.all=button(page,L.all,957,122,253,34,function()local m=current();G.OpenInspection("zone")end)
U.back=button(page,L.back,30,469,261,34,function()G.Show("setup")end)
U.plan=button(page,L.plan.."   >",950,469,258,34,function()G.OpenMap(true)end)
function N.Targets()
    hideMenu()
    N.DrawRail()
    local m,t=current()
    body:SetShown(m~=nil);U.empty:SetShown(not m)
    U.all:SetShown(m~=nil);U.explain:SetShown(m~=nil);U.count:SetShown(m~=nil)
    U.plan:SetShown(m~=nil)
    if G.expanded then G.expanded.targetNodes(body,m) end
    if not m then U.empty:SetText(G.expanded and L.localEmpty or L.unsupported);return end
    local multi=#m.nodes>1
    tableFrame:SetShown(not G.expanded or #m.tabs[1].rows+#m.tabs[2].rows>0)
    U.title:SetText(m.item.name)
    U.node:SetShown(m.node~=nil and not multi)
    if m.node then
        icon(U.node.art,m);U.node.name:SetText(m.node.name.."   /   "..L.method[m.node.method])
        U.node.seen:SetText(string.format(L.positions,m.node.seen))
        U.node.tick:Mark(N.Included(m.node))
    end
    U.bulk:SetEnabled(#t.rows>0);U.sort:SetEnabled(#t.rows>0)
    local held=N.state.held[t.section]
    local count=N.IncludedCount(t)
    U.bulk.label:SetText(count>0 and L.bulkOff or held and string.format(L.restore,held.count) or L.bulkOn)
    U.clear:SetEnabled(count>0 or held~=nil)
    U.clear:SetAlpha(U.clear:IsEnabled() and 1 or .5)
    U.sort.label:SetText(L.sorts[t.sort].."   v")
    for i,b in ipairs(U.orders) do W.Select(b,t.sort==i) end
    for i,b in ipairs(U.kinds) do
        local tab=m.tabs[i]
        b.label:SetText(string.format(L.tab,L.tableNames[i],N.IncludedCount(tab),#tab.rows))
        b:SetEnabled(#tab.rows>0);W.Select(b,i==m.tab)
        b:SetAlpha(#tab.rows>0 and 1 or .48)
    end
    headers[2]:SetText(L.reported..(t.sort==1 and "  v" or ""))
    headers[3]:SetText(L.seen..(t.sort==2 and "  v" or ""))
    tableFrame:ClearAllPoints();tableFrame:SetPoint("TOPLEFT",body,"TOPLEFT",0,multi and -138 or m.node and -93 or -45)
    U.list.visible=multi and 3 or m.node and 5 or 6
    tableFrame:SetHeight(67+38*U.list.visible)
    U.list:SetHeight(38*U.list.visible)
    U.list.total=#t.rows;U.list.offset=t.offset;U.list:Refresh()
    local any=false
    for _,item in ipairs(N.list) do if N.Total(item)>0 then any=true end end
    status:SetText(not any and L.nothing or N.preview and L.loaded or L.hint)
end

W.Bind(p,"OnHide","close sorting",hideMenu)
end
