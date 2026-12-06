-- Bucket fix, folded in from dps-bucketfix (DPS, 12 November 2026).
--
-- Trains run in routing bucket 0 and are only offered to players in that bucket
-- (Train:GetPlayersInRange). On the live server wasabi_spawn left players in bucket 1
-- after the character screen, so no player was ever a candidate and no train ever
-- appeared. This puts anyone stranded in bucket 1 back in bucket 0.
--
-- Only bucket 1 is touched. Housing interiors and other deliberate instances use other
-- buckets and are left alone. Turn it off with: set dps_trains:bucketFix 0

local STUCK_BUCKET  = 1
local TARGET_BUCKET = 0

local function enabled()
    return GetConvarInt('dps_trains:bucketFix', 1) == 1
end

local function correct(src, why)
    if not src or not enabled() then return end
    if GetPlayerRoutingBucket(src) ~= STUCK_BUCKET then return end
    SetPlayerRoutingBucket(src, TARGET_BUCKET)
    print(('[dps_trains] bucket fix: %s (%s) moved from bucket %d to %d (%s)')
        :format(GetPlayerName(src) or '?', tostring(src), STUCK_BUCKET, TARGET_BUCKET, why))
end

local function later(src, why)
    CreateThread(function()
        Wait(5000)
        correct(src, why)
    end)
end

-- A few seconds after a character loads (Qbox and QBCore send the same event name).
RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function()
    later(source, 'character loaded')
end)

AddEventHandler('playerSpawned', function()
    later(source, 'spawned')
end)

-- Safety net: anyone still stranded is moved on the next sweep.
CreateThread(function()
    while true do
        Wait(15000)
        for _, pid in ipairs(GetPlayers()) do
            correct(tonumber(pid), 'sweep')
        end
    end
end)
