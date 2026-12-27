-- One player per seat on the bullet train (DPS Enhanced, 2026-12-27).
--
-- A seat is known by its train's engine, the car's place in the train and the seat number, which
-- are the same in every player's game. The taken seats sit on the engine as the state
-- `bulletSeats` ({ ['car:seat'] = player }), so every client sees them.

local ENGINE = `prompt_bt_head`
local REACH = 200.0     -- metres from the engine; the whole train is shorter

local trains = {}       -- [engine net id] = { ['car:seat'] = player }
local sitting = {}      -- [player] = { net =, key = }

local function show(net)
    local engine = NetworkGetEntityFromNetworkId(net)
    if engine ~= 0 and DoesEntityExist(engine) then
        Entity(engine).state:set('bulletSeats', trains[net] or {}, true)
    end
end

local function release(src)
    local seat = sitting[src]
    if not seat then return end
    sitting[src] = nil
    local taken = trains[seat.net]
    if taken and taken[seat.key] == src then
        taken[seat.key] = nil
        if next(taken) == nil then trains[seat.net] = nil end
        show(seat.net)
    end
end

lib.callback.register('dps_trains:takeSeat', function(src, net, car, seat)
    if math.type(net) ~= 'integer' or math.type(car) ~= 'integer' or math.type(seat) ~= 'integer' then return false end
    if car < 0 or car > 12 or seat < 1 or seat > 60 then return false end
    local engine = NetworkGetEntityFromNetworkId(net)
    if engine == 0 or not DoesEntityExist(engine) or (GetEntityModel(engine) & 0xFFFFFFFF) ~= (ENGINE & 0xFFFFFFFF) then return false end
    if #(GetEntityCoords(engine) - GetEntityCoords(GetPlayerPed(src))) > REACH then return false end

    local key = car .. ':' .. seat
    local taken = trains[net] or {}
    if taken[key] and taken[key] ~= src then return false end
    release(src)
    taken[key] = src
    trains[net] = taken
    sitting[src] = { net = net, key = key }
    show(net)
    return true
end)

RegisterNetEvent('dps_trains:leaveSeat', function()
    release(source)
end)

AddEventHandler('playerDropped', function()
    release(source)
end)

-- A train that leaves the world takes its seats with it: its net id is used again later.
AddEventHandler('entityRemoved', function(entity)
    if next(trains) == nil then return end
    local net = NetworkGetNetworkIdFromEntity(entity)
    if not trains[net] then return end
    for _, src in pairs(trains[net]) do sitting[src] = nil end
    trains[net] = nil
end)
