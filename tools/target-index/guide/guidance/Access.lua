-- Shared entry points for the existing Guide pages. No window or data work at login.
local _,G=...
local L=G.L
local A={angle=135}
G.access=A
local module="GatherNext_ResourceOverview"
local book="Interface\\Icons\\INV_Misc_Book_09"

local function leave(b)
    if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
end
local function tip(b,title,...)
    GameTooltip:SetOwner(b,b==A.mini and "ANCHOR_LEFT" or "ANCHOR_TOPRIGHT")
    GameTooltip:SetText(title)
    for i=1,select("#",...) do
        GameTooltip:AddLine((select(i,...)),1,.9,.68,true)
    end
    GameTooltip:Show()
end
local function open(page)
    if not GatherNextMapInspectionLab then print(L.NEEDS_INSPECTION);return end
    -- Let existing OnHide handlers finish their return and release the map first.
    if WorldMapFrame and WorldMapFrame:IsShown() then
        HideUIPanel(WorldMapFrame)
        if WorldMapFrame:IsShown() then return end
    end
    G.Show(page)
end
local function bind(b)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnEnter",function(self)
        if self.dragging then return end
        if self==A.mini then tip(self,L.TITLE,L.ACCESS_FINDER,L.ACCESS_SEEKER,L.ACCESS_MOVE)
        else tip(self,L.TITLE,L.ACCESS_FINDER,L.ACCESS_SEEKER) end
    end)
    b:SetScript("OnLeave",leave)
    b:SetScript("OnClick",function(self,button)
        if self.dragging or self.suppressClick or IsShiftKeyDown() then return end
        leave(self)
        G.Safe("Guide access",open,button=="RightButton" and "setup" or "materials")
    end)
end
local function position()
    local x,y=math.cos(math.rad(A.angle)),math.sin(math.rad(A.angle))
    if GetMinimapShape and GetMinimapShape()=="SQUARE" then
        local edge=math.max(math.abs(x),math.abs(y))
        x,y=x/edge,y/edge
    end
    A.mini:ClearAllPoints()
    A.mini:SetPoint("CENTER",Minimap,"CENTER",x*(Minimap:GetWidth()/2+6),y*(Minimap:GetHeight()/2+6))
end
local function move()
    local x,y=GetCursorPosition()
    local cx,cy=Minimap:GetCenter()
    if not cx or not cy then return end
    local scale=Minimap:GetEffectiveScale()
    x,y=x/scale-cx,y/scale-cy
    if x==0 and y==0 then return end
    A.angle=math.deg(math.atan2(y,x))%360
    position()
end
local function stop(b)
    b.dragging=nil
    b:SetScript("OnUpdate",nil)
end
local function minimap()
    local b=CreateFrame("Button",nil,Minimap)
    A.mini=b
    b:SetSize(32,32)
    b:SetFrameLevel(Minimap:GetFrameLevel()+8)
    local icon=b:CreateTexture(nil,"BACKGROUND")
    icon:SetSize(20,20);icon:SetPoint("CENTER");icon:SetTexture(book)
    local border=b:CreateTexture(nil,"OVERLAY")
    border:SetSize(54,54);border:SetPoint("TOPLEFT");border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    bind(b)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnMouseDown",function(self) self.suppressClick=nil end)
    b:SetScript("OnDragStart",function(self)
        if not IsShiftKeyDown() then return end
        self.dragging=true;self.suppressClick=true;leave(self)
        self:SetScript("OnUpdate",move);move()
    end)
    b:SetScript("OnDragStop",stop)
    b:SetScript("OnHide",function(self) stop(self);leave(self) end)
    b:SetScript("OnShow",position)
    Minimap:HookScript("OnSizeChanged",position)
    position()
end
local function mapButton(x,texture)
    local b=CreateFrame("Button",nil,WorldMapFrame.ScrollContainer,"BackdropTemplate")
    b:SetSize(28,28);b:SetPoint("BOTTOMLEFT",x,12)
    b:SetFrameLevel(WorldMapFrame:GetFrameLevel()+30)
    b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
    b:SetBackdropColor(.1,.07,.03,.95)
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetSize(20,20);b.icon:SetPoint("CENTER");b.icon:SetTexture(texture)
    b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","ADD")
    b:GetHighlightTexture():SetVertexColor(.7,.5,.23,.22)
    return b
end
local function focused()
    return G.mapActive or (GatherNextMapInspectionLab and GatherNextMapInspectionLab.current)
end
local function loadOverview(b)
    if focused() then tip(b,L.ACCESS_OVERVIEW,L.ACCESS_BUSY);return end
    if InCombatLockdown and InCombatLockdown() then tip(b,L.ACCESS_OVERVIEW,L.ACCESS_COMBAT);return end
    local load=C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
    local ok=load and load(module)
    local view=GatherNextResourceMapLab
    if not ok or not view or not view.OpenDrawer then
        tip(b,L.ACCESS_OVERVIEW,L.ACCESS_MISSING);return
    end
    leave(b)
    if not view.OpenDrawer(b) then tip(b,L.ACCESS_OVERVIEW,L.J_MAP_UNAVAILABLE) end
end
local function world()
    A.map=mapButton(48,book)
    bind(A.map)
    -- A missing optional folder can raise during the metadata lookup.
    local info=C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
    if not info then return end
    local ok,name=pcall(info,module)
    if not ok or not name then return end
    local b=mapButton(80,"Interface\\AddOns\\"..module.."\\Art\\sprig")
    A.resources=b
    b:SetScript("OnEnter",function(self)
        tip(self,L.ACCESS_OVERVIEW,focused() and L.ACCESS_BUSY or L.ACCESS_LOAD)
    end)
    b:SetScript("OnLeave",leave)
    b:SetScript("OnClick",function(self) G.Safe("Resource overview",loadOverview,self) end)
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(self,event,addon)
    if event=="ADDON_LOADED" and addon~="Blizzard_WorldMap" then return end
    if Minimap and not A.mini then minimap() end
    if WorldMapFrame and WorldMapFrame.ScrollContainer then
        if not A.map then world() end
        self:UnregisterEvent("ADDON_LOADED")
    else self:RegisterEvent("ADDON_LOADED") end
end)
