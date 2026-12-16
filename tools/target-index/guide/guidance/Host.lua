-- One session for a Field Kit preview. Use the existing planning models
-- and the expanded catalogue without opening another zone or item cache.
local _,G,N=...
local T,L=G.targets,G.L
local E={L=setmetatable({},{__index=L}),seekerControls={},seekerArrow=CreateFrame("Frame"),
    catalogue={items=G.expanded.catalog},clientItems={},now=GetTime,
    dead=function()return UnitIsDeadOrGhost("player")end,ghost=function()return UnitIsGhost("player")end}
N.cue,N.engine={},E
-- Session preferences outlive a particular run. Apply updates the same table
-- the controller reads, so slider drafts never become live by accident.
E.preferences={mode="path",scope="zone",radius=20,cooldown=600}
for _,k in ipairs({"PlanModel","PassModel","CreatureBlobs","CreatureCoverage","FrameWork","WorkSort"}) do
    E[k]=assert(T[k],k)
end
function E.L:Format(key,n)return string.format(self[key=="ITEM_ID" and "SK_ITEM_ID" or key],n)end
function E.clientItems.GetItemInfoInstant(id)
    local item=E.catalogue.items[id]
    if item then return id,nil,nil,nil,item.iconID end
    if C_Item and C_Item.GetItemInfoInstant then return C_Item.GetItemInfoInstant(id) end
end
E.clientItems.GetItemInfo=C_Item and C_Item.GetItemInfo
E.Goals={Get=function()return nil end} -- arrival never constitutes loot
function E.SeekerMessage(message) E.message=message end
-- Start runs in the Field Kit coroutine. Share its frame budget across
-- group attachment, footprint filtering and preparation of held groups.
function E.Work(job,done)done(job(E.FrameWork.Checkpoint(128)))end
function E.CreateSeekerArrow()end
function E.RefreshSeekerControls()end
function N.RefreshMixedMenu(c)
    for _,b in ipairs(c.menu.buttons) do
        if b.action then
            local enabled=N.Mixed.Enabled(b.action)
            b:SetEnabled(enabled)
            b:SetAlpha(enabled and 1 or .4)
        end
    end
end
