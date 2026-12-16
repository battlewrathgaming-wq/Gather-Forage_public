-- The marker belongs to a reusable UI object, never to the creature GUID.
-- Blizzard pools the unit frames, so keep ownership by token only while in use.
local _,N,guardSwaps=...
function N.MakeMarkers(events,npcKey,wanted)
    local visible,plateOwners,barOwners={},{},{}
    local function remove(unit)
        local entry=visible[unit]
        if entry then
            entry.icon:Hide()
            if N.ReleasePlateMarker then N.ReleasePlateMarker(entry.icon) end
            plateOwners[entry.plate],barOwners[entry.bar]=nil,nil
            visible[unit]=nil
        end
    end
    local function token(plate)
        local unit=plate.GetUnit and plate:GetUnit() or plate.namePlateUnitToken
        if issecretvalue and issecretvalue(unit) then return end
        return unit
    end
    local function eligible(unit,selected)
        local key=npcKey(UnitGUID(unit))
        if not wanted(key) or (selected and key~=npcKey(UnitGUID("target"))) then return false end
        if UnitCanAttack then
            local attackable=UnitCanAttack("player",unit)
            if (issecretvalue and issecretvalue(attackable)) or not attackable then return false end
        end
        return true
    end
    local function show(unit,plate,selected)
        if issecretvalue and issecretvalue(unit) then unit=nil end
        if unit then remove(unit) end
        -- Either part can be handed to a new occupant before the old token
        -- disappears. Evict the old association before testing eligibility.
        if guardSwaps and plate then remove(plateOwners[plate]) end
        if not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
        local frame=plate.UnitFrame
        if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
        local bar=frame.HealthBarsContainer or frame.healthBar
        if guardSwaps and bar then remove(barOwners[bar]) end
        if not unit or not bar or not eligible(unit,selected) then return end
        local icon=N.PlateMarker(plate,bar,frame)
        visible[unit]={plate=plate,bar=bar,icon=icon}
        plateOwners[plate],barOwners[bar]=unit,unit
        icon:Show()
    end
    local function selectedPlate()
        local plate=C_NamePlate.GetNamePlateForUnit("target")
        if plate and not (plate.IsForbidden and plate:IsForbidden()) then
            show(token(plate),plate,true)
        end
    end
    local function settled()
        events:SetScript("OnUpdate",nil)
        -- Validate only marked units once after a burst of selection changes.
        for unit,entry in pairs(visible) do
            local plate=C_NamePlate.GetNamePlateForUnit(unit)
            if plate~=entry.plate or (plate.IsForbidden and plate:IsForbidden())
                or token(plate)~=unit or not eligible(unit) then
                remove(unit)
            end
        end
        selectedPlate()
    end
    local function refresh(active)
        events:SetScript("OnUpdate",nil)
        for unit in pairs(visible) do remove(unit) end
        if not active or not C_NamePlate or not C_NamePlate.GetNamePlates or not UnitGUID then return end
        for _,plate in ipairs(C_NamePlate.GetNamePlates()) do
            if not plate.IsForbidden or not plate:IsForbidden() then
                show(token(plate),plate)
            end
        end
    end
    events:SetScript("OnEvent",function(_,event,unit)
        if event=="NAME_PLATE_UNIT_REMOVED" then
            remove(unit)
        elseif event=="NAME_PLATE_UNIT_ADDED" then
            show(unit,C_NamePlate.GetNamePlateForUnit(unit))
        elseif event=="PLAYER_TARGET_CHANGED" then
            selectedPlate()
            events:SetScript("OnUpdate",settled)
        else
            refresh(true)
        end
    end)
    return function(active)
        if active and C_NamePlate and C_NamePlate.GetNamePlateForUnit and UnitGUID then
            events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
            events:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
            if guardSwaps then events:RegisterEvent("PLAYER_TARGET_CHANGED") end
        end
        refresh(active)
    end
end
