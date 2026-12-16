local _,N=...
local V=N.view
V.displays={};V.displayOrder={};V.fades={};V.clock=0;V.fadeCursor=1
local function touch(key)
 for i,v in ipairs(V.displayOrder)do if v==key then table.remove(V.displayOrder,i);break end end
 V.displayOrder[#V.displayOrder+1]=key
end
function V:Schedule(active)
 self.working=active
 self.driver:SetScript('OnUpdate',(active or #self.fades>0)and function(_,elapsed)
  if V.activeDisplay and not V.activeDisplay.valid then N.End(false,'map-reset');return end
  local start=debugprofilestop();V:Animate(elapsed);N.Step(start)
  if not N.worker and #V.fades==0 then if N.current then V:Header(N.current)end;V:Schedule(false)end
 end or nil)
end
function V:Discard(record)
 if not record then return end
 if self.displays[record.key]==record then self.displays[record.key]=nil end
 for i,key in ipairs(self.displayOrder)do if key==record.key then table.remove(self.displayOrder,i);break end end
 for _,list in ipairs({record.dots,record.groups})do for _,pin in ipairs(list)do
  if pin.record==record then self.map:RemovePin(pin)end
 end end
end
function V:Clear()
 self.fades={};self.fadeCursor=1;self.nextReveal=nil;self:Schedule(false);self.hover=nil
 local r=self.activeDisplay
 if r then
  if r.complete and r.valid then
   for _,list in ipairs({r.dots,r.groups})do for _,pin in ipairs(list)do pin:Hide();pin.revealAlpha=1;pin.fadeAt=nil end end
  else self:Discard(r)end
 end
 self.activeDisplay=nil;self.dots={};self.byIndex={};self.groups={}
 self.card:Hide();self.suspended:Hide();if self.link then self.link:Hide()end
end
function V:DropDisplays()
 local all={};for _,r in pairs(self.displays)do all[#all+1]=r end
 for _,r in ipairs(all)do self:Discard(r)end
end
function V:Restore(c,w,h)
 local r=self.displays[c.cacheKey]
 if not r then return false end
 if not r.valid or not r.complete or r.w~=w or r.h~=h or r.points~=c.points then self:Discard(r);return false end
 touch(r.key);self.activeDisplay=r;self.dots=r.dots;self.byIndex=r.byIndex;self.groups=r.groups
 -- Rebind presentation only. Positions, textures and connecting lines are retained.
 self:Restyle()
 for _,list in ipairs({self.dots,self.groups})do for _,pin in ipairs(list)do pin.revealAlpha=1;pin:SetAlpha(pin.targetAlpha or 1);pin:Show()end end
 for _,pin in ipairs(self.groups)do pin:EnableMouse(true)end
 return true
end
function V:StartDisplay(c,w,h)
 self:Discard(self.displays[c.cacheKey])
 -- Evict before allocating; four complete scope displays at most.
 if #self.displayOrder>=4 then self:Discard(self.displays[self.displayOrder[1]])end
 local r={key=c.cacheKey,w=w,h=h,points=c.points,dots={},byIndex={},groups={},valid=true,complete=false}
 self.activeDisplay=r;self.displays[r.key]=r;touch(r.key)
 self.dots=r.dots;self.byIndex=r.byIndex;self.groups=r.groups
end
function V:CompleteDisplay()self.activeDisplay.complete=true end
function V:QueueReveal(pin,start)
 pin.fadeAt=start;pin.revealAlpha=0;pin:SetAlpha(0);self.fades[#self.fades+1]=pin
end
function V:RevealGroup(pin,g)
 -- Short stagger creates the same centre-out, whole-group arrival as the overview.
 local start=math.max(self.clock,self.nextReveal or self.clock);self.nextReveal=start+.032
 for _,index in ipairs(g.members)do self:QueueReveal(self.byIndex[index],start)end
 self:QueueReveal(pin,start)
end
function V:Animate(elapsed)
 self.clock=self.clock+math.max(0,elapsed or 0)
 local start=debugprofilestop();local count=math.min(160,#self.fades)
 for _=1,count do
  if self.fadeCursor>#self.fades then self.fadeCursor=1 end
  local pin=self.fades[self.fadeCursor];if not pin then break end
  local t=math.max(0,math.min(1,(self.clock-pin.fadeAt)/.18));local alpha=t*t*(3-2*t)
  pin.revealAlpha=alpha;pin:SetAlpha(alpha*(pin.targetAlpha or 1))
  if pin.isSummary then pin:EnableMouse(t>.2 and not self.placing)end
  if t>=1 then pin.fadeAt=nil;self.fades[self.fadeCursor]=self.fades[#self.fades];self.fades[#self.fades]=nil
  else self.fadeCursor=self.fadeCursor+1 end
  if debugprofilestop()-start>=.4 then break end
 end
end

-- Field Kit shares native pin templates, placement, focus and animation.
-- It never takes over the inspection card, current request or display cache.
function N.PlanningView(map,sites,icons,occupied,w,h,nodes,sources,detail)
 N.EnsurePinMixins()
 local view=setmetatable({map=map,detail=detail,context={emphasis='all'},activeDisplay={valid=true},
  dots={},byIndex={},groups={},fades={},fadeCursor=1,clock=0},{__index=V})
 view.worker=coroutine.create(function()
  local buckets,ids,groups={},{},{}
  for _,site in ipairs(sites)do
   local xy=math.floor(site.x*1000+.5)*1001+math.floor(site.y*1000+.5)
   for id in pairs(site.itemIDs)do
    if icons[id] and ((site.category=="nodes" and nodes) or (site.category~="nodes" and sources)) then
     local b=buckets[id]
     if not b then b={points={},seen={}};buckets[id]=b;ids[#ids+1]=id end
     if not b.seen[xy] then
      local pt={site.x,site.y,id..'/'..xy}
      b.seen[xy]=pt
      b.points[#b.points+1]=pt
     end
     if detail and site.sourceKind=='npc' then b.seen[xy].creature=site end
    end
   end
   coroutine.yield()
  end
  table.sort(ids)
  for _,id in ipairs(ids)do
   local points,list=N.Cluster(buckets[id].points)
   for _,g in ipairs(list)do
    g.panel=view;g.icon=icons[id];g.points=points;g.materialID=id
    groups[#groups+1]=g
   end
  end
  table.sort(groups,N.RevealOrder)
  for _,g in ipairs(groups)do
   local placement=N.Place(g,g.points,w,h,occupied,nil,true)
   g.pinX=placement.x/w
   occupied[#occupied+1]=placement
   for i,index in ipairs(g.members)do
    local pt=g.points[index]
    if pt.creature then
     g.creatures=g.creatures or {}
     g.creatures[#g.creatures+1]=pt.creature
    end
    -- A shared location still belongs to each material's focus group.
    -- Give every membership its own line and global index.
    local key=pt[3]
    view:Point(pt,key);g.members[i]=key
    coroutine.yield()
   end
   g.points=nil
   view:Group(g,placement,w,h)
   coroutine.yield()
  end
  view:Restyle()
 end)
 return view
end
function V:PlaceMode(armed)
 if self.placing==armed then return end
 self.placing=armed
 if armed and self.detail then self.detail(nil)end
 for _,pin in ipairs(self.groups)do pin:EnableMouse(not armed and pin.revealAlpha>.2)end
end
function V:StepPlanning(elapsed)
 local start=debugprofilestop()
 self:Animate(elapsed)
 for i=1,160 do
  if not self.worker or debugprofilestop()-start>=1.25 then break end
  local ok,err=coroutine.resume(self.worker)
  if not ok then self.worker=nil;error(err,0)end
  if coroutine.status(self.worker)=='dead' then self.worker=nil end
 end
 return self.worker or #self.fades>0
end
function V:ClosePlanning()
 if self.detail then self.detail(nil);self.detail=nil end
 self.worker=nil;self.hover=nil
 for _,list in ipairs({self.groups,self.dots})do
  for _,pin in ipairs(list)do
   if pin.record==self.activeDisplay then self.map:RemovePin(pin)end
  end
 end
end
