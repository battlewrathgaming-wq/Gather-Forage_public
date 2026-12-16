-- Inspect the included site links only. No target, route or loot writes.
local _,G,N=...
local W,L=G.W,G.L
local H=N.hideHUD
local cards={}
G.creatureCards=cards
local sites,planning,arrival
function N.SetCreatureSites(index) sites=index end

local function collect(result,site,only)
    if not site or site.sourceKind~="npc" then return end
    for _,link in ipairs(site.links) do
        local id,key=link.itemID,link.sourceKey
        if not only or id==only then
            local tab=result[id]
            if not tab then tab={id=id,byKey={}};result[id]=tab end
            local row=tab.byKey[key]
            local method=L.targets.method[link.method] or link.method
            if not row then
                local npc=tonumber(key:match(":(%d+)$"))
                row={key=key,id=npc,name=link.name or (npc and string.format(L.SK_CREATURE_ID,npc)) or key,method=method}
                tab.byKey[key]=row
                tab[#tab+1]=row
            elseif row.method~=method then row.method=L.targets.multiple end
        end
    end
end
local function finish(tab)
    table.sort(tab,function(a,b)
        if a.name==b.name then return a.key<b.key end
        return a.name<b.name
    end)
    tab.byKey=nil
    tab.index=1
    return tab
end
local function roster(area,rows)
    local byItem,tabs={},{}
    for _,p in ipairs(area.members) do
        for key in pairs(p.sourceKeys or {}) do
            local site=sites[key]
            if site then
                for id in pairs(p.itemIDs) do
                    if site.itemIDs[id] then collect(byItem,site,id) end
                end
            end
        end
    end
    for _,item in ipairs(rows) do
        if byItem[item.id] and not item.fadeAt then tabs[#tabs+1]=finish(byItem[item.id]) end
    end
    return tabs
end

-- At most three map resolvers and three arrival resolvers. Only positive
-- display IDs enter the session cache. Never wait for a model to show text.
local displays,order={},{}
local function release(slot)
    slot.wait=nil
    if slot.model and slot.modelActive then
        slot.modelActive=false
        slot.model:SetScript("OnModelLoaded",nil)
        slot.model:Hide()
        slot.model:ClearModel()
    end
end
local function paint(slot,display)
    local ok,result=pcall(SetPortraitTextureFromCreatureDisplayID,slot.face,display)
    if ok and result~=false then slot.face:Show();slot.label:Hide() end
end
local function resolve(slot,dt)
    local req=slot.wait
    if not req then return end
    req.elapsed=req.elapsed+dt
    if req.elapsed<req.check then return end
    req.check=req.elapsed+.1
    local ok,d=pcall(slot.model.GetDisplayInfo,slot.model)
    if ok and type(d)=="number" and d>0 and (req.loaded or d~=req.before) then
        release(slot)
        if not displays[req.id] then
            if #order==64 then displays[table.remove(order,1)]=nil end
            order[#order+1]=req.id
        end
        displays[req.id]=d
        paint(slot,d)
    elseif req.elapsed>=5 then release(slot) end
end
local function portrait(slot,row,index)
    if slot.row==row then return end
    release(slot)
    slot.row=row
    slot.face:Hide();slot.face:SetTexture(nil)
    slot.label:SetText(tostring(index));slot.label:Show()
    local npc=row.id
    if not npc or type(SetPortraitTextureFromCreatureDisplayID)~="function" then return end
    if displays[npc] then paint(slot,displays[npc]);return end
    if slot.model==nil then
        local ok,m=pcall(CreateFrame,"PlayerModel",nil,slot)
        if not ok or not m or not m.SetCreature or not m.GetDisplayInfo or not m.ClearModel then
            if ok and m then m:Hide() end
            slot.model=false;return
        end
        slot.model=m;m:SetSize(1,1);m:SetPoint("CENTER");m:SetAlpha(0)
    end
    local m=slot.model
    if not m then return end
    slot.modelActive=true
    m:Show();m:ClearModel()
    local _,before=pcall(m.GetDisplayInfo,m)
    local req={id=npc,before=before,elapsed=0,check=0}
    slot.wait=req
    m:SetScript("OnModelLoaded",function()if slot.wait==req then req.loaded=true end end)
    if not pcall(m.SetCreature,m,npc) then release(slot);return end
    resolve(slot,0)
end

local function over(f)
    return f.IsMouseOver and f:IsMouseOver(5,-5,-5,5)
end
local function close(f)
    f:SetScript("OnUpdate",nil)
    f.fading=nil
    for _,b in ipairs(f.slots) do release(b);b.row=nil end
    f.tabs,f.pin,f.area,f.rows=nil,nil,nil,nil
    f:Hide()
end
local function draw(f)
    local tab=f.tabs[f.which]
    local i=tab.index
    local row=tab[i]
    local meta=G.expanded.catalog[tab.id]
    f.item:SetTexture(meta.iconID or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.material:SetText(meta.name)
    f.name:SetText(row.name)
    if f.method then f.method:SetText(row.method) end
    f.elapsed=0
    if f.hud and H then
        H.Draw(f,portrait,release)
    elseif f.hud then
        f.swap:SetShown(#f.tabs>1)
        f.position:SetText(string.format(L.SK_CREATURE_POSITION,i,#tab))
        f.prev:SetShown(#tab>1);f.next:SetShown(#tab>1)
        portrait(f.slots[1],row,i)
    else
        f.position:SetText(#tab==1 and L.SK_ONE_CREATURE or string.format(L.SK_CREATURE_COUNT,#tab))
        f.more:SetShown(#tab>3)
        f.more.label:SetText(f.open and "-" or string.format(L.SK_MORE_CREATURES,#tab-3))
        for j,b in ipairs(f.slots) do
            local k=j==3 and math.max(3,i) or j
            b.index=k;b:SetShown(tab[k]~=nil)
            if tab[k] then W.Select(b,k==i);portrait(b,tab[k],k) end
        end
        local count=f.open and math.min(5,#tab) or 0
        local paged=f.open and #tab>5
        for j,b in ipairs(f.list) do
            local k=f.offset+j
            b:SetShown(j<=count and tab[k]~=nil)
            if b:IsShown() then
                b.index=k
                b.label:SetText(k..". "..tab[k].name)
                W.Select(b,i==k)
            end
        end
        f.prev:SetShown(paged);f.next:SetShown(paged)
        f:SetHeight(146+count*27+(paged and 34 or 0))
    end
end
local function step(f,delta)
    local tab=f.tabs[f.which]
    if f.hud then tab.index=(tab.index-1+delta)%#tab+1
    else f.offset=((f.offset/5+delta)%math.ceil(#tab/5))*5 end
    draw(f)
end
local function update(f,dt)
    if not f.hud then
        local pin=f.pin
        if not pin.panel or pin.panel.placing or not pin:IsShown() then close(f);return end
        if pin.panel.hover==pin or over(f) then f.away=0 else f.away=f.away+dt end
        if f.away>=.32 then close(f);return end
    end
    local pending=false
    for _,slot in ipairs(f.slots) do
        if slot.wait then resolve(slot,dt);pending=pending or slot.wait~=nil end
    end
    if f.hud then
        if #f.tabs[f.which]>1 then
            f.elapsed=over(f) and 0 or f.elapsed+dt
            if f.elapsed>=(H and H.interval or 6) then step(f,1) end
        elseif not pending then f:SetScript("OnUpdate",nil) end
    end
end
local function create(parent,hud)
    if hud and H then
        local card
        card=H.Card(parent,step,function()
            card.which=card.which%#card.tabs+1
            draw(card);card:SetScript("OnUpdate",update)
        end)
        return card
    end
    local width=hud and 220 or 258
    local f=W.Frame("Frame",parent,0,0,width,hud and 116 or 146)
    W.Skin(f,hud and "leather" or "paper")
    f:Hide();f:EnableMouse(true);f:SetClampedToScreen(true)
    f.hud=hud;f.slots={}
    f:ClearAllPoints()
    local ink=hud and "cream" or "ink"
    local muted=hud and "gold" or "muted"
    local bar=W.Frame("Frame",f,4,4,width-8,36)
    W.Skin(bar,"leather")
    f.item=W.Icon(bar,8,6,nil,24)
    f.material=W.Text(bar,"",40,3,width-90,30,14,"cream")
    f.name=W.Text(f,"",7,hud and 85 or 112,width-14,28,13,ink,"CENTER")
    f.method=W.Text(f,"",hud and 95 or 13,hud and 45 or 40,113,20,12,muted)
    f.position=W.Text(f,"",hud and 95 or 128,hud and 65 or 40,116,20,12,muted,hud and "LEFT" or "RIGHT")
    local function pick(b)
        if hud then step(f,1);return end
        f.tabs[1].index=b.index;f.open=false;draw(f)
    end
    for j=1,hud and 1 or 3 do
        local b=W.Button(f,"",hud and 42 or 13+(j-1)*60,hud and 41 or 63,46,pick,"leather",46)
        b.face=b:CreateTexture(nil,"OVERLAY");b.face:SetPoint("CENTER");b.face:SetSize(37,37)
        f.slots[j]=b
    end
    f.prev=W.Button(f,"<",9,hud and 49 or 281,30,function()step(f,-1)end,"leather",27)
    f.next=W.Button(f,">",width-39,hud and 49 or 281,30,function()step(f,1)end,"leather",27)
    if hud then
        f.swap=W.Button(bar,">",width-44,3,30,function()
            f.which=f.which%#f.tabs+1;draw(f);f:SetScript("OnUpdate",update)
        end,"paper",30)
    else
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f.more=W.Button(f,"",191,69,55,function()
            f.open=not f.open;f.offset=math.floor((f.tabs[1].index-1)/5)*5;draw(f)
        end,"leather",34)
        f.list={}
        for j=1,5 do
            local b=W.Button(f,"",8,143+(j-1)*27,width-16,pick,"paper",27)
            b.label:SetFont("Fonts\\FRIZQT__.TTF",12,"");f.list[j]=b
        end
    end
    return f
end

local function displayGroup(pin)
    local g=pin.group
    local items={}
    for _,site in ipairs(g.creatures) do collect(items,site,g.materialID) end
    local tab=items[g.materialID]
    if not tab then return end
    planning=planning or create(UIParent,false)
    local f=planning
    cards.planning=f
    f.tabs,f.which,f.pin,f.offset,f.away,f.open={finish(tab)},1,pin,0,0,false
    f:ClearAllPoints()
    -- Expand down from a stable header, favouring the less crowded side.
    local x=pin:GetCenter()
    local centre=x and x*pin:GetEffectiveScale()/UIParent:GetEffectiveScale()
    local right=0
    for _,site in ipairs(g.creatures) do if site.x>(g.pinX or 1) then right=right+1 end end
    local left=centre and centre>280 and (centre>UIParent:GetWidth()-280 or right*2>#g.creatures)
    f:SetPoint(left and "TOPRIGHT" or "TOPLEFT",pin,left and "LEFT" or "RIGHT",left and -4 or 4,72)
    f:Show();draw(f);f:SetScript("OnUpdate",update)
end

-- Passing the pointer across the map should not start model lookups.
local dwell
function G.CreatureDetail(pin,released)
    if dwell and (not released or dwell.pin==released) then
        dwell:SetScript("OnUpdate",nil);dwell.pin=nil
    end
    if released and (not planning or planning.pin~=released) then return end
    if planning and planning.pin==pin then return end
    if planning then close(planning) end
    if not pin or not pin.group or not pin.group.creatures then return end
    dwell=dwell or CreateFrame("Frame")
    cards.dwell=dwell
    dwell.pin=pin;dwell.elapsed=0
    dwell:SetScript("OnUpdate",function(self,dt)
        local p=self.pin
        self.elapsed=self.elapsed+dt
        local valid=p.panel and p.panel.hover==p and p:IsShown() and not p.panel.placing
        if valid and self.elapsed<.25 then return end
        self:SetScript("OnUpdate",nil);self.pin=nil
        if valid then displayGroup(p) end
    end)
end

local function labels(view,visible)
    view.more:SetShown(visible)
    for i,b in ipairs(view.nearby) do
        b.name:SetShown(visible)
        b.icon:SetShown(visible and view.list and view.list[i]~=nil or false)
    end
end
local function placeArrival(f,view)
    local x,y=view.frame:GetCenter()
    local below=x and UIParent:GetWidth()-x<(H and 395 or 330)
    if x and y and Minimap and Minimap.IsVisible and Minimap:IsVisible() then
        local mx,my=Minimap:GetCenter()
        if mx and my then
            local scale=Minimap:GetEffectiveScale()/UIParent:GetEffectiveScale()
            below=below or (math.abs(x+212-mx*scale)<118+Minimap:GetWidth()*scale/2
                and math.abs(y-my*scale)<78+Minimap:GetHeight()*scale/2)
        end
    end
    f:ClearAllPoints()
    if below and y and y>(H and 425 or 287) then
        -- Leave the node distance and run label clear during mixed guidance.
        f:SetPoint("TOP",view.frame,"BOTTOM",-24,view.item and -70 or -30)
    elseif below and H then f:SetPoint("BOTTOM",view.frame,"TOP",0,12)
    else f:SetPoint("LEFT",view.frame,"RIGHT",14,-4) end
end
-- Layout uses a separate instance of the current HUD card. Never borrow the
-- live roster, spin up a portrait resolver or publish an encounter.
function N.LayoutCard(parent)
    local f=create(parent,true)
    local meta=G.expanded.catalog[2318]
    f.item:SetTexture(meta.iconID)
    f.material:SetText(meta.name)
    f.name:SetText(L.HUD_CREATURE)
    f.position:SetText(string.format(L.SK_CREATURE_POSITION,2,4))
    if H then H.Sample(f,paint);return f end
    f.swap:Hide()
    f.slots[1].label:SetText("2")
    paint(f.slots[1],1056)
    for _,b in ipairs({f.slots[1],f.prev,f.next}) do b:Disable() end
    return f
end
N.PlaceArrival=placeArrival
local lastView,lastArea,lastRows
function N.HasArrival()
    return lastArea and lastRows
end
function N.RefreshArrival()
    if lastView then N.Arrival(lastView,lastArea,lastRows) end
end
local function fade(f,dt)
    f.fading=math.max(0,f.fading-dt/.22)
    f:SetAlpha(f.fading)
    if f.fading==0 then f:Hide();f:SetScript("OnUpdate",nil) end
end
local function quiet(f)
    if f.fading then return end
    f.swap:EnableMouse(false)
    for _,b in ipairs(f.slots) do
        b:EnableMouse(false);release(b);b.row=nil
    end
    f.fading=1
    f:SetScript("OnUpdate",fade)
end
function N.Arrival(view,area,rows)
    if G.displays then
        lastView,lastArea,lastRows=view,area,rows
        local visible=G.displays.arrival
        if H then view.nearTitle:Hide();labels(view,false) end
        if H and visible and G.displays.quiet then
            if arrival and arrival.area then
                if not area or area~=arrival.area or rows~=arrival.rows then close(arrival)
                else quiet(arrival) end
            end
            return
        end
        if not visible then
            if arrival and arrival.area then close(arrival) end
            view.hudDisabled=true
            view.nearTitle:Hide();labels(view,false)
            return
        elseif view.hudDisabled then
            if not H then view.nearTitle:Show();labels(view,true) end
            view.hudDisabled=nil
        end
    end
    if arrival and arrival.area==area and arrival.rows==rows then
        if arrival.fading then
            arrival.fading=nil;arrival:SetAlpha(1)
            arrival:Show();draw(arrival);arrival:SetScript("OnUpdate",update)
        end
        return
    end
    if arrival and arrival.area then close(arrival);if not H then labels(view,true) end end
    if not area or not rows or not sites then return end
    local tabs=roster(area,rows)
    if #tabs==0 then return end
    arrival=arrival or create(view.frame,true)
    local f=arrival
    if G.displays then G.displays.PlaceArrival(f,view)
    else placeArrival(f,view) end
    cards.arrival=f
    f.area,f.rows,f.tabs,f.which=area,rows,tabs,1
    labels(view,false)
    if H then f:SetAlpha(1)
    else
        view.nearTitle:ClearAllPoints()
        view.nearTitle:SetPoint("BOTTOMLEFT",f,"TOPLEFT",5,2)
    end
    f:Show();draw(f);f:SetScript("OnUpdate",update)
end
function N.ClearArrival()
    lastView,lastArea,lastRows=nil,nil,nil
    if arrival then close(arrival) end
    sites=nil
end
