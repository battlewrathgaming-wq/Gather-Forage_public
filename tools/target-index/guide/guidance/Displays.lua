-- Behaviour owns the visibility draft. The layout editor has its own commit
-- boundary and never enters the session, tracking or planning controllers.
local _,G,N=...
local W,L,T=G.W,G.L,G.targets
local H=N.hideHUD
local D={goals=false,arrival=true}
G.displays=D
local edit,tracker
local function locate(frame,p)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER",UIParent,"TOPLEFT",p.x*UIParent:GetWidth(),-p.y*UIParent:GetHeight())
end
local function read(frame)
    local x,y=frame:GetCenter()
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if x and y and w>0 and h>0 then
        return {x=math.max(0,math.min(1,x/w)),y=math.max(0,math.min(1,1-y/h))}
    end
end
local function placeCard(f,view,p)
    if p then locate(f,p) else N.PlaceArrival(f,view) end
end
function D.PlaceArrival(f,view)
    placeCard(f,view,D.cardAt)
end
local function placeGoals(f,p)
    if p then locate(f,p)
    else f:ClearAllPoints();f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",175,-170) end
end

-- The same bounded rows display either real bag progress or isolated examples.
local function goalFrame(parent)
    local f=H.Goals(parent)
    if parent==UIParent then
        f.fold=W.Frame("Button",f,12,3,232,30)
        W.Bind(f.fold,"OnClick","fold goals",function()
            f.folded=not f.folded
            D.UpdateGoals()
        end)
    end
    return f
end
local function fill(f,entries,example,compact)
    local n,done=0,0
    for _,entry in ipairs(entries) do
        if entry.goal then
            n=n+1
            if entry.complete then done=done+1 end
            local row=f.rows[n]
            if row then
                local meta=G.expanded.catalog[entry.id]
                row.icon:SetTexture(meta.iconID);row.icon:Show()
                H.Progress(row,entry,example)
                row.name:SetText(meta.name)
                row.count:SetText(example and string.format(L.GOAL_TOTAL,entry.amount,entry.goal) or G.goals.label(entry))
            end
        end
    end
    f.more:SetText(n>3 and string.format(L.HUD_MORE,n-3) or "")
    H.GoalState(f,n,done,compact)
    f:SetShown(n>0)
end
function D.UpdateGoals()
    if not D.goals or edit and edit.open or not G.goals or not next(G.journey.selected) then
        if tracker then tracker:Hide() end
        return
    end
    if not tracker then
        for _,entry in ipairs(G.journey.selected) do
            if entry.goal then tracker=goalFrame(UIParent);D.tracker=tracker;break end
        end
    end
    if tracker then
        fill(tracker,G.journey.selected,false,D.combat)
        placeGoals(tracker,D.goalsAt)
    end
end
function D.Load(db,position)
    D.goals=db.goals==true
    D.arrival=db.arrival~=false
    for _,k in ipairs({"goalsAt","cardAt"}) do
        local p=db[k]
        D[k]=type(p)=="table" and position(p.x,p.y) or nil
    end
    D.UpdateGoals()
end
function D.Save()
    return {goals=D.goals,arrival=D.arrival,goalsAt=D.goalsAt,cardAt=D.cardAt}
end
function D.Draft(d)
    d.showGoals,d.showArrival=D.goals,D.arrival
end
function D.Changed(d)
    return d.showGoals~=nil and (d.showGoals~=D.goals or d.showArrival~=D.arrival)
end
function D.Apply(d)
    if not D.Changed(d) then return end
    D.goals,D.arrival=d.showGoals,d.showArrival
    D.UpdateGoals()
    N.RefreshArrival()
end

local defaultCompass={x=.763,y=.208}
local function place()
    locate(edit.view.frame,edit.compass or defaultCompass)
    placeCard(edit.card,edit.view,edit.cardAt)
    placeGoals(edit.goals,edit.goalsAt)
end
local function drag(frame,key,grip)
    frame:SetMovable(true);frame:SetClampedToScreen(true)
    grip:EnableMouse(true);grip:RegisterForDrag("LeftButton")
    W.Bind(grip,"OnDragStart","layout move",function()
        if edit.combat or key=="compass" and not IsShiftKeyDown() then return end
        frame:StartMoving();edit.moving=frame
    end)
    W.Bind(grip,"OnDragStop","layout release",function()
        if edit.moving~=frame then return end
        frame:StopMovingOrSizing();edit.moving=nil
        edit[key]=read(frame) or edit[key]
        place()
    end)
end
local samples={{id=2318,amount=18,goal=20},{id=2589,amount=1,goal=3},{id=2770,amount=12,goal=20}}
local function combat(on)
    edit.combat=on
    edit.card:SetShown(not on)
    edit.toggle.label:SetText(on and L.HUD_RETURN or L.HUD_COMBAT)
    edit.goalGrip:SetShown(not on)
    fill(edit.goals,samples,true,on)
    edit.save:SetEnabled(not on);edit.reset:SetEnabled(not on)
end
local function finish(save)
    if not edit or not edit.open then return end
    local v=G.behaviour.page
    if edit.moving then edit.moving:StopMovingOrSizing();edit.moving=nil end
    if save then
        D.goalsAt,D.cardAt=edit.goalsAt,edit.cardAt
        G.SetCompassPosition(edit.compass)
    end
    edit.open=false;edit.root:Hide()
    v.arranging=nil
    D.UpdateGoals()
    if not edit.dismiss then
        G.root:Show()
        G.behaviour.Refresh(save and L.HUD_SAVED or nil)
    else v.context,v.draft=nil,nil end
end
function D.Dismiss()
    if edit and edit.open then
        edit.dismiss=true;finish(false);edit.dismiss=nil
    end
end
local function makeEditor()
    local name="GatherNextFieldGuideLayout"
    local root=CreateFrame("Frame",name,UIParent)
    root:Hide();root:SetAllPoints(UIParent);root:SetFrameStrata("DIALOG")
    table.insert(UISpecialFrames,name)
    edit={root=root,view=N.cue.Create(root),goals=goalFrame(root),card=N.LayoutCard(root)}
    D.editor=edit
    local view=edit.view
    local ore=G.expanded.catalog[2770]
    view:Paint({target=42,run=-32,onRun=true,closeness=100,yards=151,status=L.SK_FOLLOWING,
        item={name=ore.name,icon=ore.iconID,suffix=""}})
    view.frame:Show()
    drag(view.frame,"compass",W.Frame("Frame",view.frame,30,30,116,116))
    edit.goalGrip=W.Frame("Frame",edit.goals,12,3,232,30)
    drag(edit.goals,"goalsAt",edit.goalGrip)
    local heading=W.Frame("Frame",edit.card,12,3,196,30)
    drag(edit.card,"cardAt",heading)
    local bar=W.Frame("Frame",root,0,0,650,86)
    bar:ClearAllPoints();bar:SetPoint("BOTTOM",root,"BOTTOM",0,130)
    bar:SetClampedToScreen(true);W.Skin(bar,"paper");bar:EnableMouse(true)
    bar:SetFrameLevel(root:GetFrameLevel()+20)
    W.Text(bar,L.HUD_LAYOUT,16,6,245,29,16)
    W.Text(bar,L.HUD_MOVE,264,6,370,29,14,"muted","RIGHT")
    edit.toggle=T.Button(bar,L.HUD_COMBAT,12,39,184,34,function()combat(not edit.combat)end,true)
    edit.reset=T.Button(bar,L.HUD_RESET,202,39,156,34,function()
        edit.compass,edit.goalsAt,edit.cardAt=nil,nil,nil;place()
    end,true)
    edit.cancel=T.Button(bar,L.BH_CANCEL,364,39,110,34,function()finish(false)end,true)
    edit.save=T.Button(bar,L.HUD_SAVE,480,39,158,34,function()finish(true)end)
    W.Bind(root,"OnHide","cancel layout",function()finish(false)end)
    W.Bind(root,"OnSizeChanged","fit layout",function()if edit.open then place() end end)
end
local function arrange(v)
    if not v.draft or v.arranging or D.combat or G.guidance.adapter.pending or N.engine.seekerRun then return end
    if not edit then makeEditor() end
    edit.goalsAt,edit.cardAt,edit.compass=D.goalsAt,D.cardAt,G.CompassPosition()
    combat(false)
    v.arranging,edit.open=true,true
    G.root:Hide();D.UpdateGoals()
    edit.root:Show();place()
end
function D.Refresh(v,busy)
    busy=busy or D.combat
    v.showGoals:Mark(v.draft.showGoals)
    v.showArrival:Mark(v.draft.showArrival)
    v.arrange:SetEnabled(not busy)
    v.arrange:SetAlpha(busy and .5 or 1)
    v.busy=busy and true or false
end
function D.Build(v,refresh)
    local row=W.Panel(v.frame,12,393,1178,55,"paper")
    W.Text(row,L.HUD_TITLE,22,8,221,38,19)
    local function toggle(key,label,x,width)
        local function change()
            if not v.draft then return end
            v.draft[key]=not v.draft[key];refresh(v)
        end
        local b=T.Check(row,x,11,change)
        v[key]=b
        T.Tip(b,function()return L.HUD_HINT end)
        local hit=W.Frame("Button",row,x+34,10,width,34)
        W.Text(hit,label,6,0,width-6,34,16)
        W.Bind(hit,"OnClick",label,change)
    end
    toggle("showGoals",L.HUD_GOALS,263,180)
    toggle("showArrival",L.HUD_ARRIVAL,521,300)
    v.arrange=T.Button(row,L.HUD_SETUP,928,10,226,35,function()arrange(v)end)
    T.Tip(v.arrange,function()return v.busy and L.HUD_BUSY or L.HUD_MOVE end)
end

-- Event-driven except for the brief return delay. Re-evaluate the latest
-- area on return, since guidance may have changed or ended in combat.
local events=CreateFrame("Frame")
D.events=events
local function resume(self,dt)
    self.remaining=self.remaining-dt
    if self.remaining>0 then return end
    self:SetScript("OnUpdate",nil)
    D.quiet=false
    N.RefreshArrival()
end
local function combatEvent(self,event)
    local on=event=="PLAYER_REGEN_DISABLED"
    if event=="PLAYER_ENTERING_WORLD" then on=UnitAffectingCombat("player") and true or false end
    self:SetScript("OnUpdate",nil)
    D.combat=on
    if on then
        D.quiet=true
        D.Dismiss()
    elseif D.quiet and D.arrival and N.HasArrival() and event=="PLAYER_REGEN_ENABLED" then
        self.remaining=2.5
        self:SetScript("OnUpdate",resume)
    else D.quiet=false end
    D.UpdateGoals()
    N.RefreshArrival()
    local v=G.behaviour.page
    if v and v.draft and v.frame:IsShown() then G.behaviour.Refresh() end
end
for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do events:RegisterEvent(event) end
events:SetScript("OnEvent",combatEvent)
