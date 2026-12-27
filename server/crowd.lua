-- Which people ride a train (DPS Enhanced, 2026-12-27).
--
-- When a train appears, the server decides once where its riders come from (the area of the last
-- station it left) and a number for the dice. Both sit on the engine as the state `trainCrowd`, so
-- every player's game picks the same people. A new number each time, so the crowd changes.

local function areaOfStation(coords)
    local best, bestDist = 'city', math.huge
    for _, station in ipairs(Stations) do
        local dist = #(station.coords - vec3(coords.x, coords.y, coords.z))
        if dist < bestDist then best, bestDist = station.area or 'city', dist end
    end
    return best
end

function CrowdFor(track, node)
    local stations = track:hasStationInformation() and track:getStationInformation() or {}
    local passed, last      -- the last stop behind the train, and the last one on the loop
    for _, station in pairs(stations) do
        if station.node then
            if station.node <= node and (not passed or station.node > passed.node) then passed = station end
            if not last or station.node > last.node then last = station end
        end
    end
    local from = passed or last
    return { area = from and areaOfStation(from.coords) or 'city', seed = math.random(1, 0x7FFFFFFF) }
end

-- ============================================
-- The people on the platforms (client/platforms.lua)
-- ============================================
-- For every stop: spots to stand, beside the part of the platform where the cars come to stand.
-- The train's nose halts at the stop's node, so the spots run back from there.
local platforms = {}

local ROW   = 4.0       -- metres between spots along the track
local RANGE = { metro = { 6.0, 50.0 }, country = { 14.0, 78.0 } }

local function spotsBeside(track, node, side, range)
    local spots, gone, nextAt = {}, 0.0, range[1]
    local n = node
    while n > 1 and gone < range[2] do
        local a, b = track:getNodeCoords(n), track:getNodeCoords(n - 1)
        local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
        local long = math.sqrt(dx * dx + dy * dy)
        if long > 0.01 then
            dx, dy = dx / long, dy / long       -- the way the train travels
            while nextAt <= gone + long and nextAt <= range[2] do
                local back = nextAt - gone
                for _, right in ipairs(side == 2 and { 1, -1 } or { side == 0 and -1 or 1 }) do
                    local out = 3.2 + math.random() * 2.4
                    local along = back + (math.random() - 0.5) * 2.0
                    local x = a.x - dx * along + dy * right * out
                    local y = a.y - dy * along - dx * right * out
                    -- facing the track
                    local heading = math.deg(math.atan(dy * right, dx * right)) % 360.0
                    spots[#spots + 1] = { x = x, y = y, z = a.z - dz * back / long, w = heading, out = out }
                end
                nextAt = nextAt + ROW
            end
            gone = gone + long
        end
        n = n - 1
    end
    return spots
end

function AddPlatforms(trackIndex, track)
    if not track:hasStationInformation() then return end
    for _, station in pairs(track:getStationInformation()) do
        if station.node then
            local spots = spotsBeside(track, station.node, station.side or 1, trackIndex == 0 and RANGE.country or RANGE.metro)
            local mid = spots[#spots // 2 + 1]
            if mid then
                platforms[#platforms + 1] = { key = trackIndex .. ':' .. station.node, area = areaOfStation(station.coords),
                    centre = vec3(mid.x, mid.y, mid.z + 1.0), below = trackIndex == 3, spots = spots }
            end
        end
    end
end

lib.callback.register('dps_trains:platforms', function() return platforms end)

-- The crowd on a platform changes only while nobody is there to see it.
local UNSEEN = 250.0    -- metres
CreateThread(function()
    while true do
        local where = {}
        for _, player in ipairs(GetPlayers()) do where[#where + 1] = GetEntityCoords(GetPlayerPed(player)) end
        local seeds, changed = GlobalState.platformCrowd or {}, false
        for _, stop in ipairs(platforms) do
            local seen = false
            for i = 1, #where do
                if #(where[i] - stop.centre) < UNSEEN then seen = true break end
            end
            if not seen or not seeds[stop.key] then
                seeds[stop.key], changed = math.random(1, 0x7FFFFFFF), true
            end
        end
        if changed then GlobalState.platformCrowd = seeds end
        Wait(#platforms > 0 and 300000 or 2000)
    end
end)
