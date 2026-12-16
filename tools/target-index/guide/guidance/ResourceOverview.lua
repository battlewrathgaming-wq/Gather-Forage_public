-- The compact records and original zone order are produced together at build time.
-- Only expand a selected resource, in the same coroutine as the map renderer.
local _,N=...
function N.DecodeResource(r)
    local points,groups={},{}
    local data=assert(N.packed[r.key],"Missing resource record")
    local coords,rows=data:match("^([^|]+)|(.+)$")
    for x,y in coords:gmatch("(%d+),(%d+);") do
        points[#points+1]={x/1000,y/1000}
        if #points%32==0 then coroutine.yield() end
    end
    for row in rows:gmatch("[^;]+") do
        local id,x,y,indices=row:match("^([^:]+):([^:]+):([^:]+):(.+)$")
        local members={}
        for i in indices:gmatch("%d+") do members[#members+1]=tonumber(i) end
        x,y=tonumber(x),tonumber(y)
        groups[#groups+1]={id=r.key.."/"..id,x=x,y=y,cell=N.CellKey(x,y),members=members,count=#members}
        coroutine.yield()
    end
    local payload={key=r.key,schema=1,revision=N.index.revision,groupRevision=N.index.groupRevision,
        groups=groups,points=points}
    N.payloads[r.key]=payload
    return payload
end

-- Reuse the sprig on the Guide, including its existing hit area.
local skills=CreateFrame("Frame")
function N.OpenDrawer(button)
    if not N.renderer.map then
        N.renderer.portal=button
        N.AttachOverview()
        if not N.renderer.map then return false end
        skills:RegisterEvent("SKILL_LINES_CHANGED")
        skills:SetScript("OnEvent",function()
            N.RefreshOverview(N.renderer.map:GetMapID())
            N.renderer.drawer:Hide()
        end)
    end
    N.renderer.provider:RefreshAllData()
    N.renderer:Drawer()
    return true
end
-- Existing inspection and Planning adapters use this interface to pause the layer.
GatherNextResourceMapLab=N
