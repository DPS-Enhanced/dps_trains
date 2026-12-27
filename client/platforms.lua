-- People waiting on the station platforms (DPS Enhanced, 2026-12-27).
--
-- The server says who waits at each stop and gives a number for the dice (server/crowd.lua). The
-- people are local, but the dice and the server's clock are the same in every player's game, so
-- everybody sees the same people do the same things: wait, talk in pairs, walk up and down, look at
-- who comes near and at the train, and run when there is shooting. The small things people do while
-- they wait, work or sit come from dps_npc (`Live`); this file says who they are and where.

local OUTSIDE  = 110.0          -- metres from the stop, a station in the open
local INSIDE   = 80.0           -- and one below ground
local LOOK_MS  = 700            -- between looks at the ground while the station loads
local FLOOR    = { 0.4, 1.9 }   -- metres above the rail a platform can be
-- Nobody is ever seen in the air: a person is only shown standing on the floor or sitting on the seat.
local LOOSE, HELD = 55.0, 70.0  -- metres from you: shown inside the first, hidden again beyond the second
local SEAT_IN, SEAT_OUT = 45.0, 60.0    -- the same for people on seats
local TURN_MS  = 26000          -- between chances to walk a few steps
local WALKS    = 30             -- % of those chances taken
local PAIRS    = 45             -- % chance somebody stands talking with the next person

local WORLD, THINGS = 1, 16     -- what a probe can hit: the map, props

-- Who somebody is, for dps_npc: what they do while they wait follows from it.
local WORK = { s_f_y_scrubs_01 = true, s_m_m_doctor_01 = true, s_m_m_janitor = true, s_m_m_postal_01 = true, s_m_m_ups_01 = true,
    s_f_m_warehouse_01 = true, s_f_m_autoshop_01 = true, s_m_m_autoshop_02 = true, s_m_m_fieldworker_01 = true, s_m_m_gardener_01 = true,
    s_m_m_lathandy_01 = true, a_m_m_mexlabor_01 = true, a_m_m_farmer_01 = true }
local ROUGH = { s_m_y_dealer_01 = true, u_m_y_tattoo_01 = true, a_m_y_mexthug_01 = true, a_m_m_og_boss_01 = true }
local function roleOf(model, time, seed)
    local roll = SharedDice(seed, 21)(100)
    if ROUGH[model] or model:find('^g_') then return 'hustler' end
    if model:find('tourist') then return 'tourist' end
    if (time == 'evening' or time == 'late') and roll <= 60 or WORK[model] and roll <= 50 then return 'tired' end
    if model:find('busi') or model:find('prolhost') or model:find('femaleagent') or roll <= (time == 'rush' and 60 or 25) then return 'commuter' end
    return 'waiting'
end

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
local function hasRoom(x, y, floor, benches)
    for _, b in ipairs(benches or {}) do
        local h, dx, dy = math.rad(b.w), x - b.x, y - b.y
        if math.abs(dx * math.cos(h) + dy * math.sin(h)) < 1.5 and math.abs(dy * math.cos(h) - dx * math.sin(h)) < 0.9 then return false end
    end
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

local function start(p)
    exports.dps_npc:Live(p.ped, p.who)
end

local function goTo(p, x, y, floor)
    p.x, p.y, p.floor = x, y, floor
    p.walking = GetGameTimer() + 9000
    exports.dps_npc:Rest(p.ped)
    ClearPedTasks(p.ped)
    TaskGoStraightToCoord(p.ped, x, y, floor + 1.0, 1.0, 9000, p.heading, 0.2)
end

-- Somebody standing in a bench steps to the first free place next to it. Every game tries the same
-- places in the same order. No free place: that person is not there.
local STEPS = { { 1.2, 0.0 }, { -1.2, 0.0 }, { 2.4, 0.0 }, { -2.4, 0.0 }, { 0.0, 0.8 }, { 0.0, -0.8 }, { 3.6, 0.0 }, { -3.6, 0.0 } }
local function findRoom(p)
    if hasRoom(p.x, p.y, p.floor, p.benches) then return true end
    for _, s in ipairs(STEPS) do
        local x, y = beside(p, s[1], s[2])
        local floor = floorAt(x, y, p.floor, p.known)
        if floor and math.abs(floor - p.floor) < 0.15 and hasRoom(x, y, floor, p.benches) then
            p.homeX, p.homeY, p.x, p.y, p.floor = x, y, x, y, floor
            setDown(p)
            return true
        end
    end
    return false
end

-- Puts a hidden person on the floor under them, on their own feet. lookAfter shows them once they stand.
local function land(p, floor)
    p.floor, p.landing, p.started, p.loose = floor, GetGameTimer(), false, true
    FreezeEntityPosition(p.ped, false)
    setDown(p)
end

-- Out of sight and held still: far off the game has only the rough ground, and there they would
-- hang in the air or drop through it.
local function hide(p)
    p.loose, p.landing, p.walking, p.scared = false, nil, nil, nil
    p.x, p.y = p.homeX, p.homeY
    SetEntityVisible(p.ped, false, false)
    exports.dps_npc:Rest(p.ped)
    ClearPedTasksImmediately(p.ped)
    SetBlockingOfNonTemporaryEvents(p.ped, true)
    FreezeEntityPosition(p.ped, true)
    setDown(p)
end

-- Now and then somebody walks a few steps, and back the next time. The turn is a count on the
-- server's clock. Two people who talk stay where they are.
local function nextThing(p, turn)
    if p.pair or not p.loose then return end
    local roll = SharedDice(p.seed, turn)
    if math.abs(p.x - p.homeX) > 0.1 or math.abs(p.y - p.homeY) > 0.1 then
        local floor = floorAt(p.homeX, p.homeY, p.floor, p.known)
        if floor then return goTo(p, p.homeX, p.homeY, floor) end
    end
    if roll(100) > WALKS then return end
    local x, y = beside(p, (roll(2) == 1 and 1 or -1) * roll(25, 60) / 10.0, 0.0)
    local floor = floorAt(x, y, p.floor, p.known)
    local z = p.floor + 0.6
    if floor and math.abs(floor - p.floor) < 0.15 and hasRoom(x, y, floor, p.benches)
        and not probe(p.x, p.y, z, x, y, z, WORLD + THINGS) then
        goTo(p, x, y, floor)
    end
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

-- People on the benches. They sit the way players do on the train (client/bulletseats.lua): the
-- game's own chair animation, the body put on the seat. A bench is only in the game close by, so
-- each person sits down once theirs is there.
local SIT_BACK = 0.09       -- metres the animation sits further forward than the seat

-- Somebody held still inside a building is only drawn once the game knows which room they are in.
local function inRoom(ped, room)
    if not room then return end
    local at = GetEntityCoords(ped)
    local building = GetInteriorAtCoords(at.x, at.y, at.z)
    if building == 0 or not IsInteriorReady(building) then return end
    local key = joaat(room)
    local named, number = pcall(GetInteriorRoomIndexByHash, building, key)
    if not named or number == -1 then
        local me = PlayerPedId()
        if GetInteriorFromEntity(me) ~= building then return end
        key = GetRoomKeyFromEntity(me)      -- no such name in this building: the room you are in
    end
    if GetRoomKeyFromEntity(ped) ~= key then ForceRoomForEntity(ped, building, key) end
end

-- Somebody made for a place that is held still. `room`: the room they are in, inside a building.
local function makeHeld(s, x, y, z, w, room)
    local hash = lib.requestModel(s.model, 3000)
    if not hash then return nil end
    local ped = CreatePed(4, hash, x, y, z, w, false, false)
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(ped) then return nil end
    DressPerson(ped, SharedDice(s.seed, 7))
    SetEntityVisible(ped, false, false)     -- until they sit or stand as they should
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityCollision(ped, false, false)
    FreezeEntityPosition(ped, true)         -- held on the seat; the body itself moves
    SetEntityCoordsNoOffset(ped, x, y, z, false, false, false)
    SetEntityHeading(ped, w)
    s.room = room
    inRoom(ped, room)
    return ped
end

local function sitHere(s, x, y, seat, w, room)
    s.role = s.role or 'seated'
    return makeHeld(s, x, y, seat, w, room)
end

local function seatSomebody(stop, s)
    local bench = stop.benches[s.bench]
    local obj = GetClosestObjectOfType(bench.x, bench.y, bench.z, 0.6, joaat(stop.bench), false, false, false)
    if obj == 0 then return nil end
    local low, high = GetModelDimensions(GetEntityModel(obj))
    local side, h = (s.place - 2) * (high.x - low.x) / 3.0, math.rad(bench.w)
    local x = bench.x + math.cos(h) * side + math.sin(h) * SIT_BACK
    local y = bench.y + math.sin(h) * side - math.cos(h) * SIT_BACK
    local base = GetEntityCoords(obj).z
    local hit, top = probe(x, y, base + 0.8, x, y, base + 0.1, THINGS)
    local seat = hit and top.z - base < 0.6 and top.z or base + 0.44
    local ped = sitHere(s, x, y, seat, bench.w)
    if ped then
        lib.print.info(('platform %s: %s sits on bench %d, place %d, seat %.2f m above the floor'):format(stop.key, s.model, s.bench, s.place, seat - bench.z))
    end
    return ped
end

-- The seat of a chair, felt from its front edge back to the backrest: how far ahead of the middle
-- the hips go, and the height. nil when nothing there can be felt.
local function feelSeat(x, y, floor, ahead, from, to)
    local front, back, z
    for step = 0, math.floor((from - to) / 0.05) do
        local d = from - step * 0.05
        local px, py = x + ahead.x * d, y + ahead.y * d
        local hit, at = probe(px, py, floor + 1.6, px, py, floor + 0.15, WORLD + THINGS)
        local up = hit and at.z - floor or 0.0
        if up > 0.3 and up < 0.62 then
            front, back, z = front or d, d, at.z
        elseif front then
            break
        end
    end
    if front then return math.max(back + 0.2, front - 0.45), z end
end

-- On a chair (places 1 to 3) or the round bench (places 1 to 8, all round it, facing out).
local function seatInside(stop, s)
    local hall, at = stop.hall, s.chair
    local building = GetInteriorAtCoords(at.x, at.y, at.z + 1.0)
    if building == 0 or not IsInteriorReady(building) then return nil end
    local w = s.round and (at.w + s.place * 45.0) % 360.0 or at.w
    local h, side = math.rad(w), s.round and 0.0 or (s.place - 2) * 0.62
    local ahead = vec2(-math.sin(h), math.cos(h))
    local x, y = at.x + math.cos(h) * side, at.y + math.sin(h) * side
    local out, seat = feelSeat(x, y, at.z, ahead, s.round and 1.5 or 0.7, s.round and 0.3 or -0.4)
    local felt = out ~= nil
    -- the chairs load after the walls: wait for them, unless you are right there and they can not be felt
    if not felt and #(GetEntityCoords(PlayerPedId()) - at.xyz) > 12.0 then return nil end
    out, seat = out or (s.round and 0.95 or 0.05), seat or at.z + 0.45
    local ped = sitHere(s, x + ahead.x * (out - SIT_BACK), y + ahead.y * (out - SIT_BACK), seat, w, hall.room)
    if ped then
        lib.print.info(('platform %s: %s sits inside at %.2f, %.2f, place %d, seat %.2f m above the floor, hips %.2f m out, felt %s'):format(
            stop.key, s.model, at.x, at.y, s.place, seat - at.z, out, tostring(felt)))
    end
    return ped
end

-- Staff: on their feet at the first of their places with room to stand. `where`: their room, nil outside.
local function staffInside(stop, s)
    for n, at in ipairs(s.places) do
        local building = s.where and GetInteriorAtCoords(at.x, at.y, at.z + 1.0)
        if building and (building == 0 or not IsInteriorReady(building)) or not floorAt(at.x, at.y, at.z, at.z) then return nil end
        if hasRoom(at.x, at.y, at.z) or n == #s.places then
            local ped = makeHeld(s, at.x, at.y, at.z + 1.0, at.w, s.where)
            if ped then
                lib.print.info(('platform %s: %s works at place %d, %.2f, %.2f'):format(stop.key, s.model, n, at.x, at.y))
            end
            return ped
        end
    end
end

local function lookAfterSeats(stop, sitters, peds, here)
    while here() do
        local me = GetEntityCoords(PlayerPedId())
        for _, s in ipairs(sitters) do
            if not s.ped then
                if #(me - s.near) < SEAT_IN then
                    s.ped = s.make(stop, s)
                    if s.ped then
                        peds[#peds + 1] = s.ped
                        if not here() then return RemovePerson(s.ped) end
                    end
                end
            elseif DoesEntityExist(s.ped) then
                local far = #(me - s.near)
                inRoom(s.ped, s.room)
                if s.shown and far > SEAT_OUT then
                    s.shown, s.living = false, false
                    SetEntityVisible(s.ped, false, false)
                    exports.dps_npc:Rest(s.ped)
                elseif not s.shown and far < SEAT_IN then
                    if not s.living then
                        s.living = exports.dps_npc:Live(s.ped, { role = s.role, seed = s.talk and s.talk.seed or s.seed, side = s.talk and s.talk.side })
                    elseif exports.dps_npc:IsLiving(s.ped) then
                        s.shown = true
                        ShowPerson(s.ped)
                        if s.room or s.role ~= 'seated' then
                            lib.print.info(('platform %s: %s in view, room %d, you in room %d'):format(stop.key, s.model, GetRoomKeyFromEntity(s.ped), GetRoomKeyFromEntity(PlayerPedId())))
                        end
                    end
                end
                local who = nearestPlayer(GetEntityCoords(s.ped), 5.0)
                if who then TaskLookAtEntity(s.ped, who, 2500, 2048, 3) end
            end
        end
        Wait(1000)
    end
end

local function lookAfter(stop, people, here)
    local moved, most, benches, gone, again, told, tick = 0, 0.0, 0, 0, 0, false, 0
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
                if p.landing then
                    local low = GetEntityCoords(ped).z - p.floor
                    if low > 0.85 and low < 1.12 and not IsEntityInAir(ped) then
                        -- standing: they may be seen as soon as they are at ease
                        if not p.started then
                            p.started = true
                            start(p)
                        elseif exports.dps_npc:IsLiving(ped) then
                            p.landing, p.turn = nil, (clock + p.offset) // TURN_MS
                            SetBlockingOfNonTemporaryEvents(ped, false)
                            ShowPerson(ped)
                        end
                    end
                    if p.landing then
                        if GetGameTimer() - p.landing > 5000 then again = again + 1 hide(p) end
                        goto nextPerson
                    end
                elseif p.scared then
                    -- ran off; back to waiting once nobody is near to see it
                    if far > HELD then hide(p) end
                elseif p.loose and IsPedFleeing(ped) then
                    p.scared = true
                    exports.dps_npc:Rest(ped)
                elseif p.loose and far > HELD then
                    hide(p)
                elseif not p.loose then
                    local floor = far < LOOSE and floorAt(p.x, p.y, p.floor, p.known)
                    if floor then
                        local off = math.abs(floor - p.floor)
                        if off > 0.02 then moved, most = moved + 1, math.max(most, off) end
                        land(p, floor)
                    end
                    goto nextPerson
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
                            start(p)
                        end
                    elseif away > 4.0 then
                        setDown(p)      -- fell or was pushed right off the platform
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
            lib.print.info(('platform %s: %d people, floor put right %d times (most %.2f m), %d moved off a bench, %d left out, %d did not land at once')
                :format(stop.key, #people, moved, most, benches, gone, again))
        end
    end
end

local function takeAway(key)
    local there = standing[key]
    if not there then return end
    standing[key] = nil
    for _, ped in ipairs(there) do RemovePerson(ped) end
    if there.models then CrowdIsHere(there.models, false) end
    StationIsOurs(key)
end

local function putThere(stop, point)
    if standing[stop.key] then return end
    local peds = {}
    standing[stop.key] = peds
    StationIsOurs(stop.key, stop)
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
    local crowd = GlobalState['platformCrowd:' .. stop.key]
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
    local most = crowd.stand
    local want, plan = math.min(most, #crowd.people), {}
    for _, i in ipairs(order) do
        if #plan >= want then break end
        if floors[i] then
            local s = stop.spots[i]
            local own = SharedDice(seed, i)
            local p = { seed = seed + i, facing = s.w, heading = (s.w + own(-35, 35)) % 360.0,
                homeX = s.x, homeY = s.y, floor = floors[i], known = stop.floor, benches = stop.benches, offset = own(0, TURN_MS - 1) }
            plan[#plan + 1] = p
            if #plan < want and own(100) <= PAIRS then
                local x, y = beside(p, 1.0, 0.0)
                local floor = floorAt(x, y, p.floor, stop.floor)
                if floor and math.abs(floor - p.floor) < 0.15 then
                    p.pair, p.heading = 1, (s.w - 90.0) % 360.0
                    plan[#plan + 1] = { seed = seed + i + 1000, facing = s.w, heading = (s.w + 90.0) % 360.0,
                        homeX = x, homeY = y, floor = floor, known = stop.floor, benches = stop.benches, offset = p.offset, pair = 2 }
                end
            end
        end
    end

    local models = {}
    for n = 1, #plan do models[n] = crowd.people[n] end

    -- who sits: the names after the ones for standing, two on a bench at most
    local sitters = {}
    if stop.benches then
        local dice, used = SharedDice(seed, 9), {}
        for n = most + 1, math.min(#crowd.people, most + crowd.bench) do
            local bench, place = dice(#stop.benches), dice(2) == 1 and 1 or 3
            for _ = 1, #stop.benches do
                if not used[bench * 10 + place] then break end
                bench = bench % #stop.benches + 1
            end
            used[bench * 10 + place] = true
            sitters[#sitters + 1] = { make = seatSomebody, near = stop.benches[bench].xyz, bench = bench, place = place, model = crowd.people[n], seed = seed + n * 31 }
            models[#models + 1] = crowd.people[n]
        end
    end
    -- and inside the station: the names after those, one on the round bench, the rest on the chairs
    if stop.hall then
        local hall, dice, used = stop.hall, SharedDice(seed, 10), {}
        local first = most + crowd.bench
        local last = math.min(#crowd.people, first + crowd.hall)
        if hall.homes then
            -- half of them walk about, the rest sit
            local walk = {}
            for n = first + 1, math.min(last, first + math.min(#hall.homes, (crowd.hall + 1) // 2)) do
                walk[#walk + 1] = crowd.people[n]
                models[#models + 1] = crowd.people[n]
            end
            first = first + #walk
            for _, w in ipairs(hall.walkers) do models[#models + 1] = w.model end
            local walkers = WalkersFor(stop, walk, seed, function(model, s) return roleOf(model, crowd.time, s) end)
            CreateThread(function() WalkAbout(stop, walkers, peds, here) end)
        end
        if hall.groups then
            -- more than half of the rest stand, together or alone; they are the last names
            local stand, order = ((last - first) * 3 + 4) // 5, {}
            for i = 1, #hall.groups do order[i] = i end
            for i = #order, 2, -1 do
                local j = dice(i)
                order[i], order[j] = order[j], order[i]
            end
            for _, i in ipairs(order) do
                local group = hall.groups[i]
                if #group <= stand then
                    for n, at in ipairs(group) do
                        local model, own = crowd.people[last], seed + 500 + i * 10 + n
                        sitters[#sitters + 1] = { make = staffInside, near = at.xyz, places = { at }, where = hall.room, model = model, seed = own,
                            role = #group > 1 and (n < 3 and 'talker' or 'waiting') or roleOf(model, crowd.time, own),
                            talk = #group > 1 and n < 3 and { seed = seed + 500 + i * 10, side = n } or nil }
                        models[#models + 1] = model
                        last, stand = last - 1, stand - 1
                    end
                end
            end
        end
        for n = first + 1, last do
            local round = hall.rounds and n == first + 1
            local all = round and hall.rounds or hall.chairs
            local chair, place = dice(#all), round and dice(8) or dice(2) == 1 and 1 or 3
            for _ = 1, #all do
                if round or not used[chair * 10 + place] then break end
                chair = chair % #all + 1
            end
            if not round then used[chair * 10 + place] = true end
            sitters[#sitters + 1] = { make = seatInside, near = all[chair].xyz, chair = all[chair], round = round, place = place,
                model = crowd.people[n], seed = seed + n * 31 }
            models[#models + 1] = crowd.people[n]
        end
        if hall.clerk then
            sitters[#sitters + 1] = { make = staffInside, near = hall.windows[1].xyz, places = hall.windows, where = hall.clerkRoom,
                role = 'clerk', model = hall.clerk, seed = seed + 7 }
            models[#models + 1] = hall.clerk
        end
        if hall.info then
            sitters[#sitters + 1] = { make = seatInside, near = hall.info.chair.xyz, chair = hall.info.chair, place = 2,
                role = 'info', model = hall.info.model, seed = seed + 6 }
            models[#models + 1] = hall.info.model
        end
        for n, guard in ipairs(hall.guards or {}) do
            sitters[#sitters + 1] = { make = staffInside, near = guard.at.xyz, places = { guard.at }, where = not guard.outside and hall.room or nil,
                role = 'guard', model = guard.model, seed = seed + 7 + n }
            models[#models + 1] = guard.model
        end
    end
    peds.models = models
    CrowdIsHere(models, true)

    local people = {}
    for n, p in ipairs(plan) do
        if not here() then break end
        local hash = lib.requestModel(models[n], 3000)
        local ped = hash and here() and CreatePed(4, hash, p.homeX, p.homeY, p.floor, p.heading, false, false) or 0
        if hash then SetModelAsNoLongerNeeded(hash) end
        if DoesEntityExist(ped) then
            peds[#peds + 1] = ped
            SetEntityVisible(ped, false, false)
            FreezeEntityPosition(ped, true)
            p.ped, p.x, p.y = ped, p.homeX, p.homeY
            -- the two of a pair share one seed, so that one listens while the other speaks
            p.who = p.pair and { role = 'talker', seed = p.pair == 2 and p.seed - 1000 or p.seed, side = p.pair }
                or { role = roleOf(models[n], crowd.time, p.seed), seed = p.seed }
            setDown(p)
            DressPerson(ped, SharedDice(p.seed, 7))
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetPedCombatAttributes(ped, 17, true)       -- runs, never fights
            SetPedDropsWeaponsWhenDead(ped, false)
            JustWaiting(ped)
            people[#people + 1] = p
        end
    end
    if standing[stop.key] ~= peds then
        for _, ped in ipairs(peds) do RemovePerson(ped) end
        return
    end
    lib.print.info(('platform %s: %s crowd, clock here %02d:%02d'):format(stop.key, crowd.time, GetClockHours(), GetClockMinutes()))
    lib.print.info(('platform %s (%s): %s; %d of %d spots usable, the rest %s'):format(stop.key, stop.area,
        table.concat(models, ', '), count, #stop.spots, json.encode(why)))
    if #sitters > 0 then CreateThread(function() lookAfterSeats(stop, sitters, peds, here) end) end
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
