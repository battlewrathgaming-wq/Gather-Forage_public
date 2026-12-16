-- Bench-only policy. Keep the compact modules intact and bound decoded data.
local _,ns = ...
local expiry = 15*60
local function trim(list,now,clear)
    local nextDelay
    for i=#list,1,-1 do
        local entry = list[i]
        if entry.users == 0 then
            local remaining = expiry-(now-entry.last)
            if clear or remaining <= 0 then
                table.remove(list,i)
            elseif not nextDelay or remaining < nextDelay then
                nextDelay = remaining
            end
        end
    end
    return nextDelay
end

-- Most recent at the front. The whole list is tiny, including pinned entries.
local function request(list,limit,id,now,decode)
    for i,entry in ipairs(list) do
        if entry.id == id and (entry.users>0 or now-entry.last<expiry) then
            if i>1 then
                table.remove(list,i)
                table.insert(list,1,entry)
            end
            entry.last = now
            return entry
        end
    end
    local value = decode(id)
    trim(list,now)
    local entry = {id=id,last=now,users=0,value=value}
    if #list == limit then
        local i = limit
        while i>0 and list[i].users>0 do i=i-1 end
        if i==0 then return entry end -- caller can use this one without retaining it
        table.remove(list,i)
    end
    table.insert(list,1,entry)
    return entry
end

function ns.decodeRanking(raw)
    local summaries = {}
    for map,s,p,l,t,h,n in raw:gmatch('(%d+),(%d+),(%d+),(%d+),(%d+),(%-?%d+),(%d+)') do
        summaries[tonumber(map)] = {
            sources=tonumber(s),positions=tonumber(p),locations=tonumber(l),sites=tonumber(t),
            highest=h ~= '-1' and tonumber(h) or false,nodeLocations=tonumber(n)
        }
    end
    return summaries
end

function ns.session(cfg,loadModule,rankStrings,clock,after)
    assert(cfg.compact)
    local source = ns.reader(cfg,loadModule)
    local reader = {item=source.item,points=source.points}
    local maps,ranks,owners = {},{},{}
    local scheduled = false
    local function wake()
        local now = clock()
        local a,b = trim(maps,now),trim(ranks,now)
        local delay = a and b and math.min(a,b) or a or b
        if delay then after(delay,wake) else scheduled = false end
    end
    local function schedule()
        if not scheduled then
            scheduled = true
            after(expiry,wake)
        end
    end
    local function decodeMap(id)
        local raw = source.bundle(id)[id]
        assert(type(raw)=='string','Expected compact zone data')
        return ns.openMap(raw,id,cfg)
    end
    local function decodeRank(id)
        return ns.decodeRanking(assert(rankStrings[id],'Unknown material'))
    end
    function reader.zone(id)
        local entry = request(maps,3,id,clock(),decodeMap)
        schedule()
        return entry.value
    end
    function reader.rank(id)
        local entry = request(ranks,8,id,clock(),decodeRank)
        schedule()
        return entry.value
    end
    -- An owner protects at most one map. Setting nil releases just that owner.
    function reader.protect(owner,id)
        assert(owner=='seeker' or owner=='planning' or owner=='guidance')
        local old = owners[owner]
        if old and old.id==id then return old.value end
        local now = clock()
        -- Decode before releasing the old selection so failure preserves it.
        local replacement
        if id then replacement = request(maps,3,id,now,decodeMap) end
        if old then
            old.users = old.users-1
            old.last = now
            schedule()
        end
        if replacement then
            -- Three distinct protections may have occupied all slots at request time.
            if #maps==3 and replacement~=maps[1] then
                assert(old and old.users==0)
                for i,entry in ipairs(maps) do
                    if entry==old then table.remove(maps,i); break end
                end
                table.insert(maps,1,replacement)
            end
            replacement.users = replacement.users+1
        end
        owners[owner] = replacement
        return replacement and replacement.value
    end
    function reader.clear()
        local now = clock()
        trim(maps,now,true)
        trim(ranks,now,true)
    end
    function reader.counts() return #maps,#ranks end
    return reader
end
