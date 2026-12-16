-- Full page and compass selector share a draft. Only Apply mutates preferences.
local _,G,N=...
local W,T,K,E,L=G.W,G.targets,G.kit,N.engine,G.L
local pref=E.preferences
local U={preferences=pref}
N.Behaviour,G.behaviour=U,U
local adapter,stop
function U.Bind(b,cancel) adapter,stop=b,cancel end
local function active() return E.seekerRun and E.seekerRun.active and E.seekerRun end
local function posts(z)
    local bucket=K.mapKey==z.id and K or K.buckets and K.buckets[z.id]
    local list,names={},{}
    for _,p in ipairs(bucket and bucket.posts or {}) do
        if p.awake then
            local x,y=G.PostCentre(p,z)
            list[#list+1]={x=x,y=y,radius=p.radius,id=p.id}
            names[#names+1]=p.name
        end
    end
    return list,table.concat(names,", ")
end
local function context()
    if not T.Sync(true) or not T.supported then return {} end
    local z=T.data.zones[T.zone]
    local list,names=posts(z)
    local snap=G.TargetProjection()
    local c={z=z,posts=list,names=names,snap=snap}
    for _,s in ipairs(snap.targets) do
        if s.sourceKind=="npc" then c.creatures=true else c.gather=true end
        if not c.inside then
            for _,p in ipairs(list) do
                if ((s.x-p.x)*z.width)^2+((s.y-p.y)*z.height)^2<=p.radius^2 then c.inside=true;break end
            end
        end
        if c.gather and c.creatures and (c.inside or #list==0) then break end
    end
    return c
end
local function problem(c,o)
    if not c.snap or #c.snap.targets==0 then return L.BH_NO_TARGET end
    if o.mode=="path" then
        if not T.preview or T.preview.snapshot~=c.snap or K.dirty or T.job or #T.preview.eligible==0 then return L.SK_NEED_PLAN end
    elseif o.scope=="posts" and not c.inside then return L.BH_NO_POST end
end
-- Nearest reads selected zone targets directly. Never build a hidden route or
-- borrow a neighbouring zone's posts. The controller applies the area filter.
function U.Nearest(page)
    local c=context()
    local reason=problem(c,pref)
    if reason then return nil,reason end
    return {nearest=true,page=page,snapshot=c.snap,mapID=c.z.id,width=c.z.width,height=c.z.height,
        posts=c.posts,eligible=c.snap.targets}
end
function U.CheckStart(plan)
    local s=plan.snapshot
    if pref.mode~="nearest" or s~=T.snapshot or s.revision~=T.revision or
        s.selectionVersion~=T.choices[s.mapID].header.selectionVersion or T.job then return L.K_DIRTY end
    if plan.page then
        if G.current~="behaviour" or not G.root:IsShown() then return L.K_DIRTY end
    elseif not G.mapActive or not G.controller:IsShown() or not K.planning or K.armed
        or WorldMapFrame:GetMapID()~=s.mapID or K.mapKey~=s.mapID then return L.K_DIRTY end
    if pref.scope=="posts" then
        local current=posts(T.data.zones[T.zone])
        if #current~=#plan.posts then return L.K_DIRTY end
        for i,p in ipairs(current) do
            local q=plan.posts[i]
            if p.id~=q.id or p.x~=q.x or p.y~=q.y or p.radius~=q.radius then return L.K_DIRTY end
        end
    end
end
local function copy()
    return {mode=pref.mode,scope=pref.scope,radius=pref.radius,cooldown=pref.cooldown}
end
local function time(v)
    if v<60 then return string.format(L.BH_SECONDS,v) end
    return string.format(v%60==0 and L.BH_MINUTES or L.BH_MIXED_TIME,math.floor(v/60))
end
local function changes(d)
    local restart=d.mode~=pref.mode or d.mode=="nearest" and d.scope~=pref.scope
    return restart or d.radius~=pref.radius or d.cooldown~=pref.cooldown or
        (G.displays and G.displays.Changed(d)),restart
end
local function refresh(v,message)
    if not v or not v.draft then return end
    local d,c,r=v.draft,v.context,active()
    local changed,restart=changes(d)
    local nearest=d.mode=="nearest"
    local issue=problem(c,d)
    local busy=adapter and adapter.pending
    local state=r and (r.paused and L.SK_PAUSED or r.suspended and L.SK_POSITION or
        r.progress.phase=="finished" and L.SK_CIRCUIT or L.BH_RUNNING) or L.BH_IDLE
    v.status:SetText(string.format(L.BH_LIVE,pref.mode=="path" and L.BH_PATH or L.BH_NEAR,state))
    W.Select(v.path,not nearest);W.Select(v.nearest,nearest)
    W.Select(v.zone,d.scope=="zone");W.Select(v.posts,d.scope=="posts")
    v.zone:SetShown(nearest);v.posts:SetShown(nearest)
    local confirm=r and restart and r.progress.phase~="finished"
    local blocked=(restart or not changed and not r) and issue
    local action=blocked and (issue==L.BH_NO_TARGET and L.BH_REVIEW or L.BH_PLAN)
        or confirm and L.BH_STOP or changed and L.BH_APPLY
        or not r and (nearest and L.BH_START or L.BH_PLAN)
    v.apply:SetShown(not not action)
    v.apply:SetEnabled(not busy)
    v.apply.label:SetText(action or "")
    v.cancel:SetShown(changed or v.compact)
    v.hint:SetText(busy and L.BH_PENDING or message or blocked or
        confirm and (r.paused and L.BH_CHANGE_PAUSED or L.BH_CHANGE)
        or changed and (restart and L.BH_READY or L.BH_TUNE) or
        not r and not nearest and L.BH_ROUTE_READY or v.compact and "" or L.BH_DEFAULT)
    if v.compact then
        v.description:SetText(nearest and "" or L.BH_PATH_HELP)
        return
    end
    v.title:SetText(c.z and string.format(L.BH_NAME,L.BH_TITLE,c.z.name) or L.BH_TITLE)
    v.description:SetText(nearest and L.BH_NEAR_HELP or L.BH_PATH_HELP)
    v.area:SetText(nearest and L.BH_AREA or L.BH_ROUTE)
    v.postNames:SetShown(not nearest)
    v.postNames:SetText(c.names and c.names~="" and c.names or L.BH_NONE)
    v.coverage:SetShown(nearest)
    v.coverage:SetText(d.scope=="posts" and L.BH_POSTS_HELP or L.BH_ZONE_HELP)
    local kill=r and r.farming or not r and c.creatures and not c.gather
    v.rules:SetShown(not kill)
    v.summary:SetText(kill and L.BH_KILL or c.creatures and L.BH_MIXED or "")
    v.radius.readout:SetText(string.format(L.SK_YARDS,d.radius))
    v.cooldown.readout:SetText(time(d.cooldown))
    if G.displays then
        G.displays.Refresh(v,busy or r)
        if G.displays.Changed(d) and not restart and not busy and not message then v.hint:SetText(L.HUD_HINT) end
    end
end
function U.Refresh(message)
    refresh(U.page,message);refresh(U.fly,message)
end
local function begin(v,draft)
    v.draft=draft or copy()
    if G.displays and not v.compact then G.displays.Draft(v.draft) end
    v.context=context()
    if not v.compact then
        v.radius:SetValue(v.draft.radius)
        v.cooldown:SetValue(v.draft.cooldown)
    end
    refresh(v)
end
function U.Close()
    if U.fly then U.fly.frame:Hide();U.fly.draft,U.fly.context=nil,nil end
end
local function review(v,issue)
    U.Close()
    if issue==L.BH_NO_TARGET then G.Show("targets")
    elseif G.Show("targets") then G.OpenMap(true) end
end
local function apply(v)
    if adapter.pending or not v.draft then return end
    local d=v.draft
    local changed,restart=changes(d)
    if restart or not changed then
        local issue=problem(v.context,d)
        if issue then review(v,issue);return end
        v.context=context()
        local reason=problem(v.context,d)
        if reason then refresh(v,reason);return end
    end
    if not changed then
        if not active() then
            if d.mode=="nearest" then adapter.StartNearest() else review(v) end
        end
        return
    end
    if restart and active() then stop() end
    local cooldownChanged=d.cooldown~=pref.cooldown
    pref.mode,pref.radius,pref.cooldown=d.mode,d.radius,d.cooldown
    if d.mode=="nearest" then pref.scope=d.scope end
    if G.displays then G.displays.Apply(d) end
    if active() and cooldownChanged then active().progress:SetCooldown(pref.cooldown) end
    U.Close()
    if v.compact and restart then G.Show("behaviour") end
    U.Refresh(L.BH_SAVED)
end
local function button(v,p,k,label,x,y,w,fn,paper)
    v[k]=T.Button(p,label,x,y,w,34,fn,paper)
end
local function choices(v,p,x,y,area,w)
    local function choose(key,value)
        return function()
            if not v.draft or adapter.pending then return end
            v.draft[key]=value
            refresh(v)
        end
    end
    button(v,p,"nearest",L.BH_NEAR,x,y,w,choose("mode","nearest"),true)
    button(v,p,"path",L.BH_PATH,x+w+8,y,w,choose("mode","path"),true)
    button(v,p,"zone",L.BH_ZONE,x,area,w,choose("scope","zone"),true)
    button(v,p,"posts",L.BH_POSTS,x+w+8,area,w,choose("scope","posts"),true)
end
local function actions(v,p,x,y,w)
    button(v,p,"cancel",L.BH_CANCEL,x,y,128,function()
        if v.compact then U.Close() else begin(v) end
    end,true)
    button(v,p,"apply",L.BH_APPLY,x+136,y,w-136,function()apply(v)end)
end
local function slider(v,key,title,help,y,min,max,step)
    local p=v.rules
    W.Text(p,title,22,y,310,28,18)
    local s=W.Frame("Slider",p,26,y+34,516,18)
    v[key]=s
    s.readout=W.Text(p,"",356,y,192,28,18,"ink","RIGHT")
    W.Skin(s,"inset");s:SetOrientation("HORIZONTAL");s:EnableMouse(true)
    s:SetMinMaxValues(min,max);s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local thumb=s:CreateTexture(nil,"OVERLAY")
    thumb:SetSize(15,22);thumb:SetColorTexture(.49,.30,.10,1);s:SetThumbTexture(thumb)
    W.Bind(s,"OnValueChanged",key,function(_,n)
        if v.draft then
            v.draft[key]=math.max(min,math.min(max,math.floor(n/step+.5)*step))
            refresh(v)
        end
    end)
    W.Text(p,help,22,y+58,527,40,15,"muted")
end
function G.builders.behaviour(p)
    G.BuildMapControls()
    G.SeekerTabs(p,4)
    local v={frame=p}
    U.page=v
    v.title=W.Text(p,L.BH_TITLE,14,48,690,38,24)
    v.status=W.Text(p,"",706,48,483,38,17,"muted","RIGHT")
    local height=G.displays and 286 or 350
    local left=W.Panel(p,12,98,578,height,"paper")
    W.Text(left,L.BH_MODE,22,15,532,30,20)
    choices(v,left,22,58,200,261)
    v.description=W.Text(left,"",22,98,532,47,15,"muted")
    W.Rule(left,22,150,534)
    v.area=W.Text(left,"",22,160,534,32,18)
    v.postNames=W.Text(left,"",22,199,532,height-210,16,"muted")
    v.postNames:SetJustifyV("TOP")
    v.coverage=W.Text(left,"",22,237,532,height-241,16,"muted")
    v.rules=W.Panel(p,612,98,578,height,"paper")
    W.Text(v.rules,L.BH_TUNING,22,15,530,30,20)
    slider(v,"radius",L.BH_RADIUS,L.BH_RADIUS_HELP,48,5,200,5)
    slider(v,"cooldown",L.BH_DELAY,L.BH_DELAY_HELP,height-122,30,1800,30)
    W.Rule(v.rules,22,height-132,530)
    if G.displays then G.displays.Build(v,refresh) end
    v.summary=W.Text(p,"",14,451,1172,36,16,"muted")
    W.Rule(p,12,491,1176)
    v.hint=W.Text(p,"",14,497,742,44,16)
    actions(v,p,793,502,393)
    W.Bind(p,"OnHide","discard guidance draft",function()
        if not v.arranging then v.draft,v.context=nil,nil end
    end)
end
local show=G.Show
function G.Show(id)
    if G.displays then G.displays.Dismiss() end
    U.Close()
    local result=show(id)
    if id=="behaviour" then begin(U.page,U.transfer);U.transfer=nil end
    return result
end
function U.Toggle(anchor)
    if U.fly and U.fly.frame:IsShown() then U.Close();return end
    if G.root:IsShown() then G.root:Hide() end
    if not U.fly then
        local name="GatherNextFieldGuideOptions"
        local f=W.Panel(UIParent,0,0,372,244,"leather",name)
        local v={frame=f,compact=true}
        U.fly=v
        f:Hide();f:SetClampedToScreen(true);f:SetFrameStrata("DIALOG");f:EnableMouse(true)
        table.insert(UISpecialFrames,name)
        v.status=W.Text(f,"",16,10,340,29,17,"cream")
        choices(v,f,16,48,90,166)
        v.description=W.Text(f,"",16,90,340,34,15,"cream")
        v.hint=W.Text(f,"",16,126,340,42,14,"cream")
        actions(v,f,16,170,340)
        button(v,f,"full",L.BH_FULL,16,208,340,function()
            U.transfer=v.draft;G.Show("behaviour")
        end)
        W.Bind(f,"OnEvent","dismiss options",function()
            if not f:IsMouseOver() and not G.guidance.controls.sensor:IsMouseOver() then U.Close() end
        end)
        W.Bind(f,"OnHide","close options",function()
            f:UnregisterAllEvents();v.draft,v.context=nil,nil
        end)
    end
    local f=U.fly.frame
    f:ClearAllPoints()
    local x=anchor:GetCenter()
    if x and x<458 then f:SetPoint("LEFT",anchor,"CENTER",80,0)
    else f:SetPoint("RIGHT",anchor,"CENTER",-80,0) end
    begin(U.fly);f:RegisterEvent("GLOBAL_MOUSE_DOWN");f:Show()
end
