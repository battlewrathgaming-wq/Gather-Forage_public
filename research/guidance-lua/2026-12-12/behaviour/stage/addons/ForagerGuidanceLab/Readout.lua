-- Scratch view model. Consume prepared sites, arrived areas and existing caches.
-- Keep presentation state per compass, separate from the run and its progress.
local _,N=...
local E=N.engine
local labels,activity=E.MaterialLabels,E.MaterialActivity
local fadeSeconds=.9

local function target(c,t,priority)
    if c.target==t and c.ids==(t and t.itemIDs) and c.priority==priority
        and c.activity==activity.revision and c.labels==labels.revision then return end
    c.target,c.ids,c.priority=t,t and t.itemIDs,priority
    c.item=nil
    if not c.ids then return end
    local list=labels.List(activity.Filter(c.ids),priority)
    local first=list[1]
    if first then
        c.item={id=first.id,name=first.name,icon=first.icon,
            suffix=#list>1 and E.L:Format("SK_MORE_MATERIALS",#list-1) or ""}
    end
end

local function updateRows(c,area,now)
    local wanted=activity.Filter(area and area.itemIDs)
    local rows={}
    -- Preserve the position of a fading row until its last frame.
    for _,row in ipairs(c.rows or {}) do
        if wanted[row.id] then
            wanted[row.id]=nil
            row.fadeAt=nil
            row.alpha=1
            rows[#rows+1]=row
        else
            local goal=E.Goals.Get(row.id)
            if goal and goal.complete then
                row.fadeAt=row.fadeAt or now
                rows[#rows+1]=row
            end
        end
    end
    local ids={}
    for id in pairs(wanted) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do rows[#rows+1]={id=id,alpha=1} end
    c.area,c.rows=area,rows
end

local function nearby(c,r,now)
    local cue=r.creatureCue
    local area=cue and cue.arrivedAt and cue.area==r.area and r.area or nil
    if not area and r.activityPending then area=c.area end
    local dirty=c.area~=area or c.activity~=activity.revision
    if dirty then updateRows(c,area,now) end
    if c.fading or dirty then
        c.fading=false
        for i=#c.rows,1,-1 do
            local row=c.rows[i]
            if row.fadeAt then
                local elapsed=now-row.fadeAt
                if elapsed>=fadeSeconds then
                    table.remove(c.rows,i)
                    dirty=true
                else
                    row.alpha=1-math.max(0,elapsed)/fadeSeconds
                    c.fading=true
                end
            end
        end
    end
    if dirty or c.labels~=labels.revision then
        for i=1,math.min(4,#c.rows) do
            local row=c.rows[i]
            local label=labels.Get(row.id)
            row.name,row.icon=label.name,label.icon
        end
        c.revision=(c.revision or 0)+1
    end
end

function N.ReadMaterials(pose,r,now)
    local c=pose.readout
    if not c or c.run~=r then c={run=r,rows={}};pose.readout=c end
    target(c,not r.farming and r.target or nil,E.settings.priority)
    nearby(c,r,now)
    c.activity,c.labels=activity.revision,labels.revision
    pose.item=c.item
    pose.nearby=#c.rows>0 and c.rows or nil
end
