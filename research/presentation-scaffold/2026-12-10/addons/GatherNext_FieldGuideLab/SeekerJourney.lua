-- Session-only selection proof. Never reads or writes the working Seeker.
local _,N=...
local W,L,J=N.W,N.L,N.journey
J.selected={{id=2770},{id=2318,goal=20},{id=2589,goal=30}}
J.progress={[2318]=8,[2589]=6}
J.drafts={};J.contexts={};J.owner="finder"
J.seekerZone=1 -- Initial fixture choice; independent of the currently browsed Finder zone.
local function item(id)for _,v in ipairs(J.items)do if v.id==id then return v end end end
local function selected(id)for _,v in ipairs(J.selected)do if v.id==id then return v end end end
local function supported(v)return v and (v.kind=="node" or v.kind=="creature")end
local function method(v)
 if N.expanded then return L.targets.method[v.method] or L.targets.multiple end
 return (v.id==765 or v.id==2447 or v.id==2450) and L.targets.herbalism or v.kind=="node" and L.MINING or (v.id==2318 or v.id==2319) and L.SKINNING or L.CREATURES
end
local function switchOwner(owner)
 if owner==J.owner then return end
 local keys={"query","nextQuery","matches","item","resolvedKind","zone","source","alternative","order"}
 local saved={};for _,k in ipairs(keys)do saved[k]=J[k]end;J.contexts[J.owner]=saved
 local target=J.contexts[owner] or {query="",matches={},zone=1,source=1,alternative=1}
 for _,k in ipairs(keys)do J[k]=target[k]end;J.owner=owner
end
local oldShow=N.Show
function N.Show(id)
 if id=="materials" or id=="sources" or id=="nodes" then switchOwner("finder")
 elseif id=="setup" or id=="targets" or id=="goals" or id=="choose" or id=="materialReview" then switchOwner("seeker")end
 oldShow(id)
end
local oldSelect=N.SelectFixtureMaterial
function N.SelectFixtureMaterial(id)
 if J.owner~="seeker" then oldSelect(id);return end
 local v=item(id);if not v then return end
 J.item=v;J.resolvedKind=nil;N.Show("materialReview")
end
function N.AddFixtureToSeeker(id)
 local v=item(id);if not supported(v)then return end
 if not selected(id)then J.selected[#J.selected+1]={id=id}end
 if J.owner=="finder" then N.RefreshJourney()else N.Show("setup")end
end
function N.RemoveFixtureFromSeeker(id)
 for i,entry in ipairs(J.selected)do
  if entry.id==id then table.remove(J.selected,i);J.drafts[id]=nil;break end
 end
 N.RefreshJourney()
end
function N.SetFixtureSeekerZone(index)
 if not L.ZONE_NAMES[index]then return end
 J.seekerZone=index;N.RefreshJourney()
end
N.builders.choose=function(p)
 N.builders.materials(p)
 p.backSelected=W.Button(p,L.BACK_SELECTED,885,0,306,function()N.Show("setup")end)
end
N.builders.materialReview=function(p)
 p.title=W.Text(p,L.ADD_REVIEW,12,12,1160,38,23)
 p.name=W.Text(p,"",30,100,1120,48,26)
 p.method=W.Text(p,"",30,160,1120,45,18)
 p.help=W.Text(p,L.ADD_NOTE,30,230,1100,90,16,"muted")
 p.add=W.Button(p,L.ADD_SEEKER,30,355,300,function()if J.item then N.AddFixtureToSeeker(J.item.id)end end)
 p.back=W.Button(p,L.BACK_SELECTED,30,475,300,function()N.Show("setup")end)
 p.choose=W.Button(p,L.CHOOSE_SEEKER,345,475,300,function()N.Show("choose")end)
end
local function commit(edit)
 if edit.binding or not edit.entry then return end
 local text=edit:GetText():match("^%s*(.-)%s*$")
 local number=text~="" and tonumber(text) or nil
 if text~="" and (not text:match("^%d+$") or not number or number<1 or number>1000000)then
  J.drafts[edit.entry.id]=text;N.Feedback(L.INVALID_AMOUNT);return false
 end
 edit.entry.goal=number;J.drafts[edit.entry.id]=nil;return true
end
local function bindQuantity(b,entry)
 local e=b.edit
 if e.focused and e.entry==entry then return end
 -- A recycled row must finish editing its old material before its index changes.
 if e.focused and e.entry and selected(e.entry.id)==e.entry then commit(e)end
 e.binding=true
 if e.focused then e:ClearFocus();e.focused=false end
 e.entry=entry
 e:SetText(entry and (J.drafts[entry.id]or(entry.goal and tostring(entry.goal)or""))or"")
 e.binding=false
 b.hint:SetShown(entry~=nil and not entry.goal and not J.drafts[entry.id])
end
local function selectionTable(p,review)
 N.SeekerTabs(p,review and 4 or 1)
 W.Text(p,review and L.GOALS_REVIEW or L.PREP,12,55,1175,46,review and 15 or 23,review and "muted" or "ink")
 if not review then W.Text(p,L.WHERE,12,104,235,30,16);p.zoneChoice=W.Button(p,L.ZONE_NAMES[J.seekerZone].."  v",248,104,310,nil,"paper")end
 local headerY,rowY,rowStep=review and 115 or 150,review and 157 or 190,review and 58 or 54
 local headers=review and {L.MATERIAL,L.METHOD,L.QUANTITY,L.PROGRESS}or {L.MATERIAL,L.METHOD,L.QUANTITY}
 local xs=review and {22,500,830,1045}or {22,560,822};local widths=review and {470,310,200,150}or {515,245,190}
 for i,label in ipairs(headers)do W.Text(p,label,xs[i],headerY,widths[i],30,16,"muted")end
 p.rows={};p.review=review
 if not review then p.empty=W.Text(p,L.EMPTY_SELECTION,22,rowY,1100,50,16,"muted")end
 p.list=W.Scroll(p,1170,rowY,24,rowStep*5,#J.selected,5,function(offset)
  for i,b in ipairs(p.rows)do
   local entry=J.selected[offset+i]
   if b.edit then bindQuantity(b,entry)end
   b:SetShown(entry~=nil)
   if entry then
    local v=item(entry.id);b.name:SetText(v.name);b.method:SetText(method(v))
    if b.amount then b.amount:SetText(entry.goal and tostring(entry.goal)or L.CONTINUOUS)end
    if b.progress then b.progress:SetText(entry.goal and ((J.progress[entry.id]or 0).." / "..entry.goal)or"-")end
   end
  end
 end)
 for i=1,5 do
  local b=W.Frame("Frame",p,12,rowY+(i-1)*rowStep,1144,rowStep-4);W.Rule(b,0,rowStep-5,1140)
  b.name=W.Text(b,"",10,4,review and 470 or 515,44,17);b.method=W.Text(b,"",review and 488 or 548,4,review and 310 or 245,44,17)
  if review then b.amount=W.Text(b,"",818,4,200,44,17);b.progress=W.Text(b,"",1033,4,100,44,17)
  else
   b.edit=W.Edit(b,"",810,9,190);b.hint=W.Text(b.edit,L.CONTINUOUS,12,0,166,34,15,"muted")
   b.remove=W.Button(b,L.REMOVE,1028,9,100,function()
    local entry=b.edit.entry
    if entry then N.RemoveFixtureFromSeeker(entry.id)end
   end,"paper",34)
   b.remove:SetHighlightTexture("Interface\\Buttons\\WHITE8X8","BLEND")
   b.remove:GetHighlightTexture():SetVertexColor(.25,.17,.07,.20)
   W.Bind(b.edit,"OnEditFocusGained","quantity focus",function(e)e.focused=true;b.hint:Hide()end)
   W.Bind(b.edit,"OnTextChanged","quantity draft",function(e)if not e.binding and e.entry then J.drafts[e.entry.id]=e:GetText()end end)
   W.Bind(b.edit,"OnEnterPressed","quantity commit",function(e)if commit(e)then e:ClearFocus();N.RefreshJourney()end end)
   W.Bind(b.edit,"OnEditFocusLost","quantity blur",function(e)
    e.focused=false
    if not e.binding then commit(e);N.RefreshJourney()end
   end)
   W.Bind(b.edit,"OnEscapePressed","quantity revert",function(e)if e.entry then J.drafts[e.entry.id]=nil;e.binding=true;e:SetText(e.entry.goal and tostring(e.entry.goal)or"");e.binding=false end;e:ClearFocus();N.RefreshJourney()end)
  end
  b:EnableMouseWheel(true);W.Bind(b,"OnMouseWheel","selected scroll",function(_,d)p.list:Step(-d)end);p.rows[i]=b
 end
 p.add=W.Button(p,review and L.MATERIALS or L.ADD,12,480,300,function()N.Show(review and "setup" or "choose")end)
 if not review and N.expanded then N.expanded.zoneMenu(p)
 elseif not review and N.targets then
  local menu=W.Panel(p,248,140,310,82,"leather")
  p.zoneMenu=menu;menu:EnableMouse(true);menu:SetFrameLevel(p:GetFrameLevel()+20);menu:Hide()
  W.Bind(p.zoneChoice,"OnClick","select zone",function()menu:SetShown(not menu:IsShown())end)
  W.Bind(p,"OnHide","close zones",function()menu:Hide()end)
  for i,z in ipairs(N.targets.data.zones)do
   W.Button(menu,z.name,5,5+(i-1)*36,300,function()
    menu:Hide()
    for index,id in ipairs(N.ZoneMapIDs)do if id==z.id then N.SetFixtureSeekerZone(index);break end end
   end,"paper",34)
  end
 end
 if not review then p.build=W.Button(p,L.BUILD,950,480,246,function()if N.BuildInspectionTargets then N.BuildInspectionTargets()else N.Feedback(L.BUILD_HINT)end end);p.buildHint=W.Text(p,L.BUILD_HINT,330,480,590,32,14,"muted")end
end
N.builders.setup=function(p)selectionTable(p,false)end
N.builders.goals=function(p)selectionTable(p,true)end
local function materialHeader(p)
 local h=N.materialHeader
 if not h then
  h=W.Frame("Frame",N.root,604,86,610,84);N.materialHeader=h
  h.identity=W.Panel(h,0,0,350,44,"paper")
  h.identity.fill:SetColorTexture(.88,.79,.60,1)
  h.identity:SetBackdropBorderColor(.52,.36,.17,.5)
  h.icon=W.Icon(h.identity,10,6,"INV_Misc_QuestionMark",32)
  h.name=W.Text(h.identity,"",52,4,286,36,19);h.name:SetWordWrap(false)
  h.identity:EnableMouse(true)
  W.Bind(h.identity,"OnEnter","material identity tooltip",function()
   if GameTooltip then GameTooltip:SetOwner(h.identity,"ANCHOR_BOTTOM");GameTooltip:SetText(J.item.name);GameTooltip:Show()end
  end)
  W.Bind(h.identity,"OnLeave","material identity tooltip",function()if GameTooltip then GameTooltip:Hide()end end)
  h.star=W.Button(h,"",362,5,36,function()N.Feedback(string.format(L.MATERIAL_STAR_PREVIEW,J.item.name))end,"paper",34)
  h.star.icon=h.star:CreateTexture(nil,"ARTWORK");h.star.icon:SetPoint("CENTER",h.star,"CENTER",0,0);h.star.icon:SetSize(24,24)
  h.star.icon:SetTexture("Interface\\COMMON\\ReputationStar");h.star.icon:SetTexCoord(.5,1,0,.5)
  h.wowhead=W.Button(h,L.WOWHEAD,410,5,194,function()N.Feedback(string.format(L.MATERIAL_LINK_PREVIEW,J.item.id,J.item.name))end,"leather",34)
  h.seek=W.Button(h,L.ADD_SEEKER,359,49,245,function()
   if GameTooltip then GameTooltip:Hide()end
   if selected(J.item.id)then N.RemoveFixtureFromSeeker(J.item.id)else N.AddFixtureToSeeker(J.item.id)end
  end)
  local function tip(button,title)
   W.Bind(button,"OnEnter","material tooltip",function()if GameTooltip then GameTooltip:SetOwner(button,"ANCHOR_BOTTOM");GameTooltip:SetText(type(title)=="function" and title()or title);GameTooltip:AddLine(J.item.name,1,1,1);GameTooltip:Show()end end)
   W.Bind(button,"OnLeave","material tooltip",function()if GameTooltip then GameTooltip:Hide()end end)
  end
  tip(h.star,L.MATERIAL_STAR);tip(h.wowhead,L.MATERIAL_WOWHEAD)
  tip(h.seek,function()return selected(J.item.id)and L.REMOVE_SEEKER or L.ADD_SEEKER end)
  N.materialBack=W.Button(N.root,L.J_BACK,440,91,150,function()N.Show("materials")end,"leather",34)
  N.materialBack.label:SetFont("Fonts\\FRIZQT__.TTF",13,"")
  N.researchDivider=W.Frame("Frame",N.root,24,174,1192,6)
  W.Rule(N.researchDivider,0,2,575);W.Rule(N.researchDivider,617,2,575)
  for i,size in ipairs({2,4,2})do
   local dot=N.researchDivider:CreateTexture(nil,"ARTWORK");dot:SetColorTexture(.52,.36,.17,.65)
   dot:SetSize(size,size);dot:SetPoint("CENTER",N.researchDivider,"CENTER",(i-2)*9,0)
  end
 end
 h.itemID=J.item.id;h.name:SetText(J.item.name);h.icon:SetTexture(N.ItemTexture and N.ItemTexture(J.item)or "Interface\\Icons\\"..J.item.icon)
 h.seek:SetShown(supported(J.item));h.seek:SetEnabled(supported(J.item));h.seek.label:SetText(selected(J.item.id)and L.ALREADY_SELECTED or L.ADD_SEEKER)
 h:Show();N.materialBack:Show();N.crumb:Hide()
 N.sectionRule:Hide();N.researchDivider:Show()
 N.search:SetWidth(290);N.searchHint:SetWidth(266);N.searchButton:ClearAllPoints();N.searchButton:SetPoint("TOPLEFT",N.root,"TOPLEFT",324,-91);N.searchButton:SetWidth(104)
 N.searchButton.label:SetWidth(88)
 if p.back~=N.materialBack then p.back:Hide();p.back=N.materialBack end
 p.addSeeker=h.seek;p.title:SetWidth(820)
 if not p.zoneCapsule then
  p.zoneCapsule=W.Panel(p,368,-3,510,38,"paper")
  p.zoneCapsule.fill:SetColorTexture(.88,.79,.60,1);p.zoneCapsule:SetBackdropBorderColor(.52,.36,.17,.5)
  p.zoneName=W.Text(p.zoneCapsule,"",12,2,486,34,21);p.zoneName:SetWordWrap(false)
  p.zoneSelect=W.IconButton(p,L.SET_SEEKER_ZONE,"INV_Pick_02",890,-2,function()N.SetFixtureSeekerZone(J.zone)end)
  p.zoneSelect:SetMotionScriptsWhileDisabled(true)
  W.Bind(p.zoneSelect,"OnEnter","zone choice tooltip",function()
   if GameTooltip then GameTooltip:SetOwner(p.zoneSelect,"ANCHOR_BOTTOM");GameTooltip:SetText(J.seekerZone==J.zone and L.SEEKER_ZONE or L.SET_SEEKER_ZONE);GameTooltip:AddLine(string.format(L.ZONE_IN_SEEKER,L.ZONE_NAMES[J.zone]),1,1,1);GameTooltip:Show()end
  end)
  W.Bind(p.zoneSelect,"OnLeave","zone choice tooltip",function()if GameTooltip then GameTooltip:Hide()end end)
 end
 local hasZone=p.zoneScroll:IsShown()
 p.zoneCapsule:SetShown(hasZone);p.zoneSelect:SetShown(hasZone);p.title:SetShown(not hasZone and not N.expanded)
 p.zoneName:SetText(p.title:GetText());p.zoneSelect.label:SetText(J.seekerZone==J.zone and L.SEEKER_ZONE or L.SET_SEEKER_ZONE)
 p.zoneSelect:SetEnabled(J.seekerZone~=J.zone)
 W.Select(p.zoneSelect,J.seekerZone==J.zone)
 local chosen=J.seekerZone==J.zone
 p.zoneSelect.icon:SetDesaturated(not chosen)
 local tone=chosen and 1 or .38
 p.zoneSelect.icon:SetVertexColor(tone,tone,tone,1)
end
local oldRefresh=N.RefreshJourney
function N.RefreshJourney()
 oldRefresh()
 if N.materialHeader then N.materialHeader:Hide();N.materialBack:Hide();N.researchDivider:Hide()end
 N.sectionRule:Show()
 N.crumb:Show();N.search:SetWidth(430);N.searchHint:SetWidth(406)
 N.searchButton:ClearAllPoints();N.searchButton:SetPoint("TOPLEFT",N.root,"TOPLEFT",464,-91);N.searchButton:SetWidth(126)
 N.searchButton.label:SetWidth(110)
 local p=N.pages[N.current];if not p then return end
 if N.current=="setup" or N.current=="goals" then
  p.list.total=#J.selected;p.list:Step(0);N.search:SetText(J.query)
  if p.empty then
   local any=#J.selected>0
   p.empty:SetShown(not any);p.list:SetShown(any);p.buildHint:SetShown(any)
   p.build:SetEnabled(any);p.build:SetAlpha(any and 1 or .4)
  end
  if p.zoneChoice then p.zoneChoice.label:SetText(L.ZONE_NAMES[J.seekerZone].."  v")end
 elseif N.current=="choose" then
  p.title:SetText(J.query=="" and L.CHOOSE_SEEKER or #J.matches==0 and L.J_EMPTY or string.format(L.J_MATCHES,#J.matches))
  p.title:SetWidth(850);p.help:SetText(L.CHOOSE_HELP);N.crumb:SetText(L.SEEKER.."   >   "..L.MATERIALS)
 elseif N.current=="materialReview" then
  local v=J.item or J.items[1];p.name:SetText(v.name);p.method:SetText(supported(v)and method(v)or L.J_UNKNOWN)
  p.help:SetText(supported(v)and L.ADD_NOTE or L.ADD_INFO);p.add:SetEnabled(supported(v)and not selected(v.id))
  p.add.label:SetText(selected(v.id)and L.ALREADY_SELECTED or L.ADD_SEEKER)
  N.search:SetText(v.name);N.crumb:SetText(L.SEEKER.."   >   "..L.MATERIALS)
 elseif N.current=="sources" or N.current=="nodes" then
  materialHeader(p)
 end
 N.UpdateSearchHint()
end
