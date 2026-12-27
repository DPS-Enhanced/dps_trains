-- The AERION bullet train's doors, seats and lamps (DPS Enhanced, 2026-12-26).
--
-- The train set and the car models come from prompt_train_bullet. Its doors are separate
-- props, so without a script the cars run with open doorways. This file puts them on.
--
--   * A car gets its doors as soon as it exists in this player's game, at any distance, and
--     keeps them until the car is gone. Nobody sees a train go by with holes in it.
--   * Every door is attached to its car, so it moves as one piece with it at any speed.
--   * Side doors are shut while the train rolls. At a station the platform side slides open.
--   * The doors between cars open for a player who walks up to them. Cab doors stay shut.
--
-- Where each door, seat and lamp goes is read from the pack's own train_pack.lua when the
-- game starts, so none of the pack's data is in this resource. Doors are local objects:
-- each player's game makes its own, nothing goes over the network.

BulletCoaches = {}   -- [model name] = { seats = { vec4 }, dict =, clip = }, for client/ridertools.lua

if not TrainVariations.bulletOn then return end

local PACK = 'prompt_train_bullet'
local ENGINE = `prompt_bt_head`

local SCAN_MS     = 250     -- how soon a new car gets its doors
local DRAW_DIST   = 600     -- metres; the cars themselves are drawn to 500
local SLIDE_MS    = 900     -- one full slide
local WALK_UP     = 2.2     -- metres from a door between cars
local STANDING    = 0.5     -- m/s; faster than this is rolling, and the side doors shut
local LAMP_DIST   = 45.0    -- metres from the camera
local NOSE_DIST   = 150.0

local function readPack()
    local text = LoadResourceFile(PACK, 'train_pack.lua')
    if not text then return nil, 'train_pack.lua is not readable' end
    local chunk, err = load(text, '@train_pack.lua', 't', { vec3 = vec3, vec4 = vec4, ipairs = ipairs })
    if not chunk then return nil, err end
    local ok, pack = pcall(chunk)
    if not ok then return nil, pack end
    return pack
end

local pack, packError = readPack()
if not pack or not pack.wagons then
    lib.print.error(('bullet train: no doors or seats, %s'):format(packError or 'the pack lists no cars'))
    return
end

-- ============================================
-- What the pack says about each car
-- ============================================
local wagons = {}       -- [model hash] = { name =, doors = { ... }, lamps = { ... } }
local doorModels = {}   -- every door model once

for name, wagon in pairs(pack.wagons) do
    local entry = { name = name, doors = {}, lamps = wagon.lights or {} }
    for _, side in ipairs(wagon.doors and wagon.doors.sides or {}) do
        local panel = side.panels[1]
        local kind = side.bone:find('door_side_') and 'side' or side.bone:find('door_end_') and 'between' or 'cab'
        entry.doors[#entry.doors + 1] = {
            bone = side.bone,
            model = joaat(panel.prop),
            slide = panel.slide,
            kind = kind,
            left = kind == 'side' and side.bone:sub(-1) == 'l',
        }
        doorModels[joaat(panel.prop)] = panel.prop
    end
    wagons[joaat(name)] = entry

    if wagon.seats then
        -- The pack gives the seat cushion and how far the sitting animation sits from it.
        local shift, seats = wagon.seats.animOffset, {}
        for _, s in ipairs(wagon.seats.offsets) do
            local driver = joaat(name) == ENGINE and s.y > 0.0
            if not driver then
                local h = math.rad(s.w)
                seats[#seats + 1] = vec4(
                    s.x + math.cos(h) * shift.x - math.sin(h) * shift.y,
                    s.y + math.sin(h) * shift.x + math.cos(h) * shift.y,
                    s.z + shift.z, s.w)
            end
        end
        BulletCoaches[name] = { seats = seats, dict = wagon.seats.anim.dict, clip = wagon.seats.anim.clip }
    end
end

-- ============================================
-- Putting the doors on
-- ============================================
local cars = {}        -- [car] = { doors = { { obj =, spec =, bone =, open =, want = } }, engine =, wagon = }
local platform = {}    -- [engine] = 'l', 'r' or 'both' while it stands with its doors open
local modelsReady = false
local complained = {}

local function complain(key, text)
    if complained[key] then return end
    complained[key] = true
    lib.print.warn('bullet train: ' .. text)
end

local function loadDoorModels()
    for hash, name in pairs(doorModels) do
        if not IsModelInCdimage(hash) then
            complain(name, name .. ' is not in the game, that door is left off')
        else
            RequestModel(hash)
        end
    end
    local giveUp = GetGameTimer() + 20000
    for hash, name in pairs(doorModels) do
        while IsModelInCdimage(hash) and not HasModelLoaded(hash) do
            if GetGameTimer() > giveUp then
                complain(name, name .. ' did not load in 20 seconds')
                return false
            end
            Wait(0)
        end
    end
    return true
end

local function place(car, door)
    local s = door.spec.slide
    AttachEntityToEntity(door.obj, car, door.bone, s.x * door.open, s.y * door.open, s.z * door.open,
        0.0, 0.0, 0.0, false, false, door.spec.kind ~= 'cab', false, 2, true)
end

local function hang(car, spec)
    if not HasModelLoaded(spec.model) then return nil end
    local bone = GetEntityBoneIndexByName(car, spec.bone)
    if bone == -1 then
        complain(spec.bone, ('no %s on the car, that door is left off'):format(spec.bone))
        return nil
    end
    local at = GetEntityCoords(car)
    local obj = CreateObjectNoOffset(spec.model, at.x, at.y, at.z, false, false, false)
    if obj == 0 then return nil end
    SetEntityAsMissionEntity(obj, true, true)
    SetEntityInvincible(obj, true)
    SetEntityLodDist(obj, DRAW_DIST)
    SetEntityNoCollisionEntity(obj, car, false)
    local door = { obj = obj, spec = spec, bone = bone, open = 0.0, want = 0.0 }
    place(car, door)
    return door
end

local function takeOff(car)
    local entry = cars[car]
    if not entry then return end
    for _, door in pairs(entry.doors) do
        if DoesEntityExist(door.obj) then DeleteEntity(door.obj) end
    end
    cars[car] = nil
end

-- ============================================
-- Which side is the platform
-- ============================================

-- Height of the ground beside a car, measured from the rails, and where it is.
local function groundBeside(car, left)
    local x = left and -2.7 or 2.7
    local from = GetOffsetFromEntityInWorldCoords(car, x, 0.0, 3.0)
    local to = GetOffsetFromEntityInWorldCoords(car, x, 0.0, -1.5)
    local probe = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 + 16, car, 7)
    local _, hit, point = GetShapeTestResult(probe)
    if hit == 0 or hit == false then return nil end
    return 3.0 - (from.z - point.z), point
end

-- The side with the raised platform. With no clear difference the station's own setting is
-- used (data/tracks-N.lua: 0 is left, 1 is right, 2 is both).
local function findPlatform(engine, setting)
    local me = GetEntityCoords(PlayerPedId())
    local left, right, n = 0.0, 0.0, 0
    for car, entry in pairs(cars) do
        if entry.engine == engine and #(GetEntityCoords(car) - me) < 80.0 then
            local l, r = groundBeside(car, true), groundBeside(car, false)
            if l and r then left, right, n = left + l, right + r, n + 1 end
        end
    end
    if n > 0 and math.abs(left - right) / n > 0.3 then
        return left > right and 'l' or 'r'
    end
    return setting == 0 and 'l' or setting == 2 and 'both' or 'r'
end

-- Where to step off a standing car: on the side whose doors are open. nil for any other train.
function BulletStepOff(car)
    local entry = cars[car]
    local side = entry and entry.engine and platform[entry.engine]
    if not side then return nil end
    local left = side == 'l'
    local _, point = groundBeside(car, left)
    return point or GetOffsetFromEntityInWorldCoords(car, left and -2.7 or 2.7, 0.0, 0.5)
end

-- ============================================
-- Keeping up with the trains
-- ============================================
local function scan()
    local engines = {}
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        local wagon = wagons[GetEntityModel(veh)]
        if wagon then
            if not modelsReady then
                modelsReady = loadDoorModels()
                if not modelsReady then return end
                if not DoesEntityExist(veh) then return end
            end
            local entry = cars[veh]
            if not entry then
                entry = { doors = {}, wagon = wagon }
                cars[veh] = entry
            end
            for i, spec in ipairs(wagon.doors) do
                local door = entry.doors[i]
                if not door or not DoesEntityExist(door.obj) then entry.doors[i] = hang(veh, spec) end
            end
            if GetEntityModel(veh) == ENGINE then engines[#engines + 1] = veh end
        end
    end

    for car in pairs(cars) do
        if not DoesEntityExist(car) then takeOff(car) end
    end
    for engine in pairs(platform) do
        if not DoesEntityExist(engine) then platform[engine] = nil end
    end

    for _, engine in ipairs(engines) do
        if cars[engine] then cars[engine].engine = engine end
        for i = 1, 12 do
            local car = GetTrainCarriage(engine, i)
            if not car or car == 0 or car == engine then break end
            if cars[car] then cars[car].engine = engine end
        end

        local setting = Entity(engine).state.trainDoors
        if setting and GetEntitySpeed(engine) < STANDING then
            if not platform[engine] then platform[engine] = findPlatform(engine, setting) end
        else
            platform[engine] = nil
        end
    end
end

-- What every door should be doing now. Returns true while any door still has to move.
local function decide()
    local me = GetEntityCoords(PlayerPedId())
    local moving = false
    for car, entry in pairs(cars) do
        local side = entry.engine and platform[entry.engine]
        local near = DoesEntityExist(car) and #(GetEntityCoords(car) - me) < 20.0
        for _, door in pairs(entry.doors) do
            local want = 0.0
            if door.spec.kind == 'side' then
                if side == 'both' or side == (door.spec.left and 'l' or 'r') then want = 1.0 end
            elseif door.spec.kind == 'between' and near then
                if #(GetWorldPositionOfEntityBone(car, door.bone) + vec3(0.0, 0.0, 1.0) - me) < WALK_UP then want = 1.0 end
            end
            door.want = want
            if door.open ~= want then moving = true end
        end
    end
    return moving
end

CreateThread(function()
    local nextScan = 0
    while true do
        local now = GetGameTimer()
        if now >= nextScan then
            nextScan = now + SCAN_MS
            scan()
        end
        if next(cars) == nil then
            Wait(SCAN_MS)
        elseif decide() then
            local step = GetFrameTime() * 1000.0 / SLIDE_MS
            for car, entry in pairs(cars) do
                if DoesEntityExist(car) then
                    for _, door in pairs(entry.doors) do
                        if door.open ~= door.want and DoesEntityExist(door.obj) then
                            door.open = door.want > door.open and math.min(door.want, door.open + step)
                                or math.max(door.want, door.open - step)
                            place(car, door)
                        end
                    end
                end
            end
            Wait(0)
        else
            Wait(100)
        end
    end
end)

-- Lamps: after dark, or in the car you are riding. The two red nose lamps are seen further off.
CreateThread(function()
    while true do
        local wait = 500
        if next(cars) ~= nil then
            local cam = GetGameplayCamCoord()
            local hour = GetClockHours()
            local dark = hour >= 19 or hour < 6
            local riding = GetEntityAttachedTo(PlayerPedId())
            for car, entry in pairs(cars) do
                if (dark or car == riding) and DoesEntityExist(car) then
                    local dist = #(GetEntityCoords(car) - cam)
                    for _, lamp in ipairs(entry.wagon.lamps) do
                        local nose = lamp.colour.g < 100
                        if dist < (nose and NOSE_DIST or LAMP_DIST) then
                            wait = 0
                            local at = GetOffsetFromEntityInWorldCoords(car, lamp.position.x, lamp.position.y, lamp.position.z)
                            DrawLightWithRange(at.x, at.y, at.z, lamp.colour.r, lamp.colour.g, lamp.colour.b,
                                lamp.falloff + 0.0, lamp.intensity + 0.0)
                        end
                    end
                end
            end
        end
        Wait(wait)
    end
end)

-- /bulletdoors: what this player's game has on each car, for checking.
RegisterCommand('bulletdoors', function()
    local n = 0
    for car, entry in pairs(cars) do
        local hung, open = 0, 0
        for _, door in pairs(entry.doors) do
            if DoesEntityExist(door.obj) and IsEntityAttachedToEntity(door.obj, car) then hung = hung + 1 end
            if door.open > 0.0 then open = open + 1 end
        end
        n = n + 1
        print(('[bulletdoors] %s: %d of %d doors on, %d open, platform %s'):format(entry.wagon.name, hung,
            #entry.wagon.doors, open, entry.engine and platform[entry.engine] or 'none'))
    end
    print(('[bulletdoors] %d cars in this game'):format(n))
end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for car in pairs(cars) do takeOff(car) end
    for hash in pairs(doorModels) do SetModelAsNoLongerNeeded(hash) end
end)
