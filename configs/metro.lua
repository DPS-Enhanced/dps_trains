local config = {}

--- Metro (trams)
--- Will we create metrotrains
config.enabled = true

-- Can player drive metro trains (requires enablePlayerDriving to be enabled in general.lua)
config.enablePlayerDriving = true

--- How many metrotrains can run at once
config.count = 20

--- Should the metro train have a blip on the map
config.showTrainBlips = false  -- DPS: no map blips; the Transit app is the source of truth

--- What blip sprite should be used for the metrotrain
config.trainBlipSprite = 795

--- The size of the sprite on the map
config.trainBlipScale = 1.0

--- The color of the sprite on the map
config.trainBlipColor = 1

--- The name of the blip. Used with map legend
--- nil will fallback to the value of config.general.trainBlipName
config.trainBlipName = "Metro"

--- Refer to https://docs.fivem.net/natives/?_0x9029B2F3DA924928
--- Default: nil
config.trainBlipDisplay = nil

-- If the train blip should be short range
config.trainBlipShortRange = false

--- Should metros bother to stop at stations. If false the metro train will skip all stations and never stop to let passengers in/out
--- This may not function until SET_TRAIN_STOP_AT_STATIONS is merged onto production
config.shouldStopAtStations = true

--- Which train set (the game calls it a variation) each line runs. The numbers live in
--- shared/variations.lua, one place for the client and the server. See that file.
local METRO  = TrainVariations.metro    -- the game's own yellow Los Santos metro
local BULLET = TrainVariations.bullet   -- AERION bullet train, from prompt_train_bullet

config.startLocations = {
    -- CITY LINE (track 3): three of the game's own metros, evenly spaced by node index around
    -- the 2244-node line (/trainspace 3 3), so the line runs a real headway from the first lap.
    {variation = METRO, coords = vec3(193.196, -603.836, 16.756), direction = true, speed = 20.1},
    {variation = METRO, coords = vec3(-174.688, -1217.670, 36.550), direction = true, speed = 20.1},
    {variation = METRO, coords = vec3(-2.146, -1630.470, 28.304), direction = true, speed = 20.1},
}

if TrainVariations.bulletOn then
    -- THE BIG LOOP (track 0): two AERION bullet trains, half a lap apart in time (server/timetable.lua). The speed on
    -- the way round is set in server/CTrain.lua (SPEED_ZONES, OPEN_SPEED).
    -- Only while prompt_train_bullet runs (shared/variations.lua).
    config.startLocations[#config.startLocations + 1] = {index = 0, variation = BULLET, coords = vec3(1084.480, 3231.450, 39.256), direction = true, speed = 29.5}
    config.startLocations[#config.startLocations + 1] = {index = 0, variation = BULLET, coords = vec3(673.375, -1151.080, 23.436), direction = true, speed = 29.5}
end

if TrainVariations.streakOn then
    -- THE BIG LOOP (track 0): two Streak passenger trains, half a lap apart in time.
    local STREAK = TrainVariations.streak
    config.startLocations[#config.startLocations + 1] = {index = 0, variation = STREAK, coords = vec3(1084.480, 3231.450, 39.256), direction = true, speed = 23.1}
    config.startLocations[#config.startLocations + 1] = {index = 0, variation = STREAK, coords = vec3(673.375, -1151.080, 23.436), direction = true, speed = 23.1}
end

--- Should the Metro have a NPC Driver
config.spawnNPCDriver = true

--- What model should the Metro driver have (don't worry this is cleaned up when unused)
config.npcModel = `S_M_M_LSMetro_01`

config.seatAnimDict = "amb@prop_human_seat_chair_mp@male@generic@base"
config.seatAnimName = "base"

-- Seat map rebuilt 2026-09-22 (Damon: "the seating map is all messed up").
-- The old list was 15 seats crammed into a 7m stretch - it covered about a
-- third of the car, so riders bunched in the middle and anyone boarding at an
-- end door was nowhere near a seat. A metrotrain car is roughly 18m, so this
-- runs 9 rows down both walls at 1.6m spacing, facing inward like the old
-- entries did. If any land in a wall, stand on the right spot and run
-- /seatmark - it prints the exact offset to paste in here.
config.seatOffsets = {
    vec4(-0.92, 6.40, 1.0, 270.0),
    vec4( 0.92, 6.40, 1.0,  90.0),
    vec4(-0.92, 4.80, 1.0, 270.0),
    vec4( 0.92, 4.80, 1.0,  90.0),
    vec4(-0.92, 3.20, 1.0, 270.0),
    vec4( 0.92, 3.20, 1.0,  90.0),
    vec4(-0.92, 1.60, 1.0, 270.0),
    vec4( 0.92, 1.60, 1.0,  90.0),
    vec4(-0.92, 0.00, 1.0, 270.0),
    vec4( 0.92, 0.00, 1.0,  90.0),
    vec4(-0.92, -1.60, 1.0, 270.0),
    vec4( 0.92, -1.60, 1.0,  90.0),
    vec4(-0.92, -3.20, 1.0, 270.0),
    vec4( 0.92, -3.20, 1.0,  90.0),
    vec4(-0.92, -4.80, 1.0, 270.0),
    vec4( 0.92, -4.80, 1.0,  90.0),
    vec4(-0.92, -6.40, 1.0, 270.0),
    vec4( 0.92, -6.40, 1.0,  90.0),
}

-- Passenger coaches with their own seats, by model name. These face forward. Measured from
-- the coach model; stand on a spot and run /seatmark to correct one.
config.coachSeats = {
    streakc = {
        vec4(-1.0,  8.45, 1.2, 0.0), vec4(1.0,  8.45, 1.2, 0.0),
        vec4(-1.0,  6.75, 1.2, 0.0), vec4(1.0,  6.75, 1.2, 0.0),
        vec4(-1.0,  5.05, 1.2, 0.0), vec4(1.0,  5.05, 1.2, 0.0),
        vec4(-1.0,  3.35, 1.2, 0.0), vec4(1.0,  3.35, 1.2, 0.0),
        vec4(-1.0,  1.70, 1.2, 0.0), vec4(1.0,  1.70, 1.2, 0.0),
        vec4(-1.0, -1.70, 1.2, 0.0),
        vec4(-1.0, -3.35, 1.2, 0.0), vec4(1.0, -3.35, 1.2, 0.0),
        vec4(-1.0, -5.05, 1.2, 0.0), vec4(1.0, -5.05, 1.2, 0.0),
        vec4(-1.0, -6.75, 1.2, 0.0), vec4(1.0, -6.75, 1.2, 0.0),
        vec4(-1.0, -8.45, 1.2, 0.0), vec4(1.0, -8.45, 1.2, 0.0),
    },
}

config.seatResetCoords = {
    vec4(0.007265, 1.319092, 0.6, 2.904224),
    vec4(0.007265, 1.319092, 0.6, 2.904224),

    vec4(-0.014481, 1.565186, 1.565849, 357.674622),
    vec4(-0.014481, 1.565186, 1.565849, 357.674622),

    vec4(-0.011662, 0.854614, 1.565826, 0.146208),
    vec4(-0.011662, 0.854614, 1.565826, 0.146208),

    vec4(-0.003204, 0.104004, 1.565804, 3.082657),
    vec4(-0.003204, 0.104004, 1.565804, 3.082657),

    vec4(0.019968, -0.617310, 1.565777, 1.721481),
    vec4(0.019968, -0.617310, 1.565777, 1.721481),

    vec4(0.029971, -1.534302, 1.565746, 6.884667),
    vec4(0.029971, -1.534302, 1.565746, 6.884667),

    vec4(0.022483, -3.788452, 1.565639, 1.080160),
    vec4(0.022483, -3.788452, 1.565639, 1.080160),

    vec4(-0.028672, -4.713623, 1.565540, 359.732819),
    vec4(-0.028672, -4.713623, 1.565540, 359.732819)
}

--- Set's the track index used for metros defined in config.metro.startLocations
config.trackIndex = 3


--- The Metro train config variation. This can vary between gamebuilds or if trains.xml is modified.
--- Be aware, putting an invalid variation index will crash clients if not on canary.
-- TRAINCONFIGS_FILE *appends* custom consists after the vanilla table - it
-- does not replace it. Vanilla metro on this build is the computed index above;
-- the custom consists start at 29 (vanilla 0-28 on b3258).
config.variation = METRO

--- Should the metrotrain ignore any obstructions on the track and continue through it
--- Obstructions such as vehicles (that aren't trains, bikes or submarines), players, objects etc
--- Depends on client having SET_VEHICLE_FLAG available
config.ignoreObstructions = false

return config