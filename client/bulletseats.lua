-- Sitting on the bullet train (DPS Enhanced, 2026-12-27).
--
-- You walk on through the open doors, walk through the train, and walk off again. Look at a free
-- seat next to you and press [E]: you step to it, turn and sit down. [E] again stands you up in
-- the aisle. The window seat of a pair fills first.
--
-- The moves are the game's own chair animations. A rider is attached to the car from the first
-- step to the seat until back in the aisle, so nothing slips at full speed, and an attached rider
-- has no collision, so getting past somebody's knees never pushes anyone.

if not TrainVariations.bulletOn or next(BulletCoaches) == nil then return end

local REACH      = 1.9      -- metres from you to the seat
local LOOK       = 0.55     -- how straight you have to look at it (1.0 is dead on)
local WALK       = 1.3      -- metres a second on the way to the seat
local IN_FRONT   = 0.62     -- metres in front of the seat, where the sit-down starts and the stand-up ends
local BACK       = 0.09     -- metres the animation sits further forward than the cushion
local DROP       = 0.5      -- metres the body goes down
local ORANGE     = { r = 255, g = 122, b = 69 }

local PROMPT_STYLE = { backgroundColor = '#1b2340', color = '#f4f1ea', borderLeft = '3px solid #ff7a45' }

-- path: how far the body has moved at that part of the animation, read from the game's own files.
local MOVES = {
    male = {
        dict = 'amb@prop_human_seat_chair@male@generic@', walk = 'move_m@generic',
        enter = { clip = 'enter_forward', path = { 0.0, 0.21, 0.62, 1.0, 1.0 } },
        exit  = { clip = 'exit_forward',  path = { 0.0, 0.0, 0.58, 1.0, 1.0 } },
    },
    female = {
        dict = 'amb@prop_human_seat_chair@female@proper@', walk = 'move_f@generic',
        enter = { clip = 'enter_fwd',    path = { 0.0, 0.5, 1.0, 1.0, 1.0 } },
        exit  = { clip = 'exit_forward', path = { 0.0, 0.0, 0.37, 0.93, 1.0 } },
    },
}

local seat = nil        -- { car =, at =, front =, moves = } while on or going to a seat
local shown = nil

local function prompt(text, icon)
    if shown == text then return end
    shown = text
    if text then
        lib.showTextUI(text, { style = PROMPT_STYLE, iconColor = '#ff7a45', position = 'right-center', icon = icon })
    else
        lib.hideTextUI()
    end
end

-- ============================================
-- Holding the rider to the car
-- ============================================

-- at: vec4 in the car's own space, x right, y forward, z up, w heading.
local function hold(ped, car, at)
    AttachEntityToEntity(ped, car, -1, at.x, at.y, at.z, 0.0, 0.0, at.w, false, true, false, true, 2, true)
end

local function turn(from, to, t)
    return from + ((to - from + 180.0) % 360.0 - 180.0) * t
end

local function between(a, b, t)
    return vec4(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t, turn(a.w, b.w, t))
end

local function whereIs(ped, car)
    local p = GetEntityCoords(ped)
    local at = GetOffsetFromEntityGivenWorldCoords(car, p.x, p.y, p.z)
    return vec4(at.x, at.y, at.z, (GetEntityHeading(ped) - GetEntityHeading(car)) % 360.0)
end

local function stillGood(ped)
    return seat ~= nil and DoesEntityExist(seat.car) and not IsEntityDead(ped)
end

-- A few steps inside the car, looking where you go, and turned to `to.w` on arrival.
local function walkTo(ped, from, to)
    local dx, dy = to.x - from.x, to.y - from.y
    local far = math.sqrt(dx * dx + dy * dy)
    local ms = math.max(350, far / WALK * 1000.0)
    local facing = far > 0.35 and math.deg(math.atan(-dx, dy)) % 360.0 or to.w
    if far > 0.35 then TaskPlayAnim(ped, seat.moves.walk, 'walk', 4.0, 4.0, -1, 1, 0.0, false, false, false) end
    local start = GetGameTimer()
    while stillGood(ped) do
        local t = math.min(1.0, (GetGameTimer() - start) / ms)
        local at = between(from, to, t)
        local heading = t < 0.65 and turn(from.w, facing, math.min(1.0, t / 0.25)) or turn(facing, to.w, (t - 0.65) / 0.35)
        hold(ped, seat.car, vec4(at.x, at.y, at.z, heading))
        if t >= 1.0 then return true end
        Wait(0)
    end
    return false
end

-- Plays one of the game's chair moves and carries the body along with it. The last part of the
-- long ones is only settling in, so the move ends when `path` has reached its end.
local function chairMove(ped, dict, move, from, to)
    local length = GetAnimDuration(dict, move.clip) * 1000.0
    TaskPlayAnim(ped, dict, move.clip, 4.0, 4.0, -1, 2, 0.0, false, false, false)
    local start, steps = GetGameTimer(), #move.path - 1
    while stillGood(ped) do
        local t = math.min(1.0, (GetGameTimer() - start) / length)
        local k = math.min(steps, math.floor(t * steps) + 1)
        local done = move.path[k] + (move.path[k + 1] - move.path[k]) * (t * steps - (k - 1))
        hold(ped, seat.car, between(from, to, done))
        if t >= 1.0 then return true end
        Wait(0)
    end
    return false
end

-- ============================================
-- Which seat
-- ============================================
local function isTaken(car, engine, index, n)
    local claimed = Entity(engine).state.bulletSeats
    return (claimed and claimed[index .. ':' .. n] ~= nil) or NpcInSeat(car, n)
end

-- The free seat you are looking at, or nil. An aisle seat counts once its window seat is taken.
local function seatInView(car)
    local coach = BulletCoaches[GetEntityModel(car)]
    local engine, index = BulletCarPlace(car)
    if not coach or not engine then return nil end
    local me = GetEntityCoords(PlayerPedId())
    local rot = GetGameplayCamRot(2)
    local yaw = math.rad(rot.z)
    local lookX, lookY = -math.sin(yaw), math.cos(yaw)
    local best, bestLook, bestSpot = nil, LOOK, nil
    for n, c in ipairs(coach.cushions) do
        local window = coach.window[n]
        if not isTaken(car, engine, index, n) and not (window and not isTaken(car, engine, index, window)) then
            local spot = GetOffsetFromEntityInWorldCoords(car, c.x, c.y, c.z + 0.25)
            local dx, dy = spot.x - me.x, spot.y - me.y
            local far = math.sqrt(dx * dx + dy * dy)
            if far < REACH then
                local look = far > 0.1 and (dx * lookX + dy * lookY) / far or 1.0
                if look > bestLook then best, bestLook, bestSpot = n, look, spot end
            end
        end
    end
    return best, bestSpot, engine, index, coach
end

-- ============================================
-- Down and up
-- ============================================
local function letGo()
    local ped = PlayerPedId()
    if seat then
        RemoveAnimDict(seat.moves.dict .. 'enter')
        RemoveAnimDict(seat.moves.dict .. 'base')
        RemoveAnimDict(seat.moves.dict .. 'exit')
        RemoveAnimDict(seat.moves.walk)
        seat = nil
        TriggerServerEvent('dps_trains:leaveSeat')
    end
    if IsEntityAttached(ped) then
        DetachEntity(ped, true, false)
        SetEntityCollision(ped, true, true)
    end
    if not IsEntityDead(ped) then ClearPedTasks(ped) end
end

-- Back on your own feet in the aisle, moving with the train. The floor has to hold you: for a
-- second and a half your height in the car is watched, and a rider who drops is caught and put
-- back in the aisle. Returns false if the floor never held.
local FELL    = 0.35      -- metres below standing height that counts as falling
local RELEASE = { { true, false }, { false, false }, { true, true } }     -- ways to let go, in order

local function standFree(ped, car, aisle)
    for try, way in ipairs(RELEASE) do
        local speed = GetEntityVelocity(car)
        DetachEntity(ped, way[1], way[2])
        SetEntityCollision(ped, true, true)
        ClearPedTasks(ped)
        SetEntityVelocity(ped, speed.x, speed.y, speed.z)
        local start, low = GetGameTimer(), 0.0
        while DoesEntityExist(car) and not IsEntityDead(ped) and low < FELL and GetGameTimer() - start < 1500 do
            Wait(0)
            low = math.max(low, aisle.z - whereIs(ped, car).z)
        end
        lib.print.info(('bullet train: stood up, try %d, %.1f m/s, lowest %.2f m below standing'):format(try, #speed, low))
        if low < FELL then return true end
        hold(ped, car, aisle)
        Wait(100)
    end
    return false
end

local function sitDown(car, engine, index, n, coach)
    local ped = PlayerPedId()
    prompt(nil)
    if not lib.callback.await('dps_trains:takeSeat', false, NetworkGetNetworkIdFromEntity(engine), index, n) then
        return
    end

    local c = coach.cushions[n]
    local h = math.rad(c.w)
    local ahead = vec2(-math.sin(h), math.cos(h))
    local at = vec4(c.x - ahead.x * BACK, c.y - ahead.y * BACK, c.z, c.w)
    local front = vec4(at.x + ahead.x * IN_FRONT, at.y + ahead.y * IN_FRONT, at.z + DROP, c.w)
    local moves = IsPedMale(ped) and MOVES.male or MOVES.female
    seat = { car = car, at = at, front = front, moves = moves }

    lib.requestAnimDict(moves.dict .. 'enter', 5000)
    lib.requestAnimDict(moves.dict .. 'base', 5000)
    lib.requestAnimDict(moves.dict .. 'exit', 5000)
    lib.requestAnimDict(moves.walk, 5000)

    SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
    local from = whereIs(ped, car)
    from = vec4(from.x, from.y, front.z, from.w)
    -- along the aisle to the row first, then in to the seat
    local row = vec4(from.x, front.y, front.z, from.w)
    if math.abs(row.y - from.y) > 0.35 then
        if not walkTo(ped, from, row) then letGo() return end
        from = whereIs(ped, car)
        from = vec4(from.x, from.y, front.z, from.w)
    end
    if walkTo(ped, from, front) and chairMove(ped, moves.dict .. 'enter', moves.enter, front, at) then
        TaskPlayAnim(ped, moves.dict .. 'base', 'base', 4.0, 4.0, -1, 1, 0.0, false, false, false)
        lib.print.info(('bullet train: seated in seat %d of car %d, visible %s, alpha %d, room %s'):format(
            n, index, tostring(IsEntityVisible(ped)), GetEntityAlpha(ped), tostring(GetInteriorFromEntity(ped))))
    else
        letGo()
    end
end

local function standUp()
    local ped = PlayerPedId()
    prompt(nil)
    local s = seat
    local aisle = vec4(0.0, s.front.y, s.front.z, s.front.w)
    if chairMove(ped, s.moves.dict .. 'exit', s.moves.exit, s.at, s.front) and walkTo(ped, s.front, aisle) then
        if not standFree(ped, s.car, aisle) and stillGood(ped) then
            -- never through the floor: back in the seat
            hold(ped, s.car, s.at)
            TaskPlayAnim(ped, s.moves.dict .. 'base', 'base', 4.0, 4.0, -1, 1, 0.0, false, false, false)
            lib.notify({ description = 'You can not stand up right now. Try again at the station.', type = 'error' })
            return
        end
    end
    letGo()
end

CreateThread(function()
    while true do
        local wait = 500
        local ped = PlayerPedId()
        if seat then
            wait = 0
            if not stillGood(ped) or not IsEntityAttachedToEntity(ped, seat.car) then
                -- the train is gone, you died, or something else moved you
                letGo()
                prompt(nil)
            else
                prompt('[E] Stand up', 'person')
                DisableControlAction(0, 23, true)
                DisableControlAction(0, 75, true)
                DisableControlAction(0, 22, true)
                DisableControlAction(0, 24, true)
                DisableControlAction(0, 25, true)
                if IsControlJustPressed(0, 38) then
                    standUp()
                elseif not IsEntityPlayingAnim(ped, seat.moves.dict .. 'base', 'base', 3) then
                    TaskPlayAnim(ped, seat.moves.dict .. 'base', 'base', 4.0, 4.0, -1, 1, 0.0, false, false, false)
                    Wait(300)
                end
            end
        elseif not IsPedInAnyVehicle(ped, false) and not IsEntityAttached(ped) and not IsEntityDead(ped) then
            local car = BulletCarAt(GetEntityCoords(ped))
            if car then
                wait = 100
                local n, spot, engine, index, coach = seatInView(car)
                if n then
                    wait = 0
                    prompt('[E] Sit', 'chair')
                    DrawMarker(28, spot.x, spot.y, spot.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.05, 0.05, 0.05,
                        ORANGE.r, ORANGE.g, ORANGE.b, 200, false, false, 2, false, nil, nil, false)
                    DisableControlAction(0, 23, true)
                    if IsControlJustPressed(0, 38) then sitDown(car, engine, index, n, coach) end
                else
                    prompt(nil)
                end
            else
                prompt(nil)
            end
        else
            prompt(nil)
        end
        Wait(wait)
    end
end)

-- An attached rider keeps the room they got on in. Once the train has left a station with an
-- inside, that room is no longer drawn and the rider with it, so it is taken off them.
local function clearOldRoom(ped)
    local room = GetInteriorFromEntity(ped)
    if room == 0 then return end
    local at = GetEntityCoords(ped)
    if GetInteriorAtCoords(at.x, at.y, at.z) ~= room then ClearRoomForEntity(ped) end
end

CreateThread(function()
    while true do
        Wait(500)
        for _, player in ipairs(GetActivePlayers()) do
            local ped = GetPlayerPed(player)
            local car = ped ~= 0 and IsEntityAttached(ped) and GetEntityAttachedTo(ped) or 0
            if car ~= 0 and BulletCoaches[GetEntityModel(car)] then
                clearOldRoom(ped)
                -- no NPC in a seat a player has taken
                local engine, index = BulletCarPlace(car)
                local claimed = engine and Entity(engine).state.bulletSeats
                for key in pairs(claimed or {}) do
                    local where, n = key:match('^(%d+):(%d+)$')
                    if tonumber(where) == index then ClearNpcSeat(car, tonumber(n)) end
                end
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if seat then
        letGo()
        ClearPedTasks(PlayerPedId())
    end
    if shown then lib.hideTextUI() end
end)
