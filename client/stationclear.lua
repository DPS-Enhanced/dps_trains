-- Station clear, folded in from dps-stationclear (DPS, 2026-12-06).
--
-- A farm fence (prop_fnc_farm_01a to 01f) is part of the game map and stands across several
-- train station platforms, in the way of anyone walking to a train. It is base-game map
-- geometry, so deleting it does not last: CreateModelHide hides it by model in a radius, for
-- the rest of the session, on the client that is there. Each station is armed by an ox_lib
-- point when a player comes near; there is no loop running all the time.
--
-- Only the train part of dps-stationclear came across. Its other hides (Mirror Park raceway
-- poles, Roxwood trees, the LSIA ped block) were for maps and scripts not on DPS Enhanced.

local FENCES = {
    `prop_fnc_farm_01a`, `prop_fnc_farm_01b`, `prop_fnc_farm_01c`,
    `prop_fnc_farm_01d`, `prop_fnc_farm_01e`, `prop_fnc_farm_01f`,
}

local STATIONS = {
    vec3(-446.82, 5362.51, 80.67),  -- Lumber Mill
    vec3(111.85,  6317.60, 30.69),  -- Paleto Bay
    vec3(2599.30, 2912.57, 38.57),  -- Quarry
    vec3(2450.27, 2482.35, 41.07),  -- Wind Farm
    vec3(2610.99, 1649.71, 26.62),  -- Power Plant
    vec3(669.27, -1104.79, 22.74),  -- Downtown
    vec3(217.43, -2436.63, 6.21),   -- Port Depot
    vec3(1870.67, 3544.59, 37.67),  -- Sandy Shores Depot
}

local function hideFences(c, radius)
    for i = 1, #FENCES do
        CreateModelHide(c.x + 0.0, c.y + 0.0, c.z + 0.0, radius or 50.0, FENCES[i], true)
    end
end

CreateThread(function()
    for i = 1, #STATIONS do
        local s = STATIONS[i]
        lib.points.new({
            coords = s,
            distance = 120.0,
            onEnter = function() hideFences(s) end,
            nearby = function(self)
                if not self.hidden then hideFences(s); self.hidden = true end
            end,
        })
    end
end)

-- A fence somewhere not listed: stand next to it and run /clearfence.
RegisterCommand('clearfence', function()
    hideFences(GetEntityCoords(PlayerPedId()), 40.0)
end, false)
