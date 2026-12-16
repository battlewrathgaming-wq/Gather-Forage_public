-- Retain only the latest start outcome, even when the Field Kit closes.
local last
local stats=G.PrintKitStats
function G.PrintKitStats()
    stats()
    if last then
        print(string.format(L.K_START_SUMMARY,last.outcome or L.K_STARTING,last.updates,
            (last.ended or GetTime())-last.began))
    end
end
local function starting()
    last={began=GetTime(),updates=0,seconds=0}
end
local function advance(task)
    last.updates=last.updates+1
    local elapsed=math.floor(GetTime()-last.began)
    if not task.plan.nearest and elapsed>last.seconds then
        last.seconds=elapsed
        B.message=string.format(L.K_START_PROGRESS,elapsed)
        G.kitStatus:SetText(B.message)
    end
end
local function outcome(message)
    if not B.pending then starting() end
    last.ended=GetTime()
    last.outcome=message
end
