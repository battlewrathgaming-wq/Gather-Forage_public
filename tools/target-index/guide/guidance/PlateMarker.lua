-- Keep the marker outside the unit-frame artwork and its pooled health bars.
local addon,N,fitLevel,bullseye,fitBadge=...
local art=bullseye and ("Interface\\AddOns\\"..addon.."\\Art\\Bullseye.tga") or "Interface\\Icons\\Ability_Hunter_FocusedAim"
local markers={}
function N.PlateMarker(plate,bar,frame)
    local marker=markers[plate]
    if not marker then
        marker=CreateFrame("Frame",nil,plate)
        marker:EnableMouse(false)
        marker:SetFrameStrata("HIGH")
        marker:SetFrameLevel(10)
        marker:SetSize(16,16)
        if not fitLevel then marker:SetPoint("LEFT",plate,"RIGHT",4,0) end
        local icon=marker:CreateTexture(nil,"ARTWORK")
        icon:SetAllPoints(marker)
        icon:SetTexture(art)
        markers[plate]=marker
    end
    if fitLevel then
        -- Forever's separate badge is anchored to the right of the health fill.
        -- Reserve its selection outline even before selection to avoid a jump.
        local health=bar.healthBar or frame.healthBar
        local border=health and health.bgTexture
        marker:ClearAllPoints()
        local level=fitBadge and frame.PlayerLevelDiffFrame
        -- Never measure a live nameplate. Forever restricts even GetPoint().
        if level and not (level.IsForbidden and level:IsForbidden()) then
            marker:SetPoint("LEFT",level.selectedBorder or level,"RIGHT",4,0)
            return marker
        end
        -- Classic embeds its level in the health bar artwork.
        marker:SetPoint("LEFT",border or bar,"RIGHT",(border or frame.HealthBarsContainer) and 4 or 24,0)
    end
    return marker
end

if fitLevel then
    -- The next occupant can acquire a different pooled UnitFrame.
    function N.ReleasePlateMarker(marker) marker:ClearAllPoints() end
end
