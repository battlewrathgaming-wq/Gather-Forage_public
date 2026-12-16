local _,N=...
-- Display-only final pass. Each summary moves at most once, only to a clear site.
-- Every peer/node visit yields into the existing bounded presentation scheduler.
local function intersects(a,x,y,b)
 return x-a.half<b.x+b.half and x+a.half>b.x-b.half and y-a.top<b.y+b.bottom and y+a.bottom>b.y-b.top
end
function N.ResolveSummaryLayout(items,width,height,apply)
 local moved,unresolved=0,0
 local buckets={};local bin=32
 for _,a in ipairs(items)do bin=math.max(bin,a.half*2,a.top+a.bottom)end
 local function bounds(a,x,y)return math.floor((x-a.half)/bin),math.floor((x+a.half)/bin),math.floor((y-a.top)/bin),math.floor((y+a.bottom)/bin)end
 local function index(a,remove)
  local x1,x2,y1,y2=bounds(a,a.x,a.y)
  for x=x1,x2 do for y=y1,y2 do
   local key=x..':'..y;local bucket=buckets[key]
   if not bucket then bucket={};buckets[key]=bucket end
   bucket[a]=not remove or nil
  end end
 end
 for _,a in ipairs(items)do index(a);coroutine.yield()end
 local function collisions(a,x,y)
  local count,seen=0,{};local x1,x2,y1,y2=bounds(a,x,y)
  for col=x1,x2 do for row=y1,y2 do
   for b in pairs(buckets[col..':'..row]or {})do
    if not seen[b] and a~=b and intersects(a,x,y,b)then count=count+1 end
    seen[b]=true;coroutine.yield()
   end
   coroutine.yield()
  end end
  return count
 end
 for _,a in ipairs(items)do
  if collisions(a,a.x,a.y)>0 then
   local originX,originY=a.x,a.y;local found=false
   local function try(x,y)
    if x-a.half<4 or x+a.half>width-4 or y-a.top<4 or y+a.bottom>height-4 then return false end
    if x<a.left or x>a.right or y<a.upper or y>a.lower then return false end
    if collisions(a,x,y)>0 then return false end
    for _,p in ipairs(a.nodes)do
     local covered=p[1]>=x-a.half and p[1]<=x+a.half and p[2]>=y-a.top and p[2]<=y+a.bottom
     coroutine.yield();if covered then return false end
    end
    if apply(a,x,y)==false then return false end
    index(a,true);a.x,a.y=x,y;index(a);moved=moved+1;return true
   end
   -- Nearest small displacement first. A fixed search cannot loop indefinitely.
   for ring=1,10 do
    local d=ring*6*a.unit
    for _,offset in ipairs({{d,0},{-d,0},{0,d},{0,-d},{d,d},{-d,d},{d,-d},{-d,-d}})do
     if try(originX+offset[1],originY+offset[2])then found=true;break end
     coroutine.yield()
    end
    if found then break end
   end
  end
 end
 for _,a in ipairs(items)do if collisions(a,a.x,a.y)>0 then unresolved=unresolved+1 end end
 return moved,unresolved
end
