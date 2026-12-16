-- Inside CreatureCoverage.Prepare, after deduplication and bucketing.
-- With one active need every candidate contains that material, including
-- itself at distance zero. Visit neighbours in the original bucket order.
if result.needed==1 then
    local id=result.needIDs[1]
    local limit=reach*reach
    local sqrt=math.sqrt
    for i,p in ipairs(positions) do
        work()
        local count,total=0,0
        local px,py=p.x,p.y
        for x=p.bx-1,p.bx+1 do for y=p.by-1,p.by+1 do
            local bucket=buckets[cell(x,y)]
            if bucket then
                for j=1,#bucket do
                    if j%8==1 then work() end
                    local q=bucket[j]
                    local dx,dy=px-q.x,py-q.y
                    local d2=dx*dx+dy*dy
                    if d2<=limit then
                        count=count+1
                        total=total+sqrt(d2)
                    end
                end
            end
        end end
        result.points[i]={key=p.key,x=px,y=py,areaKeys=p.areaKeys,context=result.context,
            positions=count,sharedPositions=0,coverage=1,needed=1,
            byMaterial={[id]={positions=count,meanDistance=total/count,nearest=0}}}
    end
    return result
end
