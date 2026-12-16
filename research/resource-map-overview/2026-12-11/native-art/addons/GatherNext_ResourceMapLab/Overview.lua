local _,N=...
local P=N.Performance
N.overview={chosen={},visible=true,hidden={},relocated={},suppressed={},generation=0,validated={}}
local S=N.overview
N.inspectionSuppressionVersion=1
function N.KnownResources()
 if N.professionFixture then return N.professionFixture end
 local known={}
 if GetProfessions and GetProfessionInfo then for _,i in pairs({GetProfessions()})do
  local _,_,_,_,_,_,id=GetProfessionInfo(i);if id==182 then known.herbalism=true elseif id==186 then known.mining=true end
 end end
 return known
end
function N.Resources(id)
 local out,known={},N.KnownResources();local z=N.index.zones[id]
 for _,r in ipairs(z and z.resources or {})do if known[r.kind]then out[#out+1]=r end end;return out
end
function N.StopOverview(status,retain)
 S.generation=S.generation+1
 if S.running then P.Finish(status or 'cancelled')end
 S.running=nil;S.worker=nil;S.pending=nil;S.loaded=nil;S.gate=nil;S.layout=nil
 if N.renderer then
  N.renderer:Schedule(false);N.renderer:Abort()
  if not retain then N.renderer:HideRecords()end
 end
end
local function validate(payload,r)
 assert(payload and payload.schema==1 and payload.revision==N.index.revision and payload.groupRevision==N.index.groupRevision and payload.key==r.key,'Stale resource groups')
 assert(#payload.points==r.count and type(payload.groups)=='table','Invalid resource counts')
 if S.validated[r.key]==payload then return end
 local seen,total={},0
 for _,g in ipairs(payload.groups)do
  assert(g.count==#g.members and type(g.id)=='string' and g.cell==N.CellKey(g.x,g.y),'Invalid group')
  for _,i in ipairs(g.members)do
   local p=payload.points[i];assert(p and not seen[i] and p[1]>=0 and p[1]<=1 and p[2]>=0 and p[2]<=1,'Invalid group member')
   seen[i]=true;total=total+1;coroutine.yield()
  end
 end
 assert(total==r.count,'Incomplete group coverage');S.validated[r.key]=payload
end
function N.RefreshOverview(mapID,reason)
 local R=N.renderer;N.StopOverview(nil,true)
 local w,h;if R then w,h=R:Dimensions()end
 if S.mapID~=mapID or S.width~=w or S.height~=h then if R then R:Clear()end end
 S.mapID,S.width,S.height=mapID,w,h
 if not R then return end
 if not R:IsVisible() or not S.visible or next(S.suppressed)then R:HideRecords();return end
 local selected={};local c={records=0,resources=0,clusters=0,points=0,lines=0,cacheHits=0,groupsPrepared=0,groupsRestored=0,groupsRetained=0,resumes=0,fadeUpdates=0}
 for _,r in ipairs(N.Resources(mapID))do if S.chosen[r.key]then selected[r.key]=r;c.resources=c.resources+1;c.records=c.records+r.count end end
 if not next(selected)then R:Sync(selected);return end
 P.Start({fixture=reason or 'resource-overview',algorithm='baked-spiral',parameters='240 resumes / 1.25ms soft target; 2 groups / 32ms; fade 180ms',dataRevision=N.index.revision,mapID=mapID,environment=N.environment or 'unverified'})
 S.running=true;S.counts=c;S.createdBefore=R.created;S.nextRelease=0
 P.Measure('restore',function()c.groupsRestored,c.groupsRetained=R:Sync(selected)end)
 if c.groupsRestored+c.groupsRetained>0 then P.Mark('firstDots')end
 local zone=N.index.zones[mapID]
 S.worker=coroutine.create(function()
  assert(w>80 and h>80,'Map canvas not ready')
  local checked={}
  for _,ref in ipairs(zone.order)do
   local r=zone.resources[ref[1]]
   if selected[r.key]then
    local payload=N.payloads[r.key]
    if not payload then payload=coroutine.yield({load=r})end
    if not checked[r.key]then if S.validated[r.key]==payload then c.cacheHits=c.cacheHits+1 end;validate(payload,r);checked[r.key]=true end
    local g=assert(payload.groups[ref[2]],'Missing baked group');local id=r.key..'/'..g.id
    c.clusters=c.clusters+1
    if not R.records[id]then
     coroutine.yield('releaseGate')
     local occupied={};for _,record in ipairs(R.recordList)do if record.placement then occupied[#occupied+1]=record.placement end end
     local placement
     if g.count>1 then placement=N.Place(g,payload.points,w,h,occupied,S.relocated[id])end
     R:Begin(id,r,g,placement)
     local dots={}
     for _,i in ipairs(g.members)do dots[i]=R:Point(payload.points[i],r);c.points=c.points+1;coroutine.yield()end
     local summary=R:Group(g,r,dots,placement,w,h)
     for _,i in ipairs(g.members)do R:Connect(dots[i],summary,g,r);if summary then c.lines=c.lines+1 end;coroutine.yield()end
     R:Publish(S.reduced);c.groupsPrepared=c.groupsPrepared+1;P.Mark('firstDots')
     coroutine.yield('published')
    end
    coroutine.yield()
   end
  end
 end)
 R:Schedule(true)
end
function N.StepOverview()
 if not S.running then return end
 local ok,err=pcall(function()
  if S.pending then
   local r=S.pending;S.pending=nil
   S.loaded=P.Measure('load',function()
    local loader=C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
    assert(loader,'Addon loader unavailable');local yes,why=loader(r.addon);assert(yes,why or 'Resource payload unavailable')
    return assert(N.payloads[r.key],'Resource payload did not register')
   end)
  elseif S.worker then
   P.Measure('prepare',function()
    local started=debugprofilestop();local operations,released=0,0
    while operations<240 and debugprofilestop()-started<1.25 do
     if S.gate and not S.reduced and (GetTime()<S.nextRelease or released>=2)then break end
     S.gate=nil
     local success,result=coroutine.resume(S.worker,S.loaded);S.loaded=nil;assert(success,result);operations=operations+1
     if coroutine.status(S.worker)=='dead'then S.worker=nil;P.Mark('preparedGroups');break end
     if type(result)=='table'and result.load then S.pending=result.load;break
     elseif result=='releaseGate'then S.gate=true
     elseif result=='published'then released=released+1 end
    end
    if released>0 and not S.reduced then S.nextRelease=GetTime()+.032 end
    S.counts.resumes=S.counts.resumes+operations
   end)
  end
  if next(N.renderer.fades)then P.Measure('fade',function()S.counts.fadeUpdates=S.counts.fadeUpdates+N.renderer:Fade(S.reduced)end)end
  if not S.worker and not next(N.renderer.fades)then
   if N.renderer.layoutDirty and not S.layout then S.layout=N.renderer:LayoutWorker()end
   if S.layout then
    P.Measure('layout',function()
     local started=debugprofilestop()
     for i=1,240 do
      local success,result=coroutine.resume(S.layout);assert(success,result)
      if coroutine.status(S.layout)=='dead'then S.layout=nil;P.Count('layoutMoved',result.moved);P.Count('layoutUnresolved',result.unresolved);break end
      if debugprofilestop()-started>=1.25 then break end
     end
    end)
    if S.layout then return end
   end
   S.counts.framesCreated=N.renderer.created-S.createdBefore
   S.counts.framesReused=N.renderer:VisibleFrames()-S.counts.framesCreated
   for k,v in pairs(S.counts)do P.Count(k,math.max(0,v))end
   P.Mark('settledGroups');P.Finish();S.running=nil;N.renderer:Schedule(false)
  end
 end)
 if not ok then N.StopOverview('error');if geterrorhandler then geterrorhandler()('GatherNext Resource Map Lab: '..tostring(err))end end
end
function N.ChooseResource(r)
 if next(S.suppressed)then return end
 S.chosen[r.key]=not S.chosen[r.key]or nil;S.visible=true;N.RefreshOverview(S.mapID,'selection')
end
function N.ToggleOverview()
 if next(S.suppressed)then return end
 local chosen=false;for _,r in ipairs(N.Resources(S.mapID))do if S.chosen[r.key]then chosen=true;break end end
 if not chosen then if N.renderer then N.renderer:Drawer()end;return end
 S.visible=not S.visible;N.RefreshOverview(S.mapID,'layer-toggle')
end
function N.SuppressOverview(owner,hidden)
 assert(type(owner)=='string'and owner~='','Suppression needs an owner')
 S.suppressed[owner]=hidden and true or nil;N.RefreshOverview(S.mapID,'suppression')
 local R=N.renderer
 if R and R.portal then
  R.portal:EnableMouse(not next(S.suppressed));R.portal:SetAlpha(next(S.suppressed)and .35 or 1)
  if next(S.suppressed)then R.drawer:Hide();R.tooltip:Hide()end
 end
end
