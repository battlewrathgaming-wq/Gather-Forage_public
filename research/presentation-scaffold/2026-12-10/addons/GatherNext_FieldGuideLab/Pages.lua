local _, N = ...
local W,L=N.W,N.L
N.builders={}; N.pageTabs={}
local icons={"INV_Fabric_Linen_01","INV_Ore_Copper_01","INV_Misc_LeatherScrap_03","INV_Ore_Silver_01","INV_Misc_LeatherScrap_05","INV_Misc_Herb_01"}
local function heading(p,title,sub)
 W.Text(p,title,12,0,800,32,23);if sub then W.Text(p,sub,12,33,1150,25,13,"muted") end
end
local function shelf(p,label,items,y,made)
 W.Text(p,label,12,y,600,28,21);W.Rule(p,12,y+32,1180)
 if made then W.Button(p,L.ALL_PROFS.."  v",945,y,200,nil,"paper",28) end
 local page=0;local cards={}
 local function draw()
  for i,c in ipairs(cards) do local k=page*4+i;c.name:SetText(items[k] or "");c.icon:SetTexture("Interface\\Icons\\"..icons[(k-1)%#icons+1]) end
 end
 for i=1,4 do
  local index=i; local b=W.Button(p,"",12+(i-1)*280,y+45,266,function()N.Show("sources")end,"paper",76)
  b.icon=W.Icon(b,12,23,icons[i],30);b.name=W.Text(b,"",53,9,192,58,17);cards[i]=b
 end
 W.Button(p,"<",1146,y+45,36,function()page=math.max(0,page-1);draw()end,"paper",34)
 W.Button(p,">",1146,y+87,36,function()page=math.min(math.ceil(#items/4)-1,page+1);draw()end,"paper",34)
 draw();N.shelves=N.shelves or {};N.shelves[#N.shelves+1]={cards=cards,next=function()page=math.min(1,page+1);draw()end}
end
function N.builders.materials(p)
 heading(p,L.MATERIALS,L.SECTION_NOTE)
 shelf(p,L.MADE,L.CRAFT_NAMES,65,true)
 shelf(p,L.RECENT,L.MATERIAL_NAMES,222)
 shelf(p,L.SAVED,{L.LINEN,L.COPPER,"Light Leather","Wool Cloth","Silver Ore","Silk Cloth","Briarthorn","Medium Leather"},379)
end
local function results(p,node)
 local zoneWidths={340,834};local zx=12;local sx=368
 W.Text(p,L.ZONES,zx,0,125,30,22);W.Text(p,L.ZONE_TOTAL,145,3,80,24,13,"muted")
 W.Text(p,node and L.NODES or L.HIGH,232,0,105,30,15,"ink","RIGHT");W.Rule(p,zx,40,330)
 local selectedZone=1;local rows={};local sourceRows={};local alternative=1;local current=nil
 local title=W.Text(p,L.SOURCES.." - "..L.BARRENS,sx,0,480,34,21)
 W.Button(p,node and L.COUNT or L.CHANCE,sx+490,0,170,nil,"paper")
 W.Button(p,L.ALL_SOURCES,sx+668,0,158,nil,"paper")
 local sourceStart=node and 208 or 88;local visible=node and 5 or 8
 local selected=W.Text(p,L.SELECTED..(node and L.NODE_NAMES[1] or L.SOURCE_NAMES[1]),sx,466,820,25,16)
 local function pick(b,label)
  if current then W.Select(current,false) end;current=b;W.Select(b,true);selected:SetText(L.SELECTED..label)
 end
 if node then
  W.Text(p,L.PRIMARY,sx,42,550,24,16,"muted")
  local primary=W.Button(p,"",sx,72,800,nil,"paper",54)
  W.Icon(primary,12,12,"INV_Ore_Copper_01",30)
  W.Text(primary,L.NODE_NAMES[1],52,8,370,36,19);W.Text(primary,L.MINING,470,8,130,36,16)
  W.Text(primary,"212 "..L.SEEN,640,8,140,36,16,"ink","RIGHT")
  W.Bind(primary,"OnClick","node row",function()pick(primary,L.NODE_NAMES[1])end);pick(primary,L.NODE_NAMES[1])
  W.Text(p,L.ALTERNATIVES,sx,138,650,24,15,"muted")
  local tabs;tabs=W.Tabs(p,{L.CREATURES,L.OBJECTS},sx,168,260,function(i)
   alternative=i;for k,b in ipairs(tabs)do W.Select(b,k==i)end
   if N.activeSourceScroll then N.activeSourceScroll:Step(-100) end
  end);W.Select(tabs[1],true);N.nodeTabs=tabs
 else
  W.Text(p,L.SOURCE_TOTAL,sx,40,200,24,13,"muted")
 end
 local hy=node and 205 or 57
 -- Gatherable's lower header sits within the scroll region; rows begin beneath it.
 if node then sourceStart=238;visible=4 end
 W.Text(p,L.SOURCES,sx+12,hy,380,26,16);W.Text(p,L.REPORTED,sx+500,hy,150,26,16,"ink","RIGHT");W.Text(p,L.SEEN,sx+685,hy,100,26,16,"ink","RIGHT")
 for i=1,visible do
  local b=W.Button(p,"",sx,sourceStart+(i-1)*45,800,nil,"paper",43)
  b.row=true;W.Rule(b,4,42,792)
  b.label:Hide();b.name=W.Text(b,"",45,4,436,35,17);b.rate=W.Text(b,"",490,4,160,35,17,"ink","RIGHT");b.seen=W.Text(b,"",685,4,100,35,17,"ink","RIGHT")
  W.Icon(b,9,9,"INV_Misc_Head_Human_01",24)
  W.Bind(b,"OnClick","source row",function()pick(b,b.name:GetText())end);sourceRows[i]=b
 end
 local sourceScroll=W.Scroll(p,sx+802,sourceStart,24,visible*45,40,visible,function(offset)
  local rates={18,12,9,8,6,4};local counts={70,51,24,38,26,42,66,31}
  for i,b in ipairs(sourceRows)do local k=offset+i;local base=(k-1)%8+1
   b.name:SetText(node and alternative==2 and L.OBJECT_NAMES[(k-1)%4+1] or L.SOURCE_NAMES[base])
   b.rate:SetText(rates[base] and (rates[base].."%") or L.UNKNOWN);b.seen:SetText(tostring(counts[base]));W.Select(b,false)
  end
 end)
 sourceScroll:Refresh();p.sourceScroll=sourceScroll
 for _,b in ipairs(sourceRows)do b:EnableMouseWheel(true);W.Bind(b,"OnMouseWheel","source wheel",function(_,d)sourceScroll:Step(-d)end)end
 if node then N.activeSourceScroll=sourceScroll else pick(sourceRows[1],L.SOURCE_NAMES[1]) end
 local zoneScroll=W.Scroll(p,zx,48,330,414,18,9,function(offset)
  for i,b in ipairs(rows)do local k=offset+i;b.zoneIndex=k;b.name:SetText(L.ZONE_NAMES[k]);b.value:SetText(node and tostring(212-(k-1)*9) or ((19-k).."%"));W.Select(b,k==selectedZone) end
 end)
 for i=1,9 do
  local b=W.Button(zoneScroll,"",0,(i-1)*46,307,nil,"paper",44);b.label:Hide()
  W.Icon(b,8,10,"INV_Misc_Map_01",24);b.name=W.Text(b,"",40,1,191,42,15);b.value=W.Text(b,"",232,2,64,40,17,"ink","RIGHT")
  W.Bind(b,"OnClick","zone row",function()selectedZone=b.zoneIndex;zoneScroll:Refresh();title:SetText(L.SOURCES.." - "..L.ZONE_NAMES[selectedZone]);N.Feedback(L.BENCH_ONLY)end)
  rows[i]=b
 end
 zoneScroll:Refresh();p.zoneScroll=zoneScroll
 W.Button(p,L.LOCATION,sx,504,247,function()N.OpenMap(false)end)
 W.Button(p,L.STAR,sx+258,504,278)
 W.Button(p,L.WOWHEAD,sx+547,504,278)
 W.Text(p,L.CAVEAT,zx,476,330,62,12,"muted")
end
function N.builders.sources(p) results(p,false) end
function N.builders.nodes(p) results(p,true) end
local function simpleTable(p,columns,data,y,widths,onselect)
 local total=1184;local x=12
 for i,s in ipairs(columns)do W.Text(p,s,x+10,y,widths[i]-20,28,16,"muted");x=x+widths[i]end
 W.Rule(p,12,y+32,total);local selected
 for i,row in ipairs(data)do
  local index=i;local b=W.Button(p,"",12,y+44+(i-1)*58,total,nil,"paper",54);b.label:Hide();local bx=10
  b.row=true;W.Select(b,false);W.Rule(b,4,53,total-8)
  for k,s in ipairs(row)do W.Text(b,s,bx,4,widths[k]-20,44,17);bx=bx+widths[k]end
  W.Bind(b,"OnClick","table row",function()if selected then W.Select(selected,false)end;selected=b;W.Select(b,true);if onselect then onselect(index)end end)
 end
end
local function starTabs(p,active)
 local t=W.Tabs(p,{L.MATERIALS,L.RESULTS},12,8,210,function(i)N.Show(i==1 and "starred" or "starredSources")end);W.Select(t[active],true)
end
function N.builders.starred(p)
 starTabs(p,1)
 simpleTable(p,{L.MATERIAL,L.METHOD},{{L.LINEN,L.CREATURES},{L.COPPER,L.MINING},{"Light Leather","Skinning"},{"Wool Cloth",L.CREATURES}},65,{760,424})
 W.Button(p,L.REVIEW,12,474,260,function()N.Show("sources")end);W.Button(p,L.SELECT,285,474,260,function()N.Show("setup")end);W.Button(p,L.REMOVE,1020,474,176)
end
function N.builders.starredSources(p)
 starTabs(p,2)
 simpleTable(p,{L.SOURCES,L.MATERIAL,L.ZONE},{{L.SOURCE_NAMES[1],L.LINEN,L.BARRENS},{L.NODE_NAMES[1],L.COPPER,L.BARRENS},{L.SOURCE_NAMES[3],L.LINEN,"Westfall"}},65,{460,350,374})
 W.Button(p,L.REVIEW,12,474,260,function()N.Show("sources")end);W.Button(p,L.SELECT,285,474,260,function()N.Show("targets")end);W.Button(p,L.REMOVE,1020,474,176)
end
local function seekerTabs(p,active)
 local pages={"setup","targets","planning","goals"}
 local t=W.Tabs(p,{L.MATERIALS,L.TARGETS,L.PLANNING,L.GOALS},12,0,225,function(i)if pages[i]=="planning" then N.OpenMap(true) else N.Show(pages[i])end end)
 p.seekerTabs=t
 W.Select(t[active],true)
end
N.SeekerTabs=seekerTabs
function N.builders.setup(p)
 seekerTabs(p,1);W.Text(p,L.PREP,12,58,760,36,23)
 W.Text(p,L.WHERE,12,104,235,30,16);W.Button(p,L.BARRENS.."  v",248,104,310,nil,"paper")
 simpleTable(p,{L.MATERIAL,L.METHOD,L.GOAL,L.PRIORITY},{{L.COPPER,L.MINING,L.CONTINUOUS,"-"},{"Light Leather","Skinning","20","-"},{L.LINEN,L.CREATURES,"30","-"}},158,{410,330,270,174})
 W.Button(p,L.ADD,12,474,240,function()N.Show("materials")end);W.Text(p,L.BUILD_HINT,270,478,600,30,14,"muted")
 W.Button(p,L.BUILD,950,474,246)
end
function N.builders.goals(p)
 seekerTabs(p,4)
 simpleTable(p,{L.MATERIAL,L.GOAL,"Progress"},{{L.COPPER,L.CONTINUOUS,"-"},{"Light Leather","20","8 / 20"},{L.LINEN,"30","6 / 30"}},88,{620,280,284})
 W.Button(p,L.MATERIALS,12,474,240,function()N.Show("setup")end)
end
function N.builders.targets(p)
 seekerTabs(p,2);W.Text(p,L.TARGET_HINT,12,54,1100,34,15,"muted")
 simpleTable(p,{L.SOURCES,L.PROVIDES,L.SEEN},{{L.NODE_NAMES[1],L.COPPER,"212"},{"Savannah Plainstrider","Light Leather","34"},{L.SOURCE_NAMES[1],L.LINEN,"70"}},106,{510,480,194})
 W.Button(p,L.LOCATION,12,474,260,function()N.OpenMap(false)end);W.Button(p,L.PLACE,285,474,260,function()N.OpenMap(false)end);W.Button(p,L.PLANNING,950,474,246,function()N.OpenMap(true)end)
end
