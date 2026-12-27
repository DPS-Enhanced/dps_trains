-- People waiting on the station platforms (DPS Enhanced, 2026-12-27).
--
-- The server lists possible standing spots beside the track at every stop and gives each stop a
-- number for the dice (server/crowd.lua). This player's game looks which spots are really on the
-- platform, and puts the same people on the same spots as everybody else's game does. They are
-- local, and only there while you are near.

local PEOPLE   = { 3, 7 }       -- on one platform
local OUTSIDE  = 110.0          -- metres from the stop, a station in the open
local INSIDE   = 80.0           -- and one below ground
local LOOK_MS  = 700            -- between looks at the ground while the station loads
local FLOOR    = { 0.4, 1.9 }   -- metres above the rail a platform can be

local WAITING = { 'WORLD_HUMAN_STAND_IMPATIENT', 'WORLD_HUMAN_STAND_IMPATIENT', 'WORLD_HUMAN_STAND_MOBILE',
    'WORLD_HUMAN_HANG_OUT_STREET', 'WORLD_HUMAN_AA_COFFEE', 'WORLD_HUMAN_SMOKING' }

local standing = {}     -- [stop key] = { peds }

local function probe(ax, ay, az, bx, by, bz)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(ax, ay, az, bx, by, bz, 1, 0, 7)
    local _, hit, at, normal = GetShapeTestResult(ray)
    return hit == true or hit == 1, at, normal
end

-- The height of the platform at every spot that has one, and how many there are.
local function lookAtSpots(stop)
    local floors, heights = {}, {}
    for i, s in ipairs(stop.spots) do
        local hit, at, normal = probe(s.x, s.y, s.z + 2.2, s.x, s.y, s.z - 0.5)
        if hit and normal.z > 0.95 and at.z - s.z > FLOOR[1] and at.z - s.z < FLOOR[2] then
            -- nothing between the spot and the train's side
            local h = math.rad(s.w)
            local reach = s.out - 2.3
            local wall = probe(s.x, s.y, at.z + 1.0, s.x - math.sin(h) * reach, s.y + math.cos(h) * reach, at.z + 1.0)
            if not wall then
                floors[i] = at.z
                heights[#heights + 1] = at.z - s.z
            end
        end
    end
    table.sort(heights)
    -- a bench or a bin is higher than the floor around it
    local usual, count = heights[#heights // 2 + 1], 0
    for i, z in pairs(floors) do
        if math.abs(z - stop.spots[i].z - usual) > 0.25 then floors[i] = nil else count = count + 1 end
    end
    return floors, count
end

-- From far off the game has only the rough ground, so a person would hang in the air or drop
-- through it: they are held still there, and set down again when the floor turns out to be
-- elsewhere. Near you nobody is held. Someone who is bumped walks back to their own spot, so
-- everybody keeps seeing them in the same place.
local LOOSE, HELD = 45.0, 60.0      -- metres from you: let go inside the first, held beyond the second

local function lookAfter(stop, people, here)
    local moved, most, told = 0, 0.0, false
    while here() do
        Wait(1000)
        local me = GetEntityCoords(PlayerPedId())
        for _, p in ipairs(people) do
            local s, ped = stop.spots[p.spot], p.ped
            if DoesEntityExist(ped) then
                local spot = vec3(s.x, s.y, p.floor + 1.0)
                local far = #(me - spot)
                if p.loose and far > HELD then
                    p.loose, p.back = false, false
                    FreezeEntityPosition(ped, true)
                    SetEntityCoordsNoOffset(ped, spot.x, spot.y, spot.z, false, false, false)
                    SetEntityHeading(ped, p.heading)
                    TaskStartScenarioInPlace(ped, p.doing, 0, true)
                elseif not p.loose then
                    local hit, at = probe(s.x, s.y, p.floor + 0.9, s.x, s.y, p.floor - 1.5)
                    local off = hit and math.abs(at.z - p.floor) or 0.0
                    if off > 0.02 then
                        p.floor, moved, most = at.z, moved + 1, math.max(most, off)
                        SetEntityCoordsNoOffset(ped, s.x, s.y, at.z + 1.0, false, false, false)
                    elseif hit and far < LOOSE then
                        p.loose = true
                        FreezeEntityPosition(ped, false)
                    end
                else
                    local away = #(GetEntityCoords(ped) - spot)
                    if away > 3.0 then
                        -- fell or was pushed right off the platform
                        p.back = false
                        SetEntityCoordsNoOffset(ped, spot.x, spot.y, spot.z, false, false, false)
                        SetEntityHeading(ped, p.heading)
                        TaskStartScenarioInPlace(ped, p.doing, 0, true)
                    elseif p.back and (away < 0.4 or GetGameTimer() > p.back) then
                        p.back = false
                        SetEntityHeading(ped, p.heading)
                        TaskStartScenarioInPlace(ped, p.doing, 0, true)
                    elseif not p.back and away > 0.8 then
                        p.back = GetGameTimer() + 8000
                        ClearPedTasks(ped)
                        TaskGoStraightToCoord(ped, spot.x, spot.y, spot.z, 1.0, 8000, p.heading, 0.2)
                    end
                end
            end
        end
        if not told and #(me - stop.centre) < 35.0 then
            told = true
            lib.print.info(('platform %s: floor put right %d times, most %.2f m'):format(stop.key, moved, most))
        end
    end
end

local function takeAway(key)
    for _, ped in ipairs(standing[key] or {}) do
        if DoesEntityExist(ped) then DeleteEntity(ped) end
    end
    standing[key] = nil
end

local function putThere(stop, point)
    if standing[stop.key] then return end
    local peds = {}
    standing[stop.key] = peds
    local function here() return point.inside and standing[stop.key] == peds end

    -- wait for the station to load: the same count three looks in a row
    local floors, count, same = {}, 0, 0
    while here() and same < 3 do
        Wait(LOOK_MS)
        local before = count
        floors, count = lookAtSpots(stop)
        same = count > 0 and count == before and same + 1 or 0
    end
    local seed = (GlobalState.platformCrowd or {})[stop.key]
    if not here() or not seed then return end

    local roll = SharedDice(seed, 0)
    local order = {}
    for i = 1, #stop.spots do order[i] = i end
    for i = #order, 2, -1 do
        local j = roll(i)
        order[i], order[j] = order[j], order[i]
    end

    local want, met, n = roll(PEOPLE[1], PEOPLE[2]), {}, 0
    local people = {}
    for _, i in ipairs(order) do
        if n >= want or not here() then break end
        if floors[i] then
            n = n + 1
            local own = SharedDice(seed, i)
            local s = stop.spots[i]
            local hash = lib.requestModel(PickPerson(stop.area, met, own), 3000)
            local heading = (s.w + own(-35, 35)) % 360.0
            local ped = hash and here() and CreatePed(4, hash, s.x, s.y, floors[i] + 1.0, heading, false, false) or 0
            if hash then SetModelAsNoLongerNeeded(hash) end
            if DoesEntityExist(ped) then
                peds[#peds + 1] = ped
                DressPerson(ped, own)
                SetEntityInvincible(ped, true)
                SetBlockingOfNonTemporaryEvents(ped, true)
                local doing = WAITING[own(#WAITING)]
                TaskStartScenarioInPlace(ped, doing, 0, true)
                Wait(300)       -- on their feet and in the right room first
                if DoesEntityExist(ped) then
                    FreezeEntityPosition(ped, true)
                    SetEntityCoordsNoOffset(ped, s.x, s.y, floors[i] + 1.0, false, false, false)
                    people[#people + 1] = { ped = ped, spot = i, floor = floors[i], heading = heading, doing = doing }
                end
            end
        end
    end
    if standing[stop.key] ~= peds then
        for _, ped in ipairs(peds) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
        return
    end
    lib.print.info(('platform %s (%s): %d people, %d of %d spots usable'):format(stop.key, stop.area, #peds, count, #stop.spots))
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
