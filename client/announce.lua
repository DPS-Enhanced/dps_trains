-- CLIENT. Station announcements, tied to the LINE rather than to the train.
--
-- The old version listened for the Flexity's own models, so the announcements
-- belonged to the vehicle: move that tram to another line and the metro station
-- names went with it. Now any train counts, and the station you hear is the one you
-- are actually approaching. Swapping stock between lines needs no change here.
--
-- Only the passenger's own client does this work, and it sends a station number,
-- never any text. An empty platform costs nothing.

local NEXT_AT   = 170.0   -- metres: "next station"
local ARRIVE_AT = 32.0    -- metres: "now arriving"
local COOLDOWN  = 25000   -- ms before the same station may be announced again

local CLASS_TRAIN = 21    -- GTA's own vehicle class for trains

-- Add-on trains do not always declare themselves as class 21, so the models of the
-- train sets this build runs (TrainModels in shared/variations.lua) count as well.
-- Either test passing is enough.
local RIDING = {}
for _, models in pairs(TrainModels) do
    for _, m in ipairs(models) do
        RIDING[m] = true
    end
end

local said = {}           -- "index:phase" -> GetGameTimer() when it was asked for

function RidingTrain()   -- client/stationpa.lua asks too
    local ped = PlayerPedId()
    -- Walking around inside the bullet train counts as riding.
    if BulletCarAt and BulletCarAt(GetEntityCoords(ped)) then return true end
    -- In a game seat, or held on a seat spot by the rider tools.
    local veh = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or GetEntityAttachedTo(ped)
    if veh == 0 or not IsEntityAVehicle(veh) then return false end
    if GetVehicleClass(veh) == CLASS_TRAIN then return true end
    return RIDING[GetEntityModel(veh)] == true
end

local function ask(index, phase)
    local key = index .. ':' .. phase
    local now = GetGameTimer()
    if said[key] and (now - said[key]) < COOLDOWN then return end
    said[key] = now
    TriggerServerEvent('dps-trains:announce', index, phase)
end

CreateThread(function()
    while true do
        local wait = 2000

        if RidingTrain() then
            wait = 700
            local me = GetEntityCoords(PlayerPedId())
            -- Nearest station wins, so two platforms close together cannot both fire.
            local bestIndex, bestDist
            for i = 1, #Stations do
                local d = #(me - Stations[i].coords)
                if not bestDist or d < bestDist then
                    bestIndex, bestDist = i, d
                end
            end
            if bestIndex then
                if bestDist <= ARRIVE_AT then
                    ask(bestIndex, 'arriving')
                elseif bestDist <= NEXT_AT then
                    ask(bestIndex, 'next')
                end
            end
        end

        Wait(wait)
    end
end)
