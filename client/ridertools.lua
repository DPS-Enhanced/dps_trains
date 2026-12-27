-- Rider tools, folded in from dps-traintools 1.1.0 (DPS, 2026-12-06).
--
-- At a station, next to a train:   [E] Board Train
-- Riding, train stopped:           [E] Disembark
-- Riding, train moving:            [E] Disembark at next stop (you step off when it halts)
-- Plus local NPC riders in the metro and the odd stowaway on freight, and /traindoors.
--
-- Changes from dps-traintools: the game's own train models (metrotrain, the freight set)
-- instead of the BigDaddy stock; stations come from shared/stations.lua; metro seats come
-- from configs/metro.lua seatOffsets; /seatmark uses the train script's own server event;
-- /blippreview left out (not a train tool).

local config = require "config"

local seated = nil   -- { carriage = ent } while attach-seated
local promptShown = nil
local stopRequested = false

local SIT_DICT, SIT_ANIM = 'anim@amb@business@bgen@bgen_no_work@', 'sit_phone_phoneputdown_idle_nowork'

local PROMPT_STYLE = { backgroundColor = '#1b2340', color = '#f4f1ea', borderLeft = '3px solid #ff7a45' }

local function isTrain(veh)
    return GetVehicleClass(veh) == 21
end

-- Never offered [E] Board Train: an engine that carries no passengers, and the bullet train, which
-- you walk on and off (client/bulletseats.lua).
local NO_BOARDING = { [`streak42`] = true, [`prompt_bt_head`] = true, [`prompt_bt_bistro`] = true,
    [`prompt_bt_pass`] = true, [`prompt_bt_tail`] = true }

local function nearestCarriage(maxDist, boarding)
    local pos = GetEntityCoords(PlayerPedId())
    local best, bestDist = nil, maxDist
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if isTrain(veh) and not (boarding and NO_BOARDING[GetEntityModel(veh)]) then
            local d = #(GetEntityCoords(veh) - pos)
            if d < bestDist then best, bestDist = veh, d end
        end
    end
    return best
end

local function randomSide(roll) return roll(0, 1) == 0 and 1 or -1 end


-- Where to put a rider on each of the game's own cars. Tune any of these by standing on
-- the spot and running /seatmark, which prints the model and the offset.
local FREIGHT_SEATS = {
    freightcar   = { z = 2.95, spread = 3.5, lateral = 0.9 },  -- boxcar roof
    freightcont1 = { z = 2.85, spread = 3.5, lateral = 0.9 },  -- on the container
    freightcont2 = { z = 2.85, spread = 3.5, lateral = 0.9 },  -- on the container
    freightgrain = { z = 1.75, spread = 2.5, lateral = 0.6 },  -- hopper well
    tankercar    = { z = 2.55, spread = 3.5, lateral = 0.5 },  -- on the tank
}

-- The seats of a passenger coach (configs/metro.lua coachSeats, or the bullet train's own from
-- client/bullet.lua), or nil for any other car.
local function coachSeatsFor(carriage)
    local model = GetEntityArchetypeName(carriage) or ''
    local bullet = BulletCoaches[GetEntityModel(carriage)]
    return bullet and bullet.seats or config.metro.coachSeats[model]
end

local function sitDown(ped, carriage, off)
    local bullet = BulletCoaches[GetEntityModel(carriage)]
    local dict, clip = bullet and bullet.dict or SIT_DICT, bullet and bullet.clip or SIT_ANIM
    lib.requestAnimDict(dict, 3000)     -- first, so nobody is seen standing in a seat
    if not DoesEntityExist(ped) or not DoesEntityExist(carriage) then return end
    AttachEntityToEntity(ped, carriage, 0, off.x, off.y, off.z, 0.0, 0.0, off.h or 90.0, false, true, false, true, 2, true)
    TaskPlayAnim(ped, dict, clip, 8.0, 8.0, -1, 1, 1.0, false, false, false)
end

local takenSeats = {}   -- [coach] = { [seat number] = true or the ped }, the seats local NPC riders sit in

-- An NPC rider is only in this player's game, so it may sit where another player wants to.
function NpcInSeat(carriage, n)
    return takenSeats[carriage] ~= nil and takenSeats[carriage][n] ~= nil
end

function ClearNpcSeat(carriage, n)
    local taken = takenSeats[carriage]
    local ped = taken and taken[n]
    if not ped then return end
    taken[n] = nil
    if ped ~= true then RemovePerson(ped) end
end

-- taken: seat numbers already used in this coach, so two riders never share one.
-- Returns the spot and, in a coach, the seat number. roll: SharedDice for an NPC rider.
local function seatOffsetFor(carriage, taken, roll)
    roll = roll or math.random
    local coach = coachSeatsFor(carriage)
    if coach then
        local n = roll(#coach)
        local used = taken or takenSeats[carriage] or {}
        for _ = 1, #coach do
            if not used[n] then break end
            n = n % #coach + 1
        end
        -- the window seat of a pair fills first
        local bullet = BulletCoaches[GetEntityModel(carriage)]
        local window = bullet and bullet.window[n]
        if window and not used[window] then n = window end
        if taken then taken[n] = true end
        local s = coach[n]
        return { x = s.x, y = s.y, z = s.z, h = s.w }, n
    end
    local model = GetEntityArchetypeName(carriage) or ''
    if model == 'metrotrain' then
        local seats = config.metro and config.metro.seatOffsets
        if seats and #seats > 0 then
            local s = seats[roll(#seats)]
            return { x = s.x, y = s.y, z = s.z, h = s.w }
        end
        return { x = 0.9 * randomSide(roll), y = roll(-60, 60) / 10.0, z = 1.0, h = 90.0 }
    elseif model == 'freight' then
        -- engine cab: high floor, near the rear of the cab
        return { x = 0.55 * randomSide(roll), y = 5.5, z = 1.35, h = 90.0 }
    end
    local fs = FREIGHT_SEATS[model]
    if fs then
        return { x = fs.lateral * randomSide(roll), y = roll(math.floor(-fs.spread * 10), math.floor(fs.spread * 10)) / 10.0, z = fs.z, h = 90.0 }
    end
    return { x = 0.9 * randomSide(roll), y = roll(-60, 60) / 10.0, z = 0.6, h = 90.0 }
end

local function doBoard()
    local ped = PlayerPedId()
    if seated then return end
    local carriage = nearestCarriage(8.0, true)
    if not carriage then return end
    -- Being AT A STATION is the condition, not the train standing still, so you can still
    -- catch one that is just pulling out.
    -- A coach has no game seats, only the spots in coachSeats.
    local seats = coachSeatsFor(carriage) and 0 or GetVehicleModelNumberOfSeats(GetEntityModel(carriage))
    for seat = 0, seats - 2 do
        if IsVehicleSeatFree(carriage, seat) then
            TaskWarpPedIntoVehicle(ped, carriage, seat)
            return
        end
    end
    local off = seatOffsetFor(carriage)
    sitDown(ped, carriage, off)
    seated = { carriage = carriage }
end

-- The closest station point (shared/stations.lua), or nil if none within 80 m.
local function nearestStation(pos)
    local best, bestDist = nil, 80.0
    for i = 1, #Stations do
        local d = #(pos - Stations[i].coords)
        if d < bestDist then best, bestDist = Stations[i].coords, d end
    end
    return best
end

-- Where to step off a car: of its two sides, the one nearer the closest station, so you land
-- on the platform (Damon 2026-12-06: it let him out on the wrong side). nil if no station near.
local function platformSide(c)
    local station = nearestStation(GetEntityCoords(c))
    if not station then return nil end
    local right = GetOffsetFromEntityInWorldCoords(c, 2.5, 0.0, 0.5)
    local left = GetOffsetFromEntityInWorldCoords(c, -2.5, 0.0, 0.5)
    return #(left - station) < #(right - station) and left or right
end

local function doDisembark()
    local ped = PlayerPedId()
    if seated then
        DetachEntity(ped, true, true)
        ClearPedTasks(ped)
        local c = seated.carriage
        seated = nil
        if DoesEntityExist(c) then
            local pos = platformSide(c) or GetOffsetFromEntityInWorldCoords(c, 2.5, 0.0, 0.5)
            SetEntityCoords(ped, pos.x, pos.y, pos.z, false, false, false, false)
        end
    elseif IsPedInAnyVehicle(ped, false) then
        local veh = GetVehiclePedIsIn(ped, false)
        -- In a real seat the game picks its own door; at a station put you on the platform instead.
        local pos = isTrain(veh) and platformSide(veh)
        if pos then
            SetEntityCoords(ped, pos.x, pos.y, pos.z, false, false, false, false)
        else
            TaskLeaveVehicle(ped, veh, 0)
        end
    end
end

-- Boarding is only offered at a platform: within 60 m of a station in shared/stations.lua.
local function atStation(pos)
    for i = 1, #Stations do
        if #(pos - Stations[i].coords) < 60.0 then return true end
    end
    return false
end

local function ridingCarriage()
    if seated then return seated.carriage end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        local veh = GetVehiclePedIsIn(ped, false)
        if isTrain(veh) then return veh end
    end
    return nil
end

local PROMPTS = {
    board    = { '[E] Board Train', 'train' },
    off_now  = { '[E] Disembark', 'person-walking-arrow-right' },
    off_next = { '[E] Disembark at next stop', 'person-walking-arrow-right' },
    queued   = { 'Disembarking at next stop...', 'clock' },
}

CreateThread(function()
    while true do
        local want = nil
        local carriage = ridingCarriage()
        if carriage then
            if GetEntitySpeed(carriage) < 1.5 then
                if stopRequested then
                    stopRequested = false
                    doDisembark()
                else
                    want = 'off_now'
                end
            elseif stopRequested then
                want = 'queued'
            else
                want = 'off_next'
            end
        else
            stopRequested = false
            local ped = PlayerPedId()
            if not IsPedInAnyVehicle(ped, false) and nearestCarriage(5.5, true) and atStation(GetEntityCoords(ped)) then
                want = 'board'
            end
        end

        if want ~= promptShown then
            local p = want and PROMPTS[want]
            if p then
                lib.showTextUI(p[1], { style = PROMPT_STYLE, iconColor = '#ff7a45', position = 'right-center', icon = p[2] })
            else
                lib.hideTextUI()
            end
            promptShown = want
        end

        if want then
            Wait(0)
            -- The game's own enter/exit share the E key; on a metro door it climbs onto the
            -- roof instead of boarding (Damon, 2026-09-22). Held off while the prompt is up.
            DisableControlAction(0, 23, true)
            DisableControlAction(0, 75, true)
            if IsControlJustPressed(0, 38) then  -- E
                if want == 'board' then
                    doBoard()
                elseif want == 'off_now' then
                    doDisembark()
                elseif want == 'off_next' then
                    stopRequested = true
                elseif want == 'queued' then
                    stopRequested = false  -- changed your mind
                end
            end
        else
            Wait(600)
        end
    end
end)

-- DPS transit commands follow /board<vehicle> (planes: /boardplane in dps-airlines).
RegisterCommand('boardtrain', doBoard, false)
RegisterCommand('disembark', doDisembark, false)

RegisterCommand('seatmark', function()
    local ped = PlayerPedId()
    local pos = GetEntityCoords(ped)
    local carriage = nearestCarriage(30.0)
    if not carriage then print('[seatmark] no carriage in 30m') return end
    local off = GetOffsetFromEntityGivenWorldCoords(carriage, pos.x, pos.y, pos.z)
    local relHeading = (GetEntityHeading(ped) - GetEntityHeading(carriage)) % 360.0
    local model = GetEntityArchetypeName(carriage) or 'unknown'
    TriggerServerEvent('dps-trains:seatmark',
        ('model=%s vec4(%.4f, %.4f, %.4f, %.4f)'):format(model, off.x, off.y, off.z, relHeading))
    print(('[seatmark] logged %s %.2f %.2f %.2f'):format(model, off.x, off.y, off.z))
end, false)

-- ============================================
-- NPC RIDERS: local (not networked) civilians in metro cars, the odd stowaway on freight.
-- Pure atmosphere at no network cost; each client dresses the trains it can see.
-- ============================================
local RIDERS = {
    minPerCar = 2,
    maxPerCar = 4,
    stowawayChance = 10,      -- % chance a freight train carries one
}
local dressedTrains = {}   -- [engine] = { peds = {...}, members = {...} }
local carriageOwner = {}   -- [carriage] = engine, so a train is dressed once

local function spawnRider(carriage, off, roll, model)
    if not model then return nil end
    local hash = lib.requestModel(model, 3000)
    if not hash then return nil end
    local pos = GetEntityCoords(carriage)
    local ped = CreatePed(4, hash, pos.x, pos.y, pos.z + 1.0, 0.0, false, false)  -- local ped
    SetModelAsNoLongerNeeded(hash)
    if not DoesEntityExist(ped) then return nil end
    SetEntityVisible(ped, false, false)
    FreezeEntityPosition(ped, true)
    DressPerson(ped, roll)
    JustWaiting(ped)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    FreezeEntityPosition(ped, false)
    sitDown(ped, carriage, off)
    SetTimeout(250, function() if DoesEntityExist(ped) then ShowPerson(ped) end end)
    return ped
end

local function dressTrain(engine)
    local from = Entity(engine).state.trainCrowd
    if not from then return end     -- not told yet who rides; tried again in five seconds
    local entry = { peds = {}, members = { engine }, riders = {}, models = from.people }
    CrowdIsHere(entry.models, true)
    dressedTrains[engine] = entry
    carriageOwner[engine] = engine
    local cars = { engine }
    for i = 1, 12 do
        local c = GetTrainCarriage(engine, i)
        if not c or c == 0 or not DoesEntityExist(c) then break end
        cars[#cars + 1] = c
        entry.members[#entry.members + 1] = c
        carriageOwner[c] = engine
    end
    -- The number from the server (server/crowd.lua) is the same in every player's game. Each car and
    -- each rider has dice of its own, so one that fails to load here does not change the others.
    local train = from.seed
    local headModel = GetEntityArchetypeName(engine) or ''
    local seated = {}       -- the cars people can sit in
    for at, c in ipairs(cars) do
        if headModel == 'metrotrain' or c ~= engine and coachSeatsFor(c) then seated[#seated + 1] = at end
    end
    -- How many in a car: late at night a few for the whole train, spread by the dice.
    local function ridersIn(at)
        if from.riders then
            local n = 0
            for k = 1, from.riders do
                if seated[SharedDice(train, 900 + k)(#seated)] == at then n = n + 1 end
            end
            return math.min(n, RIDERS.maxPerCar)
        end
        local car = from.car or { RIDERS.minPerCar, RIDERS.maxPerCar }
        return SharedDice(train, at)(car[1], math.min(car[2], RIDERS.maxPerCar))
    end
    if headModel == 'metrotrain' then
        for at, c in ipairs(cars) do
            for i = 1, ridersIn(at) do
                local roll = SharedDice(train, at, i)
                local ped = spawnRider(c, seatOffsetFor(c, nil, roll), roll, from.people[(at - 1) * RIDERS.maxPerCar + i])
                if ped then
                    entry.peds[#entry.peds + 1] = ped
                    entry.riders[#entry.riders + 1] = { ped = ped, seed = train + at * 100 + i }
                end
                Wait(50)
            end
        end
    elseif headModel == 'streak42' or GetEntityModel(engine) == `prompt_bt_head` then
        for at, c in ipairs(cars) do
            if c ~= engine and coachSeatsFor(c) then
                local taken = {}
                takenSeats[c] = taken
                for i = 1, ridersIn(at) do
                    local roll = SharedDice(train, at, i)
                    local off, n = seatOffsetFor(c, taken, roll)
                    local ped = spawnRider(c, off, roll, from.people[(at - 2) * RIDERS.maxPerCar + i])   -- nobody in the engine
                    if ped then
                        entry.peds[#entry.peds + 1] = ped
                        entry.riders[#entry.riders + 1] = { ped = ped, seed = train + at * 100 + i }
                        taken[n] = ped
                    end
                    Wait(50)
                end
            end
        end
    elseif headModel == 'freight' and #cars > 1 and SharedDice(train, 0)(100) <= RIDERS.stowawayChance then
        local c = cars[#cars]
        local roll = SharedDice(train, #cars, 1)
        local ped = spawnRider(c, seatOffsetFor(c, nil, roll), roll, from.people[1])
        if ped then entry.peds[#entry.peds + 1] = ped end
    end
end

CreateThread(function()
    while true do
        Wait(5000)
        -- Every car is vehicle class 21, so the pool holds the whole train. Dress once per
        -- train: only an entity with a second car counts as the head, and anything already
        -- claimed by a dressed train is skipped.
        for _, veh in ipairs(GetGamePool('CVehicle')) do
            if isTrain(veh) and not dressedTrains[veh] and not carriageOwner[veh] then
                local second = GetTrainCarriage(veh, 1)
                if second and second ~= 0 and DoesEntityExist(second) then
                    dressTrain(veh)
                end
            end
        end
        -- riders whose train left our world
        for engine, entry in pairs(dressedTrains) do
            if not DoesEntityExist(engine) then
                for _, ped in ipairs(entry.peds) do RemovePerson(ped) end
                CrowdIsHere(entry.models, false)
                for _, c in ipairs(entry.members) do carriageOwner[c], takenSeats[c] = nil, nil end
                dressedTrains[engine] = nil
            end
        end
    end
end)

-- What the riders do: read a phone or a book, make a call, drink, or just sit, and look at who comes
-- near. The turns go by the server's clock, so every player sees the same rider do the same thing.
local RIDER_TURN_MS = 40000
local RIDER_DOES = { 'text', 'text', 'text', 'book', 'call', 'coffee', 'sit', 'sit', 'sit' }

CreateThread(function()
    while true do
        Wait(1000)
        local me = GetEntityCoords(PlayerPedId())
        local clock = GetNetworkTimeAccurate()
        for engine, entry in pairs(dressedTrains) do
            for n = #entry.riders, 1, -1 do
                local r = entry.riders[n]
                if not DoesEntityExist(r.ped) then
                    table.remove(entry.riders, n)
                else
                    local at = GetEntityCoords(r.ped)
                    if #(at - me) < 60.0 then
                        local turn = (clock + r.seed % RIDER_TURN_MS) // RIDER_TURN_MS
                        if r.turn ~= turn then
                            r.turn = turn
                            TakeInHand(r.ped, RIDER_DOES[SharedDice(r.seed, turn)(#RIDER_DOES)])
                        end
                        for _, player in ipairs(GetActivePlayers()) do
                            local other = GetPlayerPed(player)
                            if other ~= 0 and #(GetEntityCoords(other) - at) < 3.0 and DoesEntityExist(r.ped) then
                                TaskLookAtEntity(r.ped, other, 2500, 2048, 3)
                                break
                            end
                        end
                    end
                end
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for engine, entry in pairs(dressedTrains) do
        for _, ped in ipairs(entry.peds) do RemovePerson(ped) end
        CrowdIsHere(entry.models, false)
        dressedTrains[engine] = nil
    end
    if seated then
        DetachEntity(PlayerPedId(), true, true)
        ClearPedTasks(PlayerPedId())
        seated = nil
    end
    if promptShown then lib.hideTextUI() end
end)

-- /traindoors [0|1|2|off]: what the game sees of each car's doors, and drives them directly.
-- Separates a model problem (no door parts) from a script problem.
RegisterCommand('traindoors', function(_, args)
    local near = nearestCarriage(60.0)
    if not near then
        print('[traindoors] no train car within 60m - stand next to one')
        return
    end
    local head = near
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if isTrain(veh) then
            for i = 0, 30 do
                if GetTrainCarriage(veh, i) == near then head = veh break end
            end
        end
    end
    local action = args[1]
    local side = tonumber(action)
    local closing = (action == 'off')
    local idx, total = 0, 0
    local carriage = head
    while carriage and carriage ~= 0 and DoesEntityExist(carriage) and idx < 32 do
        local model = GetEntityArchetypeName(carriage) or '?'
        local count = GetTrainDoorCount(carriage) or 0
        total = total + count
        print(('[traindoors]   [%d] %-18s doors=%d'):format(idx, model, count))
        if count > 0 and (side or closing) then
            for i = 0, count - 1 do
                local onThisSide = (side == 2) or (side == 1 and i % 2 == 0) or (side == 0 and i % 2 == 1)
                if closing then
                    SetTrainDoorOpenRatio(carriage, i, 0.0)
                elseif onThisSide then
                    SetTrainDoorOpenRatio(carriage, i, 1.0)
                end
            end
        end
        idx = idx + 1
        carriage = GetTrainCarriage(head, idx)
        if carriage == head then break end
    end
    print(('[traindoors] %d cars, %d door parts in all'):format(idx, total))
end, false)
