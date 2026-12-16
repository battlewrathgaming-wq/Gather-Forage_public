-- Selection registration and navigation activity are separate. Goals can use
-- this boundary without removing choices, rebuilding routes or faking checks.
local _,N=...
local NS=N.engine
local A={revision=0};NS.MaterialActivity=A
function A.Active(id)
    local flags=NS.settings and NS.settings.tracking
    return not flags or flags[id]~=false
end
function A.Any(ids)
    for id in pairs(ids or {}) do if A.Active(id) then return true end end
    return false
end
function A.Filter(ids)
    local result={}
    for id in pairs(ids or {}) do if A.Active(id) then result[id]=true end end
    return result
end
function NS.SetMaterialTracking(id,active)
    if type(id)~="number" or id<=0 or id%1~=0 or type(active)~="boolean" or not NS.settings then return false end
    local goal=NS.Goals and NS.Goals.Get(id)
    if active and goal and goal.complete then return false end
    local selected=false
    for _,choice in ipairs(NS.settings.selections or {}) do if choice.itemID==id then selected=true;break end end
    if not selected then return false end
    if A.Active(id)==active then return true end
    NS.settings.tracking=NS.settings.tracking or {}
    NS.settings.tracking[id]=active
    A.revision=A.revision+1
    return true
end
function NS.IsMaterialTracking(id)return A.Active(id) end
