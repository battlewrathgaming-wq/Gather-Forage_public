-- Read only the eligible NPC-to-material links prepared by the route worker.
local _,G,N=...
local E=N.engine
local R={}
N.Recognition=R
local roster,active
local events=CreateFrame("Frame")
local label=G.L.SK_TARGET_HINT

local function npcKey(guid)
    if issecretvalue and issecretvalue(guid) then return end
    if type(guid)~="string" then return end
    local id=guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if id then return "npc:"..id end
end
local function wanted(key)
    return active and key and E.MaterialActivity.Any(roster[key])
end

local updateMarkers=N.MakeMarkers(events,npcKey,wanted)

-- Never clear the player's tooltip or rebuild another addon's quest rows.
local tipKey,line,drawn,hooked
local function cleared()
    tipKey,line,drawn=nil,nil,nil
end
local function refreshLine()
    local show=wanted(tipKey) or false
    if not show and not drawn or show and drawn then return end
    if line then
        local old=line:GetText()
        if (issecretvalue and issecretvalue(old)) or (old or "")~=(drawn and label or "") then
            cleared()
            return
        end
        line:SetText(show and label or "")
    elseif show then
        GameTooltip:AddLine(label,1,.82,.45)
        line=_G["GameTooltipTextLeft"..GameTooltip:NumLines()]
    end
    drawn=show
end
local function unitTip(tip,data)
    if tip~=GameTooltip or not active then return end
    if (issecretvalue and issecretvalue(data)) or type(data)~="table"
        or (issecrettable and issecrettable(data)) then return end
    tipKey=npcKey(data.guid)
    refreshLine()
end
local function hookTooltip()
    if hooked or not GameTooltip or not TooltipDataProcessor or not TooltipDataProcessor.AddTooltipPostCall
        or not Enum or not Enum.TooltipDataType then return end
    GameTooltip:HookScript("OnTooltipCleared",cleared)
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit,unitTip)
    hooked=true
end

function R.Running(running)
    local enable=running and roster and next(roster)~=nil or false
    if enable==active then return end
    active=enable
    if active then
        hookTooltip()
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("PLAYER_REGEN_DISABLED")
    else
        events:UnregisterAllEvents()
    end
    updateMarkers(active)
    refreshLine()
end
function R.Prepare(index)
    R.Running(false)
    roster=index
end
local track=E.SetMaterialTracking
function E.SetMaterialTracking(id,value)
    local before=E.MaterialActivity.revision
    local ok=track(id,value)
    if active and before~=E.MaterialActivity.revision then
        updateMarkers(active)
        refreshLine()
    end
    return ok
end
