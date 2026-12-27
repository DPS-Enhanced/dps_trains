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
