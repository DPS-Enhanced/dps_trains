-- People who walk about in a station (DPS Enhanced, 2026-12-27): travellers who buy a ticket at a
-- machine and wait, somebody who cleans, a guard on his round.
--
-- The rounds are rolled from the crowd's seed and run on the server's clock, so every player sees
-- the same person at the same machine. Places and paths come from server/crowd.lua. What people do
-- where they stand comes from dps_npc.

local ROUND = 240000        -- ms in one round; everybody starts at a moment of their own
local PACE = 1.25           -- metres a second somebody walks, to plan with
local IN, OUT = 55.0, 72.0  -- metres from you: made inside the first, taken away beyond the second
local WORLD, THINGS = 1, 16

local function floorAt(at)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(at.x, at.y, at.z + 0.9, at.x, at.y, at.z - 0.9, WORLD, 0, 7)
    local _, hit, point = GetShapeTestResult(ray)
    return (hit == true or hit == 1) and point.z or nil
end

-- The shortest way over the marked points, from one to the other.
local function wayBetween(hall, from, to)
    local came, queue, n = { [from] = from }, { from }, 1
    while queue[n] and not came[to] do
        for _, link in ipairs(hall.links) do
            local other = link[1] == queue[n] and link[2] or link[2] == queue[n] and link[1]
            if other and not came[other] then
                came[other] = queue[n]
                queue[#queue + 1] = other
            end
        end
        n = n + 1
    end
    local way, at = {}, came[to] and to
    while at do
        table.insert(way, 1, hall.points[at])
        at = at ~= from and came[at] or nil
    end
    return way
end

-- One round: a list of { from, till, points } for a walk and { from, till, place, role, act } for a stop.
local function planRound(hall, w, round)
    local roll, stops, home = SharedDice(w.seed, round), {}, w.home
    if w.kind == 'traveller' then
        -- a ticket is bought once in a while, not every time round
        local first = (round + w.n) % 3 == 0
        if first then stops[1] = { place = w.tickets[roll(#w.tickets)], ms = 27000, role = 'commuter', act = 'machine' } end
        if roll(100) <= 60 then stops[#stops + 1] = { place = w.board, ms = 9000, role = 'reader' } end
        if w.extra and roll(100) <= 50 then
            stops[#stops + 1] = { place = w.extra.place, ms = w.extra.ms, role = 'commuter', act = w.extra.act }
            home = { place = w.home.place, role = w.extra.after or w.home.role }
        end
    else
        local order = {}
        for i = 1, #w.stops do order[i] = i end
        for i = #order, 2, -1 do
            local j = roll(i)
            order[i], order[j] = order[j], order[i]
        end
        for _, i in ipairs(order) do
            local s = w.stops[i]
            stops[#stops + 1] = { place = s.place, ms = roll(s.from, s.to), role = s.role }
        end
    end

    local list, t, at = {}, roll(8000, 40000), w.home.place
    list[1] = { from = 0, till = t, place = at, role = w.home.role }
    local function walk(to)
        local points, long, last = wayBetween(hall, at.point, to.point), 0.0, at.at.xy
        points[#points + 1] = to.at.xy
        for _, p in ipairs(points) do long, last = long + #(p - last), p end
        return points, math.floor(long / PACE * 1000) + 1500
    end
    for _, stop in ipairs(stops) do
        if stop.place == at then goto nextStop end
        local points, ms = walk(stop.place)
        local before = at
        at = stop.place
        local _, back = walk(w.home.place)
        if t + ms + stop.ms + back + 5000 > ROUND then
            at = before
            break
        end
        list[#list + 1] = { from = t, till = t + ms, points = points, start = before.at.xy, place = stop.place }
        list[#list + 1] = { from = t + ms, till = t + ms + stop.ms, place = stop.place, role = stop.role, act = stop.act }
        t = t + ms + stop.ms
        ::nextStop::
    end
    if #list > 1 then
        local points, ms = walk(w.home.place)
        list[#list + 1] = { from = t, till = t + ms, points = points, start = at.at.xy, place = w.home.place }
        t = t + ms
    end
    list[#list + 1] = { from = t, till = ROUND, place = w.home.place, role = home.role }
    return list
end

local function partAt(w, hall, clock)
    local t = clock + w.offset
    local round, into = t // ROUND, t % ROUND
    if w.round ~= round then w.round, w.list = round, planRound(hall, w, round) end
    for _, part in ipairs(w.list) do
        if into < part.till then return part, into - part.from end
    end
    return w.list[#w.list], 0
end

-- Where on a walk somebody is after so many ms: the spot, and the next point to go to.
local function along(part, into)
    local left, last = into / (part.till - part.from), part.start
    local long = 0.0
    for _, p in ipairs(part.points) do long, last = long + #(p - last), p end
    left, last = left * long, part.start
    for n, p in ipairs(part.points) do
        local leg = #(p - last)
        if left <= leg then return last + (p - last) * (leg > 0.0 and left / leg or 0.0), n end
        left, last = left - leg, p
    end
    return last, #part.points
end

local function make(w, hall, clock)
    local part, into = partAt(w, hall, clock)
    local spot, heading, leg = part.place.at.xy, part.place.at.w, 1
    if part.points then
        spot, leg = along(part, into)
        local to = part.points[leg] - spot
        heading = GetHeadingFromVector_2d(to.x, to.y)
    end
    local floor = floorAt(vec3(spot.x, spot.y, part.place.at.z))
    if not floor then return end
    local hash = lib.requestModel(w.model, 3000)
    if not hash then return end
    local ped = CreatePed(4, hash, spot.x, spot.y, floor, heading, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(ped) then return end
    SetEntityVisible(ped, false, false)     -- until they stand on the floor
    SetEntityCoordsNoOffset(ped, spot.x, spot.y, floor + 1.0, false, false, false)
    DressPerson(ped, SharedDice(w.seed, 7))
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCombatAttributes(ped, 17, true)
    SetPedDropsWeaponsWhenDead(ped, false)
    JustWaiting(ped)
    w.ped, w.floor, w.made, w.shown, w.part, w.leg, w.there = ped, floor, GetGameTimer(), false, part, leg, not part.points
    w.points = part.points
    w.late = into       -- joined halfway: no use starting at the machine again
    return ped
end

local function goTo(w, p, heading)
    TaskGoStraightToCoord(w.ped, p.x, p.y, w.floor + 1.0, 1.0, 20000, heading or 40000.0, 0.1)
end

local function lookAfter(w, hall, clock)
    local ped, now = w.ped, GetGameTimer()
    local at = GetEntityCoords(ped)
    local part, into = partAt(w, hall, clock)
    if part ~= w.part then
        w.part, w.turned, w.late = part, nil, 0
        if part.points then
            w.points, w.leg, w.told, w.there = part.points, 1, nil, false
            exports.dps_npc:Rest(ped, true)
            ClearPedTasks(ped)
        elseif w.there then
            w.told = nil
        end
    end
    local goal = part.place.at
    if part.points or not w.there then
        local points = w.points or { goal.xy }     -- somebody who is late still walks the whole way
        while w.leg < #points and #(at.xy - points[w.leg]) < 0.7 do w.leg, w.told = w.leg + 1, nil end
        local last = w.leg >= #points
        if last and #(at.xy - goal.xy) < 0.35 then
            w.there, w.told = true, nil
        elseif not w.told or now - w.told > 6000 then
            w.told = now
            goTo(w, points[math.min(w.leg, #points)], last and goal.w or nil)
        end
        -- held up for long: put right when nobody can see it
        if not part.points and into > 15000 and not IsEntityOnScreen(ped) then
            SetEntityCoordsNoOffset(ped, goal.x, goal.y, (floorAt(goal) or w.floor) + 1.0, false, false, false)
            w.there, w.told = true, nil
        end
        return
    end
    if w.told == 'done' then return end
    if not w.turned then
        w.turned = now
        ClearPedTasks(ped)
        TaskAchieveHeading(ped, goal.w, 1200)
    elseif now - w.turned > 1200 then
        w.told = 'done'
        exports.dps_npc:Live(ped, { role = part.role, seed = w.seed })
        if part.act and w.late < 3000 then exports.dps_npc:Act(ped, part.act) end
    end
end

local function takeOut(w, peds)
    for n = #peds, 1, -1 do
        if peds[n] == w.ped then table.remove(peds, n) end
    end
    RemovePerson(w.ped)
    w.ped = nil
end

---Lets people walk about until `here` says it is over. `peds`: the list the caller takes away.
function WalkAbout(stop, walkers, peds, here)
    local hall, told = stop.hall, 0
    while here() do
        local me, clock = GetEntityCoords(PlayerPedId()), GetNetworkTimeAccurate()
        local building = GetInteriorAtCoords(hall.middle.x, hall.middle.y, hall.middle.z + 1.0)
        local ready = building ~= 0 and IsInteriorReady(building)
        local far = #(me - hall.middle)
        for _, w in ipairs(walkers) do
            if not w.ped then
                if ready and far < IN then
                    local ped = make(w, hall, clock)
                    if ped then
                        peds[#peds + 1] = ped
                        if not here() then return RemovePerson(ped) end
                    end
                end
            elseif not DoesEntityExist(w.ped) or far > OUT then
                takeOut(w, peds)
            elseif IsPedFleeing(w.ped) then
                exports.dps_npc:Rest(w.ped)     -- ran off; made again when you have been away
            elseif not w.shown then
                local low = GetEntityCoords(w.ped).z - w.floor
                if low > 0.85 and low < 1.12 and not IsEntityInAir(w.ped) then
                    lookAfter(w, hall, clock)
                    if not w.there or exports.dps_npc:IsLiving(w.ped) then
                        w.shown = true
                        SetBlockingOfNonTemporaryEvents(w.ped, false)
                        ShowPerson(w.ped)
                        told = told + 1
                        lib.print.info(('hall %s: %s (%s) in view, %d of %d'):format(stop.key, w.model, w.kind, told, #walkers))
                    end
                elseif GetGameTimer() - w.made > 4000 then
                    lib.print.info(('hall %s: %s did not stand, %.2f m above the floor'):format(stop.key, w.model, low))
                    takeOut(w, peds)
                end
            else
                lookAfter(w, hall, clock)
                if not w.looked or GetGameTimer() - w.looked > 2000 then
                    w.looked = GetGameTimer()
                    for _, player in ipairs(GetActivePlayers()) do
                        local other = GetPlayerPed(player)
                        if other ~= 0 and #(GetEntityCoords(other) - GetEntityCoords(w.ped)) < 4.0 then
                            TaskLookAtEntity(w.ped, other, 2000, 2048, 3)
                            break
                        end
                    end
                end
            end
        end
        Wait(300)
    end
end

---Who walks about here, made ready: `names` for the travellers, and the staff that walk.
function WalkersFor(stop, names, seed, role)
    local hall, out = stop.hall, {}
    for n, model in ipairs(names) do
        local home = hall.homes[n]
        out[#out + 1] = { kind = 'traveller', n = n, model = model, seed = seed + n * 57, home = { place = home, role = role(model, seed + n * 57) },
            tickets = home.tickets, board = home.board, extra = home.extra }
    end
    for n, w in ipairs(hall.walkers) do
        out[#out + 1] = { kind = w.kind, n = n, model = w.model, seed = seed + 900 + n, home = w.stops[1], stops = w.stops }
    end
    for _, w in ipairs(out) do w.offset = SharedDice(w.seed, 11)(0, ROUND - 1) end
    return out
end
