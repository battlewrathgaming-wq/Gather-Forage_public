-- Small session cache, filled only for displayed materials. Names usually
-- come from our loaded catalogue; icons are local client item metadata.
local _,N=...
local NS=N.engine
local GatherNextSlimCatalogue,C_Item=NS.catalogue,NS.clientItems
local GetItemInfoInstant,GetItemInfo=nil,nil
local M={entries={},revision=0};NS.MaterialLabels=M
local fallback="Interface\\Icons\\INV_Misc_QuestionMark"
local function icon(id)
    local get=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if get then local _,_,_,_,texture=get(id);return texture end
end
local function notify()
    M.revision=M.revision+1
    if NS.RefreshSeekerMaterial then NS.RefreshSeekerMaterial() end
end
local function unlistenIfReady()
    if not M.events then return end
    for _,entry in pairs(M.entries) do if entry.pending then return end end
    M.events:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
end
local function listen()
    if not M.events then
        M.events=CreateFrame("Frame")
        M.events:SetScript("OnEvent",function(_,_,id,success)
            local entry=M.entries[id]
            if not entry or not entry.pending then return end
            entry.pending=nil
            if success then
                local get=C_Item and C_Item.GetItemInfo or GetItemInfo
                local name=get and get(id)
                if name then entry.name=name end
                entry.icon=icon(id) or entry.icon
            end
            unlistenIfReady()
            notify()
        end)
    end
    M.events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
end
function M.Get(id)
    local entry=M.entries[id];if entry then return entry end
    local item=GatherNextSlimCatalogue and GatherNextSlimCatalogue.items[id]
    entry={id=id,name=item and item.name,icon=icon(id) or fallback};M.entries[id]=entry
    if not entry.name then
        local get=C_Item and C_Item.GetItemInfo or GetItemInfo
        if get then
            entry.pending=true;listen();entry.name=get(id)
            if entry.name then entry.pending=nil;unlistenIfReady() end
        end
    end
    entry.name=entry.name or NS.L:Format("ITEM_ID",id)
    return entry
end
function M.Retain(selections)
    local selected={};for _,choice in ipairs(selections or {}) do selected[choice.itemID]=true end
    local pending=false
    for id,entry in pairs(M.entries) do
        if not selected[id] then M.entries[id]=nil else pending=pending or entry.pending end
    end
    if M.events and not pending then M.events:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end
    M.revision=M.revision+1
end
function M.List(ids,priority)
    local ordered={};for id in pairs(ids or {}) do ordered[#ordered+1]=id end
    table.sort(ordered,function(a,b)if a==priority then return b~=priority elseif b==priority then return false end;return a<b end)
    local entries={};for _,id in ipairs(ordered) do entries[#entries+1]=M.Get(id) end
    return entries
end
function M.Fit(font,name,suffix,width)
    suffix=suffix or "";font:SetText(name..suffix)
    if font:GetStringWidth()<=width then return end
    local chars={};for c in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars+1]=c end
    while #chars>0 do
        chars[#chars]=nil;font:SetText(table.concat(chars).."…"..suffix)
        if font:GetStringWidth()<=width then return end
    end
end
