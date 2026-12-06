-- Transit: the phone app with live train arrivals (DPS, 2026-12-06).
-- Folded in from dps-transitapp, which was an lb-phone app. This one registers with sd-phone's own
-- export and is drawn in the DPS look (web/transit/index.html). It only reads the board; it cannot
-- change a train.

local APP_ID = 'dps_transit'
local RES = GetCurrentResourceName()

local function register()
    if GetResourceState('sd-phone') ~= 'started' then return end
    -- sd-phone answers a refusal with false and a reason; it does not throw.
    local ok, added, why = pcall(function()
        return exports['sd-phone']:addCustomApp({
            identifier = APP_ID,
            name = 'Transit',
            description = 'Live train arrivals, nearest station first',
            developer = 'DPS Transit',
            defaultApp = true,
            size = 120,
            ui = RES .. '/web/transit/index.html',
            icon = ('https://cfx-nui-%s/web/transit/icon.svg'):format(RES),
        })
    end)
    if not ok then print(('[dps_trains] Transit app not added to the phone: %s'):format(added))
    elseif added == false then print(('[dps_trains] sd-phone refused the Transit app: %s'):format(why)) end
end

-- sd-phone fires this at its start and every restart; registering again replaces the app.
AddEventHandler('sd-phone:ready', register)
CreateThread(function()
    Wait(1000)
    register()
end)

-- The page asks for the board; distance from the player is worked out here, nearest first.
RegisterNUICallback('board', function(_, cb)
    local board = lib.callback.await('dps_trains:arrivalBoard', false) or {}
    local pos = GetEntityCoords(cache.ped)
    for _, st in ipairs(board) do
        if st.coords and type(st.coords.x) == 'number' and type(st.coords.y) == 'number' then
            st.dist = math.floor(#(vec2(pos.x, pos.y) - vec2(st.coords.x, st.coords.y)))
        else
            st.dist = -1
        end
    end
    table.sort(board, function(a, b)
        if a.dist < 0 then return false end
        if b.dist < 0 then return true end
        return a.dist < b.dist
    end)
    cb(board)
end)

-- Set a waypoint to a station from the app.
RegisterNUICallback('route', function(data, cb)
    local x, y = tonumber(data and data.x), tonumber(data and data.y)
    if x and y then SetNewWaypoint(x, y) end
    cb(true)
end)
