-- Shared art for live displays and the isolated Behaviour preview.
local id,G,N=...
local W,L=G.W,G.L
local H={interval=11}
N.hideHUD=H
local path="Interface\\AddOns\\"..id.."\\Art\\"
local function art(f,name,x,y,w,h)
    local t=f:CreateTexture(nil,"BACKGROUND")
    t:SetTexture(path..name..".tga")
    t:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y);t:SetSize(w,h)
    return t
end
local function text(f,label,x,y,w,h,size,color,align)
    local t=W.Text(f,label,x,y,w,h,size,color or "cream",align or "CENTER")
    t:SetShadowOffset(1,-1);t:SetShadowColor(.075,.03,.01,1)
    return t
end
local function button(f,x,y,w,h,fn)
    local b=W.Frame("Button",f,x,y,w,h)
    W.Bind(b,"OnClick","arrival",fn)
    return b
end

-- Only the player's current panel gains contrast. Keep the blank space
-- click-through, including the gaps between the portrait buttons.
local function contrast(f,active)
    if f.focused==active then return end
    f.focused=active
    f.hide:SetAlpha(active and 1 or .65)
    for _,t in ipairs(f.washes) do t:SetAlpha(active and .78 or .39) end
    for _,b in ipairs(f.slots or {}) do
        b.mount:SetAlpha(active and 1 or .78)
        b.face:SetAlpha(active and 1 or .90)
    end
    for _,t in ipairs(f.labels) do
        if active then t:SetTextColor(1,.94,.79)
        else t:SetTextColor(.93,.91,.85) end
    end
end
local function observe(self,dt)
    self.elapsed=self.elapsed+dt
    if self.elapsed<.08 then return end
    self.elapsed=0
    local f=self.panel
    contrast(f,f:IsMouseOver(4,f.folded and f:GetHeight()-34 or -4,-4,4))
end
local function header(f,w,labels)
    f.hide=art(f,"WornHide",0,0,w,43)
    f.hide:SetTexCoord(0,1,0,.5)
    f.washes={};f.labels=labels
    local observer=CreateFrame("Frame",nil,f)
    observer.panel=f;observer.elapsed=0
    observer:SetScript("OnUpdate",observe)
    observer:SetScript("OnHide",function() contrast(f,false) end)
    f.observer=observer
end
local function wash(f,x,y,w,h)
    local t=art(f,"WornHide",x,y,w,h)
    t:SetTexCoord(0,1,.5,1)
    f.washes[#f.washes+1]=t
    return t
end

function H.Card(parent,step,swap)
    local f=W.Frame("Frame",parent,0,0,220,166)
    f:Hide();f:ClearAllPoints();f:SetClampedToScreen(true)
    f.hud=true;f.slots={}
    f.heading=text(f,L.SK_HERE_TITLE,12,7,196,24,15)
    f.name=text(f,"",12,101,148,32,14)
    f.position=text(f,"",159,104,49,26,12)
    local function medal(x,y,size,dir)
        local b=button(f,x,y,size,size,function()step(f,dir)end)
        b.mount=art(b,"Bezel",0,0,size,size)
        b.face=b:CreateTexture(nil,"ARTWORK");b.face:SetPoint("CENTER")
        b.face:SetSize(size*.58,size*.58)
        b.label=text(b,"",0,0,size,size,15,"gold")
        f.slots[#f.slots+1]=b
        return b
    end
    medal(73,30,74,1)
    f.prev=medal(18,41,52,-1)
    f.next=medal(150,41,52,1)
    f.swap=button(f,19,132,182,32,swap)
    f.item=W.Icon(f.swap,7,5,nil,22)
    f.alternate=W.Icon(f.swap,34,7,nil,18)
    f.alternate:SetAlpha(.72)
    f.material=text(f.swap,"",61,0,118,32,14,"cream","LEFT")
    header(f,220,{f.heading,f.name,f.position,f.material})
    wash(f,0,98,220,38)
    wash(f,10,128,200,38)
    contrast(f,false)
    return f
end
local function materials(f,other)
    f.alternate:SetShown(other~=nil)
    if other then f.alternate:SetTexture(other.iconID) end
    f.material:ClearAllPoints()
    f.material:SetPoint("TOPLEFT",f.swap,"TOPLEFT",other and 61 or 36,0)
    f.material:SetWidth(other and 118 or 143)
end
function H.Draw(f,portrait,release)
    local tab=f.tabs[f.which]
    local n,i=#tab,tab.index
    f.position:SetText(string.format(L.SK_CREATURE_POSITION,i,n))
    f.swap:EnableMouse(#f.tabs>1)
    materials(f,#f.tabs>1 and G.expanded.catalog[f.tabs[f.which%#f.tabs+1].id] or nil)
    for j,b in ipairs(f.slots) do
        -- With two entries the only neighbour goes on the right.
        local show=j==1 or j==2 and n>2 or j==3 and n>1
        b:SetShown(show)
        b:EnableMouse(show and n>1)
        if show then
            local k=j==1 and i or j==2 and (i-2)%n+1 or i%n+1
            portrait(b,tab[k],k)
        else release(b);b.row=nil end
    end
end
function H.Sample(f,paint)
    f.swap:EnableMouse(false)
    materials(f,G.expanded.catalog[783])
    for i,d in ipairs({1056,6087,31}) do
        local b=f.slots[i]
        b:EnableMouse(false);b.label:SetText(tostring(({2,1,3})[i]))
        paint(b,d)
    end
end

function H.Goals(parent)
    local f=W.Frame("Frame",parent,0,0,256,132)
    f:SetClampedToScreen(true)
    f.heading=text(f,L.GOALS,28,7,113,24,15,"cream","LEFT")
    f.summary=text(f,"",141,7,87,24,13,"cream","RIGHT")
    f.rows={}
    for i=1,3 do
        local y=34+(i-1)*32
        local row={icon=W.Icon(f,20,y+6,nil,18),ring=art(f,"GoalRings",14,y,30,30),
            name=text(f,"",50,y,118,30,13,"cream","LEFT"),
            count=text(f,"",170,y,68,30,12,"cream","RIGHT")}
        f.rows[i]=row
    end
    f.more=text(f,"",18,130,220,18,12,"cream","RIGHT")
    header(f,256,{f.heading,f.summary,f.more})
    for i,row in ipairs(f.rows) do
        row.wash=wash(f,28,30+(i-1)*32,228,38)
        f.labels[#f.labels+1]=row.name;f.labels[#f.labels+1]=row.count
    end
    f.moreWash=wash(f,88,126,168,26)
    contrast(f,false)
    return f
end
function H.Progress(row,entry,example)
    local value=example and entry.amount or G.journey.progress[entry.id] or 0
    local k=entry.complete and 24 or math.min(24,math.floor(24*value/math.max(1,entry.goal)))
    row.ring:SetTexCoord((k%8)/8,(k%8+1)/8,math.floor(k/8)/4,(math.floor(k/8)+1)/4)
end
function H.GoalState(f,n,done,compact)
    f.heading:SetShown(not compact);f.summary:SetShown(not compact)
    f.summary:SetText(string.format(L.SK_CREATURE_POSITION,done,n)..(f.fold and (f.folded and "  +" or "  -") or ""))
    f.hide:SetShown(not compact)
    local rows=math.min(n,3)
    -- Keep the same expanded anchor when folding or entering combat.
    local h=36+32*rows+(n>3 and 20 or 0)
    f:SetHeight(h);f.observer:SetShown(not compact)
    for i,row in ipairs(f.rows) do
        local show=i<=rows and (compact or not f.folded)
        row.ring:SetShown(show);row.icon:SetShown(show)
        row.wash:SetShown(show and not compact)
        row.name:SetShown(show and not compact)
        row.count:SetShown(show and not compact)
    end
    f.more:SetShown(n>3 and not compact and not f.folded)
    f.moreWash:SetShown(n>3 and not compact and not f.folded)
    if f.fold then f.fold:SetShown(not compact) end
end
