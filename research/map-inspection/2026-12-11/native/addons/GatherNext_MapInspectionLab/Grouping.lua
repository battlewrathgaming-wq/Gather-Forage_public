local _,N=...
-- Input is generated, uniquely identified, normalized and sorted on the bench.
-- Yield on every candidate/member visit; callers cap both resumes and elapsed work.
local cell,radius,aspect=.16,.12,1.5
N.groupParameters={cell=cell,radius=radius,aspect=aspect}
local function key(x,y)return math.floor(x/cell)..","..math.floor(y/cell)end
N.CellKey=key
local function center(g)g.x=(g.loX+g.hiX)/2;g.y=(g.loY+g.hiY)/2 end
local function fits(g,h)
 return ((math.max(g.hiX,h.hiX)-math.min(g.loX,h.loX))*aspect)^2+(math.max(g.hiY,h.hiY)-math.min(g.loY,h.loY))^2<=4*radius^2+1e-15
end
local function grow(g,h)
 g.loX=math.min(g.loX,h.loX);g.hiX=math.max(g.hiX,h.hiX)
 g.loY=math.min(g.loY,h.loY);g.hiY=math.max(g.hiY,h.hiY);center(g)
end
local function distance(g,h)return ((g.x-h.x)*aspect)^2+(g.y-h.y)^2 end
function N.Group(points)
 return coroutine.create(function()
  local groups,buckets={},{}
  for i,p in ipairs(points)do
   assert(type(p[1])=="number" and p[1]>=0 and p[1]<=1 and type(p[2])=="number" and p[2]>=0 and p[2]<=1,"Invalid coordinate")
   local k=key(p[1],p[2]);buckets[k]=buckets[k] or {}
   local b={x=p[1],y=p[2],loX=p[1],hiX=p[1],loY=p[2],hiY=p[2]}
   local best,score=nil,math.huge
   for _,g in ipairs(buckets[k])do
    local d=distance(g,b)
    if fits(g,b) and (d<score or d==score and g.id<best.id)then best,score=g,d end
    coroutine.yield()
   end
   if not best then
    best=b;best.id=p[3];best.members={};best.active=true
    groups[#groups+1]=best;buckets[k][#buckets[k]+1]=best
   end
   best.members[#best.members+1]=i;grow(best,b);coroutine.yield()
  end
  for _,g in ipairs(groups)do
   if g.active then
    while true do
     local target,score=nil,math.huge
     for _,h in ipairs(groups)do
      if h~=g and h.active and fits(g,h)then
       local d=distance(g,h)
       if d<score or d==score and h.id<target.id then target,score=h,d end
      end
      coroutine.yield()
     end
     if not target then break end
     for _,i in ipairs(target.members)do g.members[#g.members+1]=i;coroutine.yield()end
     grow(g,target);g.id=g.id<target.id and g.id or target.id
     target.active=false;coroutine.yield()
    end
   end
  end
  local result={}
  for _,g in ipairs(groups)do
   if g.active then g.count=#g.members;g.cell=key(g.x,g.y);result[#result+1]=g end
   coroutine.yield()
  end
  return result
 end)
end

-- Pixel-space, display-only placement: 12 stable edge candidates and one fallback.
-- Runs inside the same coroutine scheduler as drawing.
function N.Place(g,points,width,height,occupied,avoid,shared)
 local function clamp(v,a,b)return math.max(a,math.min(math.max(a,b),v))end
 local col,row=math.floor(g.x/cell),math.floor(g.y/cell)
 local x1=clamp(col*cell*width+17,22,width-22)
 local x2=clamp((col+1)*cell*width-17,22,width-22)
 local y1=clamp(row*cell*height+17,22,height-36)
 local y2=clamp((row+1)*cell*height-31,22,height-36)
 local candidates={};local hash=0
 for i=1,#g.id do hash=(hash*33+g.id:byte(i))%65521 end
 for e,edge in ipairs({"top","right","bottom","left"})do
  for i=1,3 do
   local f=i/4+(((hash+e*137+i*71)%101)/100-.5)*.16
   candidates[#candidates+1]={edge=edge,x=edge=="left" and x1 or edge=="right" and x2 or x1+(x2-x1)*f,y=edge=="top" and y1 or edge=="bottom" and y2 or y1+(y2-y1)*f}
  end
 end
 candidates[#candidates+1]={edge="interior",x=clamp(g.x*width,22,width-22),y=clamp(g.y*height,22,height-36)}
 if shared then
  -- One more icon-width outside a crowded cell, within the map margins.
  for i=1,12 do
   local c=candidates[i]
   local dx=c.edge=="left" and -36 or c.edge=="right" and 36 or 0
   local dy=c.edge=="top" and -44 or c.edge=="bottom" and 44 or 0
   candidates[#candidates+1]={edge="outer",x=clamp(c.x+dx,22,width-22),y=clamp(c.y+dy,22,height-36)}
  end
 end
 local best,score=nil,math.huge
 for _,c in ipairs(candidates)do
  local s=(c.edge==avoid and 1000 or 0)+(c.edge=="interior" and 150 or 0)+math.sqrt(((c.x/width-g.x)/cell)^2+((c.y/height-g.y)/cell)^2)*100
  if c.edge=="outer" then s=s+250 end
  for _,i in ipairs(g.members)do
   local p=points[i];if math.abs(p[1]*width-c.x)<=17 and p[2]*height>=c.y-17 and p[2]*height<=c.y+31 then s=s+100000 end
   coroutine.yield()
  end
  for _,o in ipairs(occupied)do
   if math.abs(c.x-o.x)<(shared and 34 or 28) and c.y-14<o.y+28 and c.y+28>o.y-14 then
    -- For multi-material layouts, prefer a covered dot to stacked controls.
    s=s+(shared and 100000*(#g.members+1) or 10000)
   end
   coroutine.yield()
  end
  if s<score then best,score=c,s end
 end
 return best
end
