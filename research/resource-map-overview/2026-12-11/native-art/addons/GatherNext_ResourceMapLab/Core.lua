local addon,N=...
GatherNextResourceMapLab=N
local P,L=N.Performance,N.L
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent",function() P.Finish("interrupted") end)
SLASH_GATHERNEXTRESOURCEMAPPERF1="/gnmapperf"
SlashCmdList.GATHERNEXTRESOURCEMAPPERF=function(command)
    local cmd=(command or ""):lower():match("^%s*(.-)%s*$")
    if cmd=="on" then P.SetEnabled(true);print(L.ENABLED)
    elseif cmd=="off" then P.SetEnabled(false);print(L.DISABLED)
    elseif cmd=="probe" then
        local latest=P.Latest()
        if latest and latest.status=="running" then print(L.BUSY)
        elseif not P.enabled then print(L.DISABLED)
        else
            P.Start({fixture="recorder-smoke",algorithm="none",environment="unverified"})
            P.Finish();print(L.PROBE)
        end
    elseif cmd=="snapshot" then
        if P.Snapshot() then print(L.SNAPSHOT) else print(L.EMPTY) end
    elseif cmd=="status" then
        local r=P.Latest()
        if r then print(L.STATUS:format(r.fixture,r.status,r.rating,r.slices,r.timedMS,r.environment)) else print(L.EMPTY) end
    else print(L.HELP) end
end
