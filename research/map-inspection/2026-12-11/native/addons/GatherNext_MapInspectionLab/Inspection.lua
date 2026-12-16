local _,N=...
GatherNextMapInspectionLab=N
N.cache={};N.cacheOrder={};N.generation=0
local function touch(order,key)
 for i,v in ipairs(order)do if v==key then table.remove(order,i);break end end
 order[#order+1]=key
end
-- Same clockwise square-cell walk as the delivered general-resource index.
local ranks={};do
 local extent=math.ceil(1/.16);local cx,cy=math.floor(extent/2),math.floor(extent/2)
 local x,y,dx,dy,leg,done,turn=cx,cy,1,0,1,0,0
 for i=1,(extent*2+1)^2 do
  if x>=0 and y>=0 and x<extent and y<extent then ranks[x..','..y]=i end
  x,y=x+dx,y+dy;done=done+1
  if done==leg then done=0;dx,dy=-dy,dx;turn=turn+1;if turn%2==0 then leg=leg+1 end end
 end
end
function N.RevealRank(g)return ranks[N.CellKey(g.x,g.y)]or math.huge end
local function now()return debugprofilestop()end
local function drain(worker)
 while true do local ok,value=coroutine.resume(worker);assert(ok,value);if coroutine.status(worker)=='dead'then return value end;coroutine.yield()end
end
local function ordered(points)
 local a,b=points,{};local width=1;local n=#a
 local function less(p,q)return p[1]<q[1]or p[1]==q[1]and(p[2]<q[2]or p[2]==q[2]and p[3]<q[3])end
 while width<n do
  for start=1,n,width*2 do
   local i,j,stop=start,math.min(start+width,n+1),math.min(start+width*2-1,n);local leftEnd=j
   for k=start,stop do if i<leftEnd and(j>stop or not less(a[j],a[i]))then b[k]=a[i];i=i+1 else b[k]=a[j];j=j+1 end;coroutine.yield()end
  end
  a,b=b,a;width=width*2
 end
 return a
end
function N.Cluster(points)
 local sorted=ordered(points)
 return sorted,drain(N.Group(sorted))
end
function N.RevealOrder(a,b)
 local da,db=N.RevealRank(a),N.RevealRank(b)
 return da==db and a.id<b.id or da<db
end
function N.NewRequest(sourceKey,origin,d)
 d=d or N.fixture
 return {data=d,mode='inspection',owner='GatherNext_MapInspectionLab',origin=origin or 'Finder',materialID=d.material.id,mapID=d.mapID,revision=d.revision,scope=sourceKey and 'source' or 'material-zone',sourceKey=sourceKey,returnTo={surface=origin or 'Finder',materialID=d.material.id,mapID=d.mapID,sourceKey=sourceKey}}
end
function N.Cancel()
 N.generation=N.generation+1;N.worker=nil;N.current=nil
end
function N.Begin(request)
 local d=request.data or N.fixture
 assert(request.mode=='inspection' and request.mapID==d.mapID and request.materialID==d.material.id and request.revision==d.revision,'Unsupported inspection fixture')
 local sources={}
 for _,s in ipairs(d.sources)do if not request.sourceKey or request.sourceKey==s.key then sources[#sources+1]=s end end
 assert(#sources>0,'Unknown source')
 N.Cancel();local c={request=request,points={},groups={},sources=sources,ready=false,emphasis='all',selectedGroupID=nil,generation=N.generation,stats={slices=0,maxMS=0,totalMS=0,cached=false,displayCached=false,pins=0,placements=0}}
 request.requestID=c.generation;request.sourceKeys={};for _,s in ipairs(sources)do request.sourceKeys[#request.sourceKeys+1]=s.key end
 N.current=c
 local key=request.revision..'/'..request.mapID..'/'..request.materialID..'/'..(request.sourceKey or 'all')..'/.16/.12/1.5'
 c.cacheKey=key
 N.worker=coroutine.create(function()
  local cached=N.cache[key]
  if cached then c.points,c.groups=cached.points,cached.groups;c.stats.cached=true
  else
   local seen={}
   for _,s in ipairs(sources)do for _,xy in ipairs(s.positions)do
    local id=xy[3];local p=seen[id]
    if not p then p={xy[1],xy[2],id,sourceKeys={}};seen[id]=p;c.points[#c.points+1]=p end
    p.sourceKeys[#p.sourceKeys+1]=s.key;coroutine.yield()
   end end
   c.points=ordered(c.points)
  end
  assert(#c.points>0,'No recorded locations')
  if N.view then N.view:Header(c)end
  if not cached then
   c.groups=drain(N.Group(c.points))
   table.sort(c.groups,N.RevealOrder)
   cached={points=c.points,groups=c.groups};N.cache[key]=cached
  end
  touch(N.cacheOrder,key);if #N.cacheOrder>4 then N.cache[table.remove(N.cacheOrder,1)]=nil end
  local occupied={};local w,h=1002,668;if N.view then w,h=N.view:Dimensions()end
  assert(w>0 and h>0,'Map geometry unavailable')
  if N.view and N.view:Restore(c,w,h)then c.stats.displayCached=true
  else
   local layout=cached.layout
   if not layout or layout.w~=w or layout.h~=h then
    layout={w=w,h=h,positions={}}
    for i,g in ipairs(c.groups)do local placement=N.Place(g,c.points,w,h,occupied);occupied[#occupied+1]=placement;layout.positions[i]=placement;c.stats.placements=c.stats.placements+1;coroutine.yield()end
    cached.layout=layout
   end
   if N.view then N.view:StartDisplay(c,w,h)end
   for i,g in ipairs(c.groups)do
    for _,index in ipairs(g.members)do if N.view then N.view:Point(c.points[index],index);c.stats.pins=c.stats.pins+1 end;coroutine.yield()end
    if N.view then N.view:Group(g,layout.positions[i],w,h);c.stats.pins=c.stats.pins+1 end;coroutine.yield()
   end
   if N.view then N.view:CompleteDisplay()end
  end
  c.ready=true;if N.view then N.view:Restyle();N.view:Header(c)end
 end)
 return c
end
function N.Step(frameStart)
 local worker,c=N.worker,N.current;if not worker or not c then return end
 local start=now();frameStart=frameStart or start
 for i=1,160 do
  local ok,err=coroutine.resume(worker)
  if not ok then if N.End then N.End(false)else N.Cancel()end;geterrorhandler()('GatherNext Map Inspection Lab: '..tostring(err));return end
  if N.worker~=worker then return end
  if coroutine.status(worker)=='dead'then N.worker=nil;break end
  if now()-frameStart>=1.25 then break end
 end
 local elapsed=now()-start;c.stats.slices=c.stats.slices+1;c.stats.totalMS=c.stats.totalMS+elapsed;c.stats.maxMS=math.max(c.stats.maxMS,elapsed)
 if not N.worker and N.view then N.view:Schedule(false)end
end
function N.FocusGroup(c,id)
 c.selectedGroupID=c.selectedGroupID~=id and id or nil;c.emphasis=c.selectedGroupID and 'group' or 'all'
end
function N.SelectGroup(id)
 local c=N.current;if not c then return false end
 local found=false;for _,g in ipairs(c.groups)do if g.id==id then found=true;break end end;if not found then return false end
 N.FocusGroup(c,id)
 if N.view then N.view:Restyle();N.view:Header(c)end;return true
end
