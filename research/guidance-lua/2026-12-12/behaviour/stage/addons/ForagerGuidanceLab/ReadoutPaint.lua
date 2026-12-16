-- Scratch compass uses the same two label widths as the existing Seeker.
local _,N=...
local E=N.engine
local function alpha(row,a)
    if row.alpha==a then return false end
    row.alpha=a
    row.icon:SetAlpha(a)
    row.name:SetAlpha(a)
    return true
end
function N.PaintMaterials(view,s)
    local dirty=false
    if view.item~=s.item then
        local item=s.item
        if item then
            view.icon:SetTexture(item.icon);view.icon:Show()
            E.MaterialLabels.Fit(view.name,item.name,item.suffix,132)
        else view.icon:Hide();view.name:SetText("") end
        view.item=item
        dirty=true
    end
    local revision=s.readout and s.readout.revision
    if view.list~=s.nearby or view.rowRevision~=revision then
        local count=s.nearby and #s.nearby or 0
        view.nearTitle:SetText(count>0 and E.L.SK_HERE_TITLE or "")
        for i,row in ipairs(view.nearby) do
            local item=s.nearby and s.nearby[i]
            if item then
                row.icon:SetTexture(item.icon);row.icon:Show()
                E.MaterialLabels.Fit(row.name,item.name,"",150)
            else row.icon:Hide();row.name:SetText("") end
        end
        view.more:SetText(count>4 and E.L:Format("SK_MORE_MATERIALS",count-4) or "")
        view.list,view.rowRevision=s.nearby,revision
        dirty=true
    end
    if s.nearby then
        for i=1,math.min(4,#s.nearby) do
            if alpha(view.nearby[i],s.nearby[i].alpha or 1) then dirty=true end
        end
    end
    return dirty
end
