-- Original 0.3.30 comparison build.
local _,N=...
local textures={}
function N.PlateMarker(plate,bar,frame)
    local icon=textures[bar]
    if not icon then
        icon=bar:CreateTexture(nil,"OVERLAY",nil,6)
        icon:SetSize(16,16)
        -- The classic container includes the space reserved for the level.
        icon:SetPoint("LEFT",bar,"RIGHT",bar==frame.HealthBarsContainer and 4 or 24,0)
        icon:SetTexture("Interface\\Icons\\Ability_Hunter_FocusedAim")
        textures[bar]=icon
    end
    return icon
end
