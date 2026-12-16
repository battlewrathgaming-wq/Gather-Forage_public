-- One geometry calculation for the marker, physical coverage and the route.
local _,G=...
local T,K=G.targets,G.kit
if not T then return end
local L=T.L
G.L.PI_COVERAGE_HELP=L.coverage
G.L.PI_FIXTURE=L.report
G.L.K_FILTER_HELP=L.filters
G.L.K_NUDGE_HELP=L.nudge
local function zone()
    local z=T.data.zones[T.zone]
    if T.supported and K.mapKey==z.id then return z end
end
local function clamp(x)return math.max(0,math.min(1,x)) end
function G.PostCentre(p)
    local z=zone()
    return clamp(p.x+p.east/(z and z.width or 10000)),clamp(p.y-p.north/(z and z.height or 6000))
end
local function projection()
    if not T.snapshot then
        T.snapshot=T.Project()
        for _,s in ipairs(T.snapshot.targets)do
            s.category=s.sourceKind=="npc" and "creatures" or (s.methods.mining or s.methods.herbalism) and "nodes" or "objects"
        end
    end
    return T.snapshot
end
local function inside(s,x,y,r,z)
    local dx,dy=(s.x-x)*z.width,(s.y-y)*z.height
    return dx*dx+dy*dy<=r*r
end
local cache=setmetatable({},{__mode="k"})
function G.PostCoverage(p)
    local z=zone()
    if not z or not p then return {ids={},items={}} end
    local x,y=G.PostCentre(p)
    local c=cache[p]
    if c and c.rev==T.revision and c.x==x and c.y==y and c.r==p.radius then return c end
    c={x=x,y=y,r=p.radius,rev=T.revision,ids={},items={},nodes=0,creatures=0,objects=0}
    for _,s in ipairs(projection().targets) do
        if inside(s,x,y,p.radius,z) then
            c[s.category]=c[s.category]+1
            for id in pairs(s.itemIDs)do
                local item=c.items[id] or {sites=0,sources={}}
                item.sites=item.sites+1;c.items[id]=item
            end
            for _,a in ipairs(s.links) do
                local src=c.items[a.itemID].sources
                local name=a.name or z.sources[a.sourceKey].name
                src[name]=(src[name] or 0)+1
            end
        end
    end
    for _,m in ipairs(T.list)do if c.items[m.item.id] then c.ids[#c.ids+1]=m.item.id end end
    cache[p]=c
    return c
end
function G.CoverageDetail(p,id,brief)
    local item=G.PostCoverage(p).items[id]
    if not item then return "" end
    if brief then return string.format(L.positions,item.sites) end
    local names,lines={},{string.format(L.positions,item.sites)}
    for name in pairs(item.sources)do names[#names+1]=name end
    table.sort(names)
    for i,name in ipairs(names)do
        if i>8 then lines[#lines+1]=string.format(L.other,#names-8);break end
        lines[#lines+1]=string.format(L.within,name,item.sources[name])
    end
    return table.concat(lines,"\n")
end
local function posts()
    local list={}
    for _,p in ipairs(K.posts)do
        if p.awake then
            local x,y=G.PostCentre(p)
            list[#list+1]={x=x,y=y,radius=p.radius,id=p.id}
        end
    end
    return list
end
local driver=CreateFrame("Frame")
local function cancel()
    driver:SetScript("OnUpdate",nil)
    T.job=nil
end
T.CancelPreview=cancel
function T.StepPreview()
    if not T.job then return end
    local ok,result=coroutine.resume(T.job)
    if not ok then cancel();K.notice=tostring(result);G.RefreshKit();return end
    if coroutine.status(T.job)=="dead" then
        cancel()
        T.preview=result
        K.dirty=false
        K.notice=#result.eligible==0 and L.previewEmpty or string.format(L.preview,result.nodes,#result.creatureAreas)
        G.RefreshKit()
    end
end
function G.BuildPostPreview()
    cancel()
    local z,active=zone(),posts()
    if not z or #active==0 then
        T.preview=nil;K.notice=z and G.L.K_NO_AWAKE or L.untested
        G.RefreshKit();return
    end
    local snap=projection()
    T.job=coroutine.create(function()
        local steps=0
        local function work()
            steps=steps+1
            if steps>=1200 then steps=0;coroutine.yield() end
        end
        local plan=T.PlanModel.Build(snap,{posts=active,width=z.width,height=z.height,start=active[1],influence=true},work)
        plan.creatureAreas=T.CreatureBlobs.Build(snap,z.width,z.height,active,work)
        plan.snapshot=snap
        return plan
    end)
    K.notice=L.loading;G.RefreshKit()
    driver:SetScript("OnUpdate",T.StepPreview);T.StepPreview()
end
function G.RefreshTargetSummary(p)
    if K.dirty and not K.notice then cancel();T.preview=nil end
    G.kitPreview:SetEnabled(zone()~=nil and #K.posts>0 and not T.job)
    local c=G.PostCoverage(p)
    G.kitSummary:SetText(not zone() and L.untested or not p and G.L.K_EMPTY_HELP or string.format(L.postSummary,c.nodes,c.creatures,c.objects))
end

-- Shared material groups own the interactive pins. Plan geometry stays
-- on a passive layer. Filtering either category never edits the plan.
local pins={pool={},nodes=true,sources=true}
local layer
local preview={lines={},bands={}}
local function resetPreview()
    preview.plan,preview.job=nil,nil
    for _,pool in ipairs({preview.lines,preview.bands})do
        for _,region in ipairs(pool)do region:Hide()end
    end
end
local function hide()
    if layer then layer:SetScript("OnUpdate",nil);layer:Hide()end
    if pins.view then pins.view:ClosePlanning();pins.view=nil end
    resetPreview()
    pins.snapshot=nil
end
function G.CloseTargetPreview()
    if T.job then K.notice=nil;K.dirty=true end
    cancel();hide()
    local general=GatherNextResourceMapLab
    if pins.suppressed and general then general.SuppressOverview("GatherNext_FieldGuideLab",false) end
    pins.suppressed=nil
end
-- Only draw the actual preview. Route points already have normalized map
-- coordinates. Creature footprints are scan lines in zone yards.
local function buildMarks(plan)
    local w,h,scale=pins.w,pins.h,pins.scale
    local function visible(n)
        if n.site.category=="nodes" then return pins.nodes end
        return pins.sources
    end
    local used=0
    local function step()
        used=used+1
        if used==60 then used=0;coroutine.yield() end
    end
    local lines,bands=0,0
    for i,n in ipairs(plan.route)do
        if visible(n) then
            local edge=plan.segments[i-1]
            if edge and edge.kind~="gap" and visible(edge.a) and layer.CreateLine then
                lines=lines+1
                local line=preview.lines[lines] or layer:CreateLine(nil,"ARTWORK")
                preview.lines[lines]=line
                line:SetStartPoint("TOPLEFT",layer,edge.a.mx*w,-edge.a.my*h)
                line:SetEndPoint("TOPLEFT",layer,n.mx*w,-n.my*h)
                line:SetThickness(2*scale);line:SetColorTexture(.23,.94,1,.96);line:Show()
            end
        end
        step()
    end
    if not pins.sources then return end
    for _,area in ipairs(plan.creatureAreas)do
        for _,span in ipairs(area.spans)do
            local x1,y1=clamp(span.x1/plan.width)*w,clamp(span.y1/plan.height)*h
            local x2,y2=clamp(span.x2/plan.width)*w,clamp(span.y2/plan.height)*h
            if x2>x1 and y2>y1 then
                bands=bands+1
                local band=preview.bands[bands] or layer:CreateTexture(nil,"BACKGROUND")
                preview.bands[bands]=band
                band:ClearAllPoints();band:SetSize(x2-x1,y2-y1)
                band:SetPoint("TOPLEFT",layer,"TOPLEFT",x1,-y1)
                band:SetColorTexture(.72,.17,.04,.48);band:Show()
            end
            step()
        end
    end
end
local function paint(_,dt)
    if pins.view and not pins.view.activeDisplay.valid then
        hide();G.UpdateTargetPins();return
    end
    if preview.job then
        local ok,err=coroutine.resume(preview.job)
        if not ok then preview.job=nil;error(err,0)end
        if coroutine.status(preview.job)=="dead" then preview.job=nil end
    end
    if pins.view then
        if not pins.view:StepPlanning(dt or 0) and not preview.job then layer:SetScript("OnUpdate",nil)end
        return
    end
    -- Compatibility with the standalone guide and earlier companions.
    local count=#pins.snapshot.targets
    local stop=math.min(count,pins.drawn+60)
    for i=pins.drawn+1,stop do
        local s=pins.snapshot.targets[i]
        local dot=pins.pool[i]
        if not dot then dot=layer:CreateTexture(nil,"ARTWORK");pins.pool[i]=dot end
        local node=s.category=="nodes"
        if (node and pins.nodes) or (not node and pins.sources) then
            local bright=not pins.x or inside(s,pins.x,pins.y,pins.r,pins.zone)
            local size=(bright and 5 or 3)*pins.scale
            dot:SetSize(size,size);dot:ClearAllPoints()
            dot:SetPoint("CENTER",layer,"TOPLEFT",s.x*pins.w,-s.y*pins.h)
            dot:SetColorTexture(1,node and .91 or .48,node and .3 or .24,bright and .97 or .38);dot:Show()
        else dot:Hide() end
    end
    pins.drawn=stop
    -- The paint loop retires at the end of the current selection.
    if stop==count and not preview.job then layer:SetScript("OnUpdate",nil)end
end
function T.StepPins()
    if not pins.snapshot or not layer:GetScript("OnUpdate") then return false end
    paint(nil,1/60)
    return true
end
function G.UpdateTargetPins()
    local canvas=G.postIdentity.canvas
    local z=zone()
    if not G.mapActive or not K.planning or not z then G.CloseTargetPreview();return end
    if not canvas or not G.postIdentity.overlayLevel then hide();return end
    local w,h=canvas:GetWidth(),canvas:GetHeight()
    if not w or w<=0 or not h or h<=0 then hide();return end
    if not layer then
        layer=CreateFrame("Frame",nil,canvas)
        layer:SetAllPoints(canvas);layer:EnableMouse(false)
        G.mapClear:Hide()
        for key,b in pairs({nodes=G.kitNodeFilter,sources=G.kitSourceFilter})do
            b:SetEnabled(true);b:SetAlpha(1);G.W.Select(b,true)
            G.W.Bind(b,"OnClick","map filter",function()
                pins[key]=not pins[key];G.W.Select(b,pins[key])
                pins.snapshot=nil;G.UpdateTargetPins()
            end)
        end
    end
    local general=GatherNextResourceMapLab
    if not pins.suppressed and general and general.inspectionSuppressionVersion and general.renderer and general.renderer.map then
        general.SuppressOverview("GatherNext_FieldGuideLab",true);pins.suppressed=true
    end
    local p=K.posts[K.selected]
    local x,y,r
    if p then x,y=G.PostCentre(p);r=p.radius end
    local scale=UIParent:GetEffectiveScale()/canvas:GetEffectiveScale()
    local snap=projection()
    local reparent=layer:GetParent()~=canvas
    if reparent then
        layer:ClearAllPoints();layer:SetParent(canvas);layer:SetAllPoints(canvas)
    end
    local map=WorldMapFrame
    local inspector=GatherNextMapInspectionLab
    local grouped=inspector and inspector.PlanningView and map.AcquirePin and map.RemovePin and MapCanvasPinMixin
    local manager=grouped and map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
    local poi=manager and manager.GetValidFrameLevel and manager:GetValidFrameLevel("PIN_FRAME_LEVEL_AREA_POI")
    layer:SetFrameLevel(poi and math.max(canvas:GetFrameLevel()+1,poi-1) or G.postIdentity.overlayLevel);layer:Show()
    local plan=T.preview
    if T.job or K.dirty or not plan or plan.mapID~=K.mapKey or plan.snapshot~=snap then plan=nil end
    local layout=reparent or pins.snapshot~=snap or pins.w~=w or pins.h~=h or preview.plan~=plan
        or (pins.view and not pins.view.activeDisplay.valid)
    if grouped and (layout or not pins.view) then
        if pins.view then pins.view:ClosePlanning()end
        local icons,occupied={},{}
        for _,m in ipairs(T.list)do icons[m.item.id]=G.ItemTexture and G.ItemTexture(m.item) or ("Interface\\Icons\\"..m.item.icon)end
        for _,post in ipairs(K.posts)do
            local px,py=G.PostCentre(post)
            occupied[#occupied+1]={x=px*w,y=py*h}
        end
        pins.view=inspector.PlanningView(map,plan and plan.eligible or snap.targets,icons,occupied,w,h,pins.nodes,pins.sources,G.CreatureDetail)
    end
    if pins.view then pins.view:PlaceMode(K.armed~=nil)end
    local geometry=layout or pins.scale~=scale
    local redraw=geometry or pins.x~=x or pins.y~=y or pins.r~=r
    if geometry or preview.plan~=plan then
        resetPreview()
        preview.plan=plan
        if plan then preview.job=coroutine.create(function()buildMarks(plan)end)end
    elseif not redraw then return end
    if pins.snapshot~=snap then for _,dot in ipairs(pins.pool)do dot:Hide()end end
    pins.zone,pins.snapshot,pins.w,pins.h,pins.scale=z,snap,w,h,scale
    if redraw then pins.drawn,pins.x,pins.y,pins.r=0,x,y,r end
    layer:SetScript("OnUpdate",paint);paint()
end
function T.MapStats()
    local function count(pool)
        local n=0
        for _,v in ipairs(pool)do if v:IsVisible()then n=n+1 end end
        return n
    end
    return count(G.postIdentity.pins),pins.view and count(pins.view.groups) or 0,count(pins.view and pins.view.dots or pins.pool),
        count(preview.lines),count(preview.bands),
        layer and layer:GetFrameLevel() or 0,layer and layer:GetScript("OnUpdate")~=nil
end
