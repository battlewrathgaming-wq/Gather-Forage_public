-- Local packaging experiment. The harness supplies the module loader.
local _,ns = ...
local function checkedRate(value)
    if value == '-1' then return false end
    return assert(tonumber(value))
end
local function numbers(text)
    local values = {}
    for number in text:gmatch('%d+') do values[#values+1] = tonumber(number) end
    return values
end
local function openMap(raw,id,cfg)
    local z = cfg.zones[id]
    local rows = {name=z.name,width=z.width,height=z.height,id=id,revision=cfg.revision,
                  sources={},items={}}
    local refs,points = {},{}
    local cut = assert(raw:find('#',1,true))
    for key,name,seen,coords in raw:sub(1,cut-1):gmatch('([^;|]+)|([^|]+)|(%d+)|([^;]*)') do
        refs[#refs+1] = key
        rows.sources[key] = {kind=key:match('^([^:]+)'),name=name,seen=tonumber(seen)}
        points[key] = coords
    end
    for itemID,text in raw:sub(cut+1):gmatch('(%d+)|([^;]+)') do
        rows.items[tonumber(itemID)] = text
    end
    return {rows=rows,refs=refs,positions={id=id,revision=cfg.revision,points=points}}
end
-- The session benchmark keeps the original strings for later reconstruction.
ns.openMap = openMap
local function openItem(map,text)
    local links,methods,nodes = text:match('^([^|]*)|([^|]*)|(.*)$')
    local item = {links={},methods={},nodes={}}
    local list = item.links
    for ref,method,rate in links:gmatch('(%d+),([a-z_]+),(%-?%d+)') do
        list[#list+1] = assert(map.refs[tonumber(ref)])
        list[#list+1] = method
        list[#list+1] = checkedRate(rate)
    end
    for method,s,p,l,h in methods:gmatch('([a-z_]+),(%d+),(%d+),(%d+),(%-?%d+)') do
        item.methods[method] = {sources=tonumber(s),positions=tonumber(p),
                                locations=tonumber(l),highest=checkedRate(h)}
    end
    for family,name,method,seen,ids in nodes:gmatch('([^,~]+),([^,]+),([^,]+),(%d+),([%d:]+)') do
        local keys = numbers(ids)
        for i,ref in ipairs(keys) do keys[i] = assert(map.refs[ref]) end
        item.nodes[#item.nodes+1] = {family=family,name=name,method=method,seen=tonumber(seen),keys=keys}
    end
    return item
end
function ns.reader(cfg,loadModule)
    local cache = {}
    local reader = {}
    function reader.bundle(id)
        local name = assert(cfg.owners[id],'Unknown map')
        if not cache[name] then
            local data = assert(loadModule(name),'Missing zone bundle')
            assert(data.revision == cfg.revision,'Zone revision mismatch')
            assert(data.maps and data.maps[id],'Missing map')
            cache[name] = data.maps
        end
        return cache[name]
    end
    function reader.zone(id)
        local maps = reader.bundle(id)
        local map = assert(maps[id])
        if type(map) == 'string' then
            map = openMap(map,id,cfg)
            maps[id] = map
        end
        assert(map.rows.id == id and map.positions.id == id)
        return map
    end
    function reader.item(map,id)
        local items = map.rows.items
        if type(items[id]) == 'string' then items[id] = openItem(map,items[id]) end
        return items[id]
    end
    function reader.points(map,key)
        local points = map.positions.points
        if type(points[key]) == 'string' then points[key] = numbers(points[key]) end
        return points[key]
    end
    return reader
end
