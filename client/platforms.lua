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
    for _, i in ipairs(order) do
        if n >= want or not here() then break end
        if floors[i] then
            n = n + 1
            local own = SharedDice(seed, i)
            local s = stop.spots[i]
            local hash = lib.requestModel(PickPerson(stop.area, met, own), 3000)
            local ped = hash and here() and CreatePed(4, hash, s.x, s.y, floors[i] + 1.0, (s.w + own(-35, 35)) % 360.0, false, false) or 0
            if hash then SetModelAsNoLongerNeeded(hash) end
            if DoesEntityExist(ped) then
                peds[#peds + 1] = ped
                DressPerson(ped, own)
                SetEntityInvincible(ped, true)
                SetBlockingOfNonTemporaryEvents(ped, true)
                TaskStartScenarioInPlace(ped, WAITING[own(#WAITING)], 0, true)
                Wait(300)       -- on their feet and in the right room first
                if DoesEntityExist(ped) then FreezeEntityPosition(ped, true) end
            end
        end
    end
    if standing[stop.key] ~= peds then
        for _, ped in ipairs(peds) do if DoesEntityExist(ped) then DeleteEntity(ped) end end
        return
    end
    lib.print.info(('platform %s (%s): %d people, %d of %d spots usable'):format(stop.key, stop.area, #peds, count, #stop.spots))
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
