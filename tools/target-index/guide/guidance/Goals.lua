-- The committed selection owns completion. Bag totals and engine state stay transient.
local _,G=...
if not G.expanded then return end
local J,L=G.journey,G.L
local goals,byID={},{}
G.goals=goals
function goals.Get(id) return byID[id] end

local events=CreateFrame("Frame")
local watching=false
local function refresh()
    local count=C_Item and C_Item.GetItemCount or GetItemCount
    local changed=false
    for id,entry in pairs(byID) do
        local n=count and count(id,false,false)
        if type(n)~="number" or n<0 then n=nil end
        if J.progress[id]~=n then changed=true end
        J.progress[id]=n
        if not entry.complete and n and n>=entry.goal then
            entry.complete=true
            goals.track(id,false)
            changed=true
        end
    end
    if changed and G.current=="goals" and G.root:IsShown() then
        G.pages.goals.list:Step(0)
    end
    if changed and G.displays then G.displays.UpdateGoals() end
end
events:SetScript("OnEvent",refresh)

function goals.sync(restoring)
    local active={}
    for _,entry in ipairs(J.selected) do
        if entry.goal then active[entry.id]=entry end
    end
    local previous=byID
    byID=active
    for id in pairs(previous) do
        if not active[id] then
            J.progress[id]=nil
            goals.track(id,true)
        end
    end
    local needed=next(active)~=nil
    if needed~=watching then
        watching=needed
        for _,event in ipairs({"PLAYER_ENTERING_WORLD","BAG_UPDATE_DELAYED"}) do
            if needed then events:RegisterEvent(event) else events:UnregisterEvent(event) end
        end
    end
    -- Bags are not authoritative during ADDON_LOADED. Wait for world entry.
    if needed and not restoring then refresh() end
    for id,entry in pairs(active) do goals.track(id,not entry.complete) end
    if G.displays and not restoring then G.displays.UpdateGoals() end
end

function goals.set(entry,amount)
    if entry.goal==amount then return end
    entry.goal,entry.complete=amount,nil
    goals.sync()
end

function goals.label(entry)
    if not entry.goal then return "-" end
    local n=J.progress[entry.id]
    local total=n and string.format(L.GOAL_TOTAL,n,entry.goal) or L.GOAL_WAIT
    return entry.complete and string.format(L.GOAL_MET,total) or total
end

-- A new session has an empty tracking table. Seed it before filtering the plan.
function goals.seed()
    for id,entry in pairs(byID) do
        if entry.complete then goals.track(id,false) end
    end
end
