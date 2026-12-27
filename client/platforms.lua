-- People waiting on the station platforms (DPS Enhanced, 2026-12-27).
--
-- The server says who waits at each stop and gives a number for the dice (server/crowd.lua). The
-- people are local, but the dice and the server's clock are the same in every player's game, so
-- everybody sees the same people do the same things: wait, read their phone, talk in pairs, walk
-- up and down, look at who comes near and at the train, and run when there is shooting.

local PEOPLE   = { 3, 7 }       -- on one platform
local OUTSIDE  = 110.0          -- metres from the stop, a station in the open
local INSIDE   = 80.0           -- and one below ground
local LOOK_MS  = 700            -- between looks at the ground while the station loads
local FLOOR    = { 0.4, 1.9 }   -- metres above the rail a platform can be
local LOOSE, HELD = 45.0, 60.0  -- metres from you: on their own feet inside the first, held beyond the second
local TURN_MS  = 26000          -- how long one thing is done
local PAIRS    = 45             -- % chance somebody stands talking with the next person

local WORLD, THINGS = 1, 16     -- what a probe can hit: the map, props

-- What a person does while waiting. `scenario` brings its own phone, cup or cigarette.
local DOES = {
    { scenario = 'WORLD_HUMAN_STAND_MOBILE' },
    { scenario = 'WORLD_HUMAN_STAND_MOBILE' },
    { scenario = 'WORLD_HUMAN_STAND_IMPATIENT' },
    { scenario = 'WORLD_HUMAN_AA_COFFEE' },
    { scenario = 'WORLD_HUMAN_SMOKING' },
    { walk = true }, { walk = true }, { walk = true },
    { dict = 'watch@looking_at', clip = 'base' },
    { dict = 'random@shop_tattoo', clip = '_idle_a' },
    { dict = 'amb@world_human_hang_out_street@female_arms_crossed@idle_a', clip = 'idle_a', only = 'f' },
    { dict = 'amb@world_human_hang_out_street@female_hold_arm@idle_a', clip = 'idle_a', only = 'f' },
    { dict = 'timetable@tracy@ig_8@base', clip = 'base', only = 'f' },
    { dict = 'amb@world_human_hang_out_street@male_c@idle_a', clip = 'idle_b', only = 'm' },
    { dict = 'missheist_jewelleadinout', clip = 'jh_int_outro_loop_a', only = 'm' },
    { dict = 'rcmjosh1', clip = 'idle', only = 'm' },
}
local TALK = { scenario = 'WORLD_HUMAN_HANG_OUT_STREET' }

local standing = {}     -- [stop key] = { peds }

local function probe(ax, ay, az, bx, by, bz, what)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(ax, ay, az, bx, by, bz, what or WORLD, 0, 7)
    local _, hit, at, normal = GetShapeTestResult(ray)
    return hit == true or hit == 1, at, normal
end

-- The height of the platform at every spot that has one, how many there are, and why the others fail.
local function lookAtSpots(stop)
    local floors, heights = {}, {}
    local why = { none = 0, low = 0, high = 0, slope = 0, wall = 0, uneven = 0 }
    for i, s in ipairs(stop.spots) do
        local hit, at, normal = probe(s.x, s.y, s.z + 2.2, s.x, s.y, s.z - 1.5, stop.floor and WORLD + THINGS)
        local up = hit and at.z - s.z
        if not hit then why.none = why.none + 1
        elseif up <= FLOOR[1] then why.low = why.low + 1
        elseif up >= FLOOR[2] then why.high = why.high + 1
        elseif stop.floor and math.abs(at.z - stop.floor) > 0.25 then why.uneven = why.uneven + 1
        elseif normal.z <= 0.95 then why.slope = why.slope + 1
        else
            -- nothing between the spot and the train's side
            local h = math.rad(s.w)
            local reach = s.out - 2.3
            if probe(s.x, s.y, at.z + 1.0, s.x - math.sin(h) * reach, s.y + math.cos(h) * reach, at.z + 1.0) then
                why.wall = why.wall + 1
            else
                floors[i] = at.z
                heights[#heights + 1] = up
            end
        end
    end
    table.sort(heights)
    local usual, count = heights[#heights // 2 + 1], 0
    for i, z in pairs(floors) do
        if math.abs(z - stop.spots[i].z - usual) > 0.25 then
            floors[i] = nil
            why.uneven = why.uneven + 1
        else
            count = count + 1
        end
    end
    return floors, count, why
end

-- The floor at a point close to a known height, or nil. `known`: the height of a measured platform.
local function floorAt(x, y, near, known)
    local hit, at = probe(x, y, near + 0.9, x, y, near - 1.5, known and WORLD + THINGS)
    if not hit or known and math.abs(at.z - known) > 0.25 then return nil end
    return at.z
end

-- Room for a person: no bench, bin or post there.
local AROUND = { { 0.0, 0.0 }, { 0.3, 0.0 }, { -0.3, 0.0 }, { 0.0, 0.3 }, { 0.0, -0.3 } }
local function hasRoom(x, y, floor)
    for _, o in ipairs(AROUND) do
        if probe(x + o[1], y + o[2], floor + 1.9, x + o[1], y + o[2], floor + 0.12, WORLD + THINGS) then return false end
    end
    return true
end

-- A point `along` metres down the platform and `off` metres back from the track.
local function beside(p, along, off)
    local h = math.rad(p.facing)
    return p.homeX + math.cos(h) * along + math.sin(h) * off, p.homeY + math.sin(h) * along - math.cos(h) * off
end

local function setDown(p)
    SetEntityCoordsNoOffset(p.ped, p.x, p.y, p.floor + 1.0, false, false, false)
    SetEntityHeading(p.ped, p.heading)
end

local function start(p, what)
    p.doing = what
    if what.scenario then
        TaskStartScenarioInPlace(p.ped, what.scenario, 0, true)
    elseif lib.requestAnimDict(what.dict, 2000) and DoesEntityExist(p.ped) then
        ClearPedTasks(p.ped)
        TaskPlayAnim(p.ped, what.dict, what.clip, 3.0, -3.0, -1, 1, 0.0, false, false, false)
        RemoveAnimDict(what.dict)
    end
end

local function goTo(p, x, y, floor)
    p.x, p.y, p.floor = x, y, floor
    p.walking = GetGameTimer() + 9000
    ClearPedTasks(p.ped)
    TaskGoStraightToCoord(p.ped, x, y, floor + 1.0, 1.0, 9000, p.heading, 0.2)
end

-- Somebody standing in a bench steps to the first free place next to it. Every game tries the same
-- places in the same order. No free place: that person is not there.
local STEPS = { { 1.2, 0.0 }, { -1.2, 0.0 }, { 2.4, 0.0 }, { -2.4, 0.0 }, { 0.0, 0.8 }, { 0.0, -0.8 }, { 3.6, 0.0 }, { -3.6, 0.0 } }
local function findRoom(p)
    if hasRoom(p.x, p.y, p.floor) then return true end
    for _, s in ipairs(STEPS) do
        local x, y = beside(p, s[1], s[2])
        local floor = floorAt(x, y, p.floor, p.known)
        if floor and math.abs(floor - p.floor) < 0.15 and hasRoom(x, y, floor) then
            p.homeX, p.homeY, p.x, p.y, p.floor = x, y, x, y, floor
            setDown(p)
            start(p, p.doing)
            return true
        end
    end
    return false
end

-- The next thing this person does. The turn is a count on the server's clock.
local function nextThing(p, turn)
    local roll = SharedDice(p.seed, turn)
    if p.pair then
        if p.doing ~= TALK then start(p, TALK) end
        return
    end
    if p.loose and (math.abs(p.x - p.homeX) > 0.1 or math.abs(p.y - p.homeY) > 0.1) then
        local floor = floorAt(p.homeX, p.homeY, p.floor, p.known)
        if floor then return goTo(p, p.homeX, p.homeY, floor) end
    end
    local what
    for _ = 1, 6 do
        what = DOES[roll(#DOES)]
        if what ~= p.doing and (not what.only or what.only == p.sex) then break end
        what = nil
    end
    what = what or DOES[1]
    if not what.walk then return start(p, what) end
    if p.loose then
        local x, y = beside(p, (roll(2) == 1 and 1 or -1) * roll(25, 60) / 10.0, 0.0)
        local floor = floorAt(x, y, p.floor, p.known)
        local z = p.floor + 0.6
        if floor and math.abs(floor - p.floor) < 0.15 and hasRoom(x, y, floor)
            and not probe(p.x, p.y, z, x, y, z, WORLD + THINGS) then
            return goTo(p, x, y, floor)
        end
    end
    start(p, DOES[1])
end

local function nearestPlayer(at, reach)
    local best, bestDist = nil, reach
    for _, player in ipairs(GetActivePlayers()) do
        local ped = GetPlayerPed(player)
        local dist = ped ~= 0 and #(GetEntityCoords(ped) - at) or reach
        if dist < bestDist then best, bestDist = ped, dist end
    end
    return best, bestDist
end

local function trainNear(centre)
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if GetVehicleClass(veh) == 21 and #(GetEntityCoords(veh) - centre) < 80.0 then return veh end
    end
end

-- From far off the game has only the rough ground, so a person would hang in the air or drop
-- through it: they are held still there, and set down again when the floor turns out to be
-- elsewhere. Near you they stand on their own feet.
-- People on the benches, which stand back to back. A bench is only in the game close by, so people
-- sit down once all of them are there. The benches are put in the same order in every game.
local SITS = { 'PROP_HUMAN_SEAT_BENCH', 'PROP_HUMAN_SEAT_BENCH', 'PROP_HUMAN_SEAT_BENCH_DRINK' }

local function findBenches(stop)
    local model, found = joaat(stop.bench), {}
    for _, obj in ipairs(GetGamePool('CObject')) do
        if GetEntityModel(obj) == model then
            local at = GetEntityCoords(obj)
            local near, mark = 6.0, nil
            for _, m in ipairs(stop.benches) do
                local dist = #(m - at)
                if dist < near then near, mark = dist, m end
            end
            if mark then
                -- The model faces its own back, hence the half turn. Where a place in front of this
                -- very bench was marked, that side is the front.
                local heading = GetEntityHeading(obj) + 180.0
                if near < 1.6 then
                    local h = math.rad(heading)
                    if -math.sin(h) * (mark.x - at.x) + math.cos(h) * (mark.y - at.y) < 0.0 then heading = heading + 180.0 end
                end
                found[#found + 1] = { obj = obj, at = at, heading = heading % 360.0 }
            end
        end
    end
    table.sort(found, function(a, b)
        if math.abs(a.at.x - b.at.x) > 0.05 then return a.at.x < b.at.x end
        return a.at.y < b.at.y
    end)
    return found
end

local function seatSomebody(stop, sitter, bench)
    local low, high = GetModelDimensions(GetEntityModel(bench.obj))
    local side = (sitter.place - 2) * (high.x - low.x) / 3.0
    local spot = GetOffsetFromEntityInWorldCoords(bench.obj, side, 0.0, 0.0)
    local hit, top = probe(spot.x, spot.y, bench.at.z + 0.8, spot.x, spot.y, bench.at.z + 0.1, THINGS)
    local seat = hit and top.z or stop.floor + 0.5
    local hash = lib.requestModel(sitter.model, 3000)
    if not hash or not DoesEntityExist(bench.obj) then return nil end
    local ped = CreatePed(4, hash, spot.x, spot.y, seat + 0.5, bench.heading, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(ped) then return nil end
    DressPerson(ped, SharedDice(sitter.seed, 7))
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    TaskStartScenarioAtPosition(ped, SITS[SharedDice(sitter.seed, 8)(#SITS)], spot.x, spot.y, seat, bench.heading, 0, true, true)
    return ped, seat - bench.at.z
end

local function lookAfterBenches(stop, sitters, peds, here)
    local benches, same = {}, 0
    while here() and same < 3 do
        Wait(1000)
        if #(GetEntityCoords(PlayerPedId()) - stop.benches[1]) < 60.0 then
            local before = #benches
            benches = findBenches(stop)
            same = #benches >= #stop.benches and #benches == before and same + 1 or 0
        end
    end
    if not here() then return end
    for n, b in ipairs(benches) do
        lib.print.info(('platform %s: bench %d at %.2f, %.2f faces %.0f'):format(stop.key, n, b.at.x, b.at.y, b.heading))
    end

    local used = {}
    for _, s in ipairs(sitters) do
        local n = (s.bench - 1) % #benches + 1
        for _ = 1, #benches do
            if not used[n * 10 + s.place] then break end
            n = n % #benches + 1
        end
        used[n * 10 + s.place] = true
        local ped, height = seatSomebody(stop, s, benches[n])
        if ped then
            s.ped = ped
            peds[#peds + 1] = ped
            lib.print.info(('platform %s: %s sits on bench %d, place %d, seat %.2f m high'):format(stop.key, s.model, n, s.place, height))
            if not here() then return RemovePerson(ped) end
        end
    end
    while here() do
        for _, s in ipairs(sitters) do
            if s.ped and DoesEntityExist(s.ped) then
                local who = nearestPlayer(GetEntityCoords(s.ped), 5.0)
                if who then TaskLookAtEntity(s.ped, who, 2500, 2048, 3) end
            end
        end
        Wait(1000)
    end
end

local function lookAfter(stop, people, here)
    local moved, most, benches, gone, told, tick = 0, 0.0, 0, 0, false, 0
    while here() do
        Wait(500)
        tick = tick + 1
        local me = GetEntityCoords(PlayerPedId())
        local clock = GetNetworkTimeAccurate()
        local train = tick % 4 == 0 and trainNear(stop.centre) or nil
        for i = #people, 1, -1 do
            local p = people[i]
            local ped = p.ped
            if not DoesEntityExist(ped) then
                table.remove(people, i)
            else
                local spot = vec3(p.x, p.y, p.floor + 1.0)
                local far = #(me - spot)
                if p.scared then
                    -- ran off; back to waiting once nobody is near to see it
                    if far > HELD then p.scared, p.loose = nil, true end
                elseif p.loose and IsPedFleeing(ped) then
                    p.scared = true
                elseif p.loose and far > HELD then
                    p.loose, p.walking = false, nil
                    p.x, p.y = p.homeX, p.homeY
                    SetBlockingOfNonTemporaryEvents(ped, true)
                    FreezeEntityPosition(ped, true)
                    setDown(p)
                    start(p, p.doing.scenario and p.doing or DOES[1])
                elseif not p.loose then
                    local floor = floorAt(p.x, p.y, p.floor, p.known)
                    local off = floor and math.abs(floor - p.floor) or 0.0
                    if off > 0.02 then
                        p.floor, moved, most = floor, moved + 1, math.max(most, off)
                        setDown(p)
                    elseif floor and far < LOOSE then
                        p.loose = true
                        FreezeEntityPosition(ped, false)
                        SetBlockingOfNonTemporaryEvents(ped, false)
                    end
                end

                -- benches and bins are only there to be felt close by
                if p.loose and not p.scared and not p.sure and not p.walking and far < 25.0 then
                    p.sure = true
                    local x, y = p.x, p.y
                    if not findRoom(p) then
                        gone = gone + 1
                        RemovePerson(ped)
                        table.remove(people, i)
                        goto nextPerson
                    end
                    if x ~= p.x or y ~= p.y then benches = benches + 1 end
                end

                if p.loose and not p.scared then
                    local away = #(GetEntityCoords(ped) - spot)
                    if p.walking then
                        if away < 0.45 or GetGameTimer() > p.walking then
                            p.walking = nil
                            start(p, p.pair and TALK or DOES[SharedDice(p.seed, p.turn or 0, 1)(5)])
                        end
                    elseif away > 4.0 then
                        setDown(p)      -- fell or was pushed right off the platform
                        start(p, p.doing)
                    elseif away > 0.9 then
                        goTo(p, p.x, p.y, p.floor)
                    end
                end

                if not p.scared and not p.walking then
                    local turn = (clock + p.offset) // TURN_MS
                    if p.turn ~= turn then
                        if p.turn then nextThing(p, turn) end
                        p.turn = turn
                    end
                end

                if p.loose and not p.scared and tick % 2 == 0 then
                    local who, dist = nearestPlayer(spot, 5.0)
                    if who then
                        TaskLookAtEntity(ped, who, 2500, 2048, 3)
                        if dist < 2.2 and p.greeted ~= p.turn then
                            p.greeted = p.turn
                            if SharedDice(p.seed, p.turn or 0, 2)(100) <= 35 then
                                PlayPedAmbientSpeechNative(ped, 'GENERIC_HI', 'SPEECH_PARAMS_FORCE_NORMAL')
                            end
                        end
                    elseif train then
                        TaskLookAtEntity(ped, train, 2500, 2048, 3)
                    end
                end
            end
            ::nextPerson::
        end
        if not told and #(me - stop.centre) < 25.0 then
            told = true
            lib.print.info(('platform %s: %d people, floor put right %d times (most %.2f m), %d moved off a bench, %d left out')
                :format(stop.key, #people, moved, most, benches, gone))
        end
    end
end

local function takeAway(key)
    local there = standing[key]
    if not there then return end
    standing[key] = nil
    for _, ped in ipairs(there) do RemovePerson(ped) end
    if there.models then CrowdIsHere(there.models, false) end
end

local function putThere(stop, point)
    if standing[stop.key] then return end
    local peds = {}
    standing[stop.key] = peds
    local function here() return point.inside and standing[stop.key] == peds end

    -- wait for the station to load: the same count three looks in a row
    local floors, count, why, same, looks = {}, 0, nil, 0, 0
    while here() and same < 3 do
        Wait(LOOK_MS)
        local before = count
        floors, count, why = lookAtSpots(stop)
        same = count > 0 and count == before and same + 1 or 0
        looks = looks + 1
        if looks == 30 and count == 0 then
            lib.print.info(('platform %s: nowhere to stand, %s'):format(stop.key, json.encode(why)))
        end
    end
    local crowd = (GlobalState.platformCrowd or {})[stop.key]
    if not here() or not crowd then return end
    local seed = crowd.seed

    local roll = SharedDice(seed, 0)
    local order = {}
    for i = 1, #stop.spots do order[i] = i end
    for i = #order, 2, -1 do
        local j = roll(i)
        order[i], order[j] = order[j], order[i]
    end

    -- where everybody stands, before anybody is made
    local most = PEOPLE[2]
    local want, plan = math.min(roll(PEOPLE[1], most), #crowd.people), {}
    for _, i in ipairs(order) do
        if #plan >= want then break end
        if floors[i] then
            local s = stop.spots[i]
            local own = SharedDice(seed, i)
            local p = { seed = seed + i, facing = s.w, heading = (s.w + own(-35, 35)) % 360.0,
                homeX = s.x, homeY = s.y, floor = floors[i], known = stop.floor, offset = own(0, TURN_MS - 1) }
            plan[#plan + 1] = p
            if #plan < want and own(100) <= PAIRS then
                local x, y = beside(p, 1.0, 0.0)
                local floor = floorAt(x, y, p.floor, stop.floor)
                if floor and math.abs(floor - p.floor) < 0.15 then
                    p.pair, p.heading = true, (s.w - 90.0) % 360.0
                    plan[#plan + 1] = { seed = seed + i + 1000, facing = s.w, heading = (s.w + 90.0) % 360.0,
                        homeX = x, homeY = y, floor = floor, known = stop.floor, offset = p.offset, pair = true }
                end
            end
        end
    end

    local models = {}
    for n = 1, #plan do models[n] = crowd.people[n] end

    -- who sits: the names after the ones for standing, two on a bench at most
    local sitters = {}
    if stop.benches then
        local dice = SharedDice(seed, 9)
        for n = most + 1, math.min(#crowd.people, most + dice(3, 5)) do
            sitters[#sitters + 1] = { bench = dice(100), place = dice(2) == 1 and 1 or 3, model = crowd.people[n], seed = seed + n * 31 }
            models[#models + 1] = crowd.people[n]
        end
    end
    peds.models = models
    CrowdIsHere(models, true)

    local people = {}
    for n, p in ipairs(plan) do
        if not here() then break end
        local hash = lib.requestModel(models[n], 3000)
        local ped = hash and here() and CreatePed(4, hash, p.homeX, p.homeY, p.floor + 1.0, p.heading, false, false) or 0
        if hash then SetModelAsNoLongerNeeded(hash) end
        if DoesEntityExist(ped) then
            peds[#peds + 1] = ped
            p.ped, p.x, p.y = ped, p.homeX, p.homeY
            p.sex = IsPedMale(ped) and 'm' or 'f'
            DressPerson(ped, SharedDice(p.seed, 7))
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedCombatAttributes(ped, 17, true)       -- runs, never fights
            SetPedDropsWeaponsWhenDead(ped, false)
            start(p, p.pair and TALK or DOES[SharedDice(p.seed, 8)(5)])
            Wait(300)       -- on their feet and in the right room first
            if DoesEntityExist(ped) then
                FreezeEntityPosition(ped, true)
                setDown(p)
                people[#people + 1] = p
            end
        end
    end
    if standing[stop.key] ~= peds then
        for _, ped in ipairs(peds) do RemovePerson(ped) end
        return
    end
    lib.print.info(('platform %s (%s): %s; %d of %d spots usable, the rest %s'):format(stop.key, stop.area,
        table.concat(models, ', '), count, #stop.spots, json.encode(why)))
    if #sitters > 0 then CreateThread(function() lookAfterBenches(stop, sitters, peds, here) end) end
    lookAfter(stop, people, here)
end

CreateThread(function()
    local stops = lib.callback.await('dps_trains:platforms', false)
    for _, stop in ipairs(stops or {}) do
        lib.points.new({
            coords = stop.centre,
            distance = stop.below and INSIDE or OUTSIDE,
            onEnter = function(self)
                self.inside = true
                CreateThread(function() putThere(stop, self) end)
            end,
            onExit = function(self)
                self.inside = false
                takeAway(stop.key)
            end,
        })
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for key in pairs(standing) do takeAway(key) end
end)
