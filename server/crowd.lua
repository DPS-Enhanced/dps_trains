-- Who rides the trains and who waits on the platforms (DPS Enhanced, 2026-12-27).
--
-- The server picks every person by name, so all players see the same people and nobody is there
-- twice: the game's people are split into a half for the trains and a half for the platforms, two
-- trains never carry the same person, and neither do two platforms close to each other.

local CROWDS = lib.require 'data.crowds'

local SEATS   = 16      -- people picked for one train; client/ridertools.lua seats up to that many
local CLOSE   = 400.0   -- metres: platforms this near each other share nobody
local UNSEEN  = 250.0   -- metres: a crowd changes only when no player is this near

-- ============================================
-- The two halves
-- ============================================
local half = {}         -- [model] = 'train' or 'platform'

local function shuffled(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = v end
    for i = #out, 2, -1 do
        local j = math.random(i)
        out[i], out[j] = out[j], out[i]
    end
    return out
end

-- Every list is split evenly, the women and the men each on their own.
local function split(list)
    local n = { train = 0, platform = 0 }
    for _, model in ipairs(list) do
        if half[model] then n[half[model]] = n[half[model]] + 1 end
    end
    for _, model in ipairs(shuffled(list)) do
        if not half[model] then
            local to = n.train == n.platform and (math.random(2) == 1 and 'train' or 'platform')
                or n.train < n.platform and 'train' or 'platform'
            half[model], n[to] = to, n[to] + 1
        end
    end
end

for _, people in pairs(CROWDS.areas) do split(people.women) split(people.men) end
for _, people in ipairs({ CROWDS.anywhere, CROWDS.rare, CROWDS.rough.country, CROWDS.rough.city }) do split(people.women) split(people.men) end

local function anyoneFrom(people, side, met)
    local first = math.random(2) == 1
    for _, list in ipairs({ first and people.women or people.men, first and people.men or people.women }) do
        for _, model in ipairs(shuffled(list)) do
            if half[model] == side and not met[model] then return model end
        end
    end
end

-- ============================================
-- The time of day
-- ============================================
-- The time every player sees, in minutes. Nothing on the server sets it: the game's clock starts at
-- 7:00 when the server does, and two real seconds are one minute.
local function minutesNow() return (7 * 60 + GetGameTimer() // 2000) % 1440 end

local said
local function timeOfDay()
    local minutes = minutesNow()
    local hour = minutes // 60
    if said ~= hour then
        said = hour
        lib.print.info(('crowds: game clock %02d:%02d'):format(hour, minutes % 60))
    end
    for _, t in ipairs(CROWDS.times) do
        if t.from < t.till and hour >= t.from and hour < t.till or t.from > t.till and (hour >= t.from or hour < t.till) then return t end
    end
    return CROWDS.times[#CROWDS.times]
end

local function between(range) return range and math.random(range[1], range[2]) or 0 end

local COUNTRY = { sandy = true, paleto = true }

-- `count` different people for an area, none of them in `met`. `rough`: % of them from the rough lists.
local function pick(area, side, count, met, rough)
    local out = {}
    for n = 1, count do
        local own = CROWDS.areas[area] or CROWDS.anywhere
        local model = math.random(100) <= (rough or 0) and anyoneFrom(CROWDS.rough[COUNTRY[area] and 'country' or 'city'], side, met)
        if not model then model = math.random(CROWDS.rareOneIn) == 1 and anyoneFrom(CROWDS.rare, side, met) end
        if not model and math.random(100) <= CROWDS.localShare then model = anyoneFrom(own, side, met) end
        model = model or anyoneFrom(CROWDS.anywhere, side, met) or anyoneFrom(own, side, met)
        if not model then
            for _, people in pairs(CROWDS.areas) do
                model = anyoneFrom(people, side, met)
                if model then break end
            end
        end
        if not model then break end
        met[model] = true
        out[n] = model
    end
    return out
end

local function areaOfStation(coords)
    local best, bestDist = 'city', math.huge
    for _, station in ipairs(Stations) do
        local dist = #(station.coords - vec3(coords.x, coords.y, coords.z))
        if dist < bestDist then best, bestDist = station.area or 'city', dist end
    end
    return best
end

-- ============================================
-- The trains
-- ============================================
local aboard = {}       -- [train id] = its people

AddEventHandler('Ehbw-Trains:deletedTrainEntity', function(id) aboard[id] = nil end)

-- The riders come from the area of the last station the train left.
function CrowdFor(id, track, node)
    local stations = track:hasStationInformation() and track:getStationInformation() or {}
    local passed, last      -- the last stop behind the train, and the last one on the loop
    for _, station in pairs(stations) do
        if station.node then
            if station.node <= node and (not passed or station.node > passed.node) then passed = station end
            if not last or station.node > last.node then last = station end
        end
    end
    local from = passed or last
    local met = {}
    for other, people in pairs(aboard) do
        if other ~= id then
            for _, model in ipairs(people) do met[model] = true end
        end
    end
    local now = timeOfDay()
    aboard[id] = pick(from and areaOfStation(from.coords) or 'city', 'train', SEATS, met, now.rough)
    return { seed = math.random(1, 0x3FFFFFFF), people = aboard[id], car = now.car, riders = now.riders and between(now.riders) }
end

-- ============================================
-- The platforms (client/platforms.lua)
-- ============================================
-- For every stop: spots to stand, beside the part of the platform where the cars come to stand.
-- The train's nose halts at the stop's node, so the spots run back from there.
local platforms = {}

-- Platforms measured on the spot, where the ground beside the track says too little. `from` is the
-- end nearest the stop, `to` the other end, both at the edge. `benches`: every bench on it.
local MEASURED = {
    -- Sandy Shores: only 7 inches above the rail (Damon 2026-12-27)
    ['0:4153'] = {
        from = vec3(1878.41, 3554.33, 37.82), to = vec3(1913.87, 3575.97, 37.82),
        bench = 'prop_bench_06',
        -- x, y, floor, and the way somebody on it faces; they stand back to back
        benches = { vec4(1877.82, 3558.27, 37.82, 30.0), vec4(1878.24, 3557.54, 37.82, 210.0),
            vec4(1883.05, 3561.29, 37.82, 30.0), vec4(1883.49, 3560.56, 37.82, 210.0),
            vec4(1888.27, 3564.31, 37.82, 30.0), vec4(1888.66, 3563.55, 37.82, 210.0),
            vec4(1892.11, 3566.64, 37.82, 120.0), vec4(1892.93, 3567.11, 37.82, 300.0) },
        -- inside the station: the same numbers for its chairs, the round bench and the ticket windows
        hall = {
            room = 'mainhall_1',
            chair = 'prompt_sandy_trainstation_sitting_chair',
            chairs = {
                vec4(1914.79, 3579.71, 37.82, 29.8), vec4(1917.19, 3581.09, 37.82, 29.8), vec4(1914.18, 3586.30, 37.82, 29.8),
                vec4(1911.80, 3584.94, 37.82, 29.8), vec4(1909.53, 3583.64, 37.82, 29.8), vec4(1909.98, 3582.77, 37.82, 209.8),
                vec4(1912.36, 3584.14, 37.82, 209.8), vec4(1914.63, 3585.44, 37.82, 209.8), vec4(1907.17, 3587.68, 37.82, 209.8),
                vec4(1909.54, 3589.04, 37.82, 209.8), vec4(1911.81, 3590.34, 37.82, 209.8),
            },
            round = 'prompt_sandy_train_circlar_bench',
            rounds = { vec4(1904.99, 3580.46, 37.82, 29.8) },
            clerk = 's_m_m_lsmetro_01', clerkRoom = 'backroom_2',
            windows = { vec4(1897.76, 3575.57, 37.82, 299.8), vec4(1896.23, 3578.25, 37.82, 299.8), vec4(1899.30, 3572.89, 37.82, 299.8) },
            guards = {
                { model = 's_m_m_security_01', at = vec4(1918.34, 3580.25, 37.82, 214.27), outside = true },
                { model = 's_m_m_armoured_02', at = vec4(1896.50, 3580.49, 37.82, 287.22) },
            },
        },
    },
}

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

local function spotsOn(line)
    local spots = {}
    local dx, dy = line.from.x - line.to.x, line.from.y - line.to.y
    local long = math.sqrt(dx * dx + dy * dy)
    dx, dy = dx / long, dy / long       -- the way the train travels; the platform is on its right
    local heading = math.deg(math.atan(dy, dx)) % 360.0
    for along = 1.5, long - 1.5, 3.0 do
        for _, back in ipairs({ 0.3, 1.5 }) do
            local a, b = along + (math.random() - 0.5), back + (math.random() - 0.5) * 0.5
            local x, y, free = line.from.x - dx * a + dy * b, line.from.y - dy * a - dx * b, true
            for _, bench in ipairs(line.benches) do
                local h, bx, by = math.rad(bench.w), x - bench.x, y - bench.y
                if math.abs(bx * math.cos(h) + by * math.sin(h)) < 1.5 and math.abs(by * math.cos(h) - bx * math.sin(h)) < 0.9 then free = false end
            end
            if free then spots[#spots + 1] = { x = x, y = y, z = line.from.z - 1.0, w = heading, out = 4.7 + b } end
        end
    end
    return spots
end

function AddPlatforms(trackIndex, track)
    if not track:hasStationInformation() then return end
    for _, station in pairs(track:getStationInformation()) do
        local key = station.node and trackIndex .. ':' .. station.node
        if key then
            local line = MEASURED[key]
            local spots = line and spotsOn(line) or spotsBeside(track, station.node, station.side or 1, trackIndex == 0 and RANGE.country or RANGE.metro)
            local mid = spots[#spots // 2 + 1]
            if mid then
                platforms[#platforms + 1] = { key = key, area = areaOfStation(station.coords),
                    centre = vec3(mid.x, mid.y, mid.z + 1.0), below = trackIndex == 3, spots = spots,
                    floor = line and line.from.z, bench = line and line.bench, benches = line and line.benches, hall = line and line.hall }
            end
        end
    end
end

lib.callback.register('dps_trains:platforms', function() return platforms end)

-- New people on every platform nobody is near. Returns true when any changed.
function RefreshPlatforms(crowds, where, all)
    local changed, now = false, timeOfDay()
    for _, stop in ipairs(platforms) do
        local seen = false
        for i = 1, #where do
            if #(where[i] - stop.centre) < UNSEEN then seen = true break end
        end
        local old = crowds[stop.key]
        if not old or not seen and (all or old.time ~= now.name) then
            local met = {}
            for _, other in ipairs(platforms) do
                if other ~= stop and crowds[other.key] and #(other.centre - stop.centre) < CLOSE then
                    for _, model in ipairs(crowds[other.key].people) do met[model] = true end
                end
            end
            -- how many: `people` holds the ones on their feet first, then the benches, then inside
            local many = stop.benches and now.seated or now
            local crowd = { seed = math.random(1, 0x3FFFFFFF), time = now.name, stand = between(many.stand),
                bench = stop.benches and between(many.bench) or 0, hall = stop.hall and between(many.hall) or 0 }
            crowd.people = pick(stop.area, 'platform', crowd.stand + crowd.bench + crowd.hall, met, now.rough)
            crowds[stop.key] = crowd
            GlobalState['platformCrowd:' .. stop.key] = crowds[stop.key]    -- one each: small enough to send
            changed = true
        end
    end
    return changed
end

CreateThread(function()
    local crowds, turn = {}, 0
    while true do
        local where = {}
        for _, player in ipairs(GetPlayers()) do where[#where + 1] = GetEntityCoords(GetPlayerPed(player)) end
        RefreshPlatforms(crowds, where, turn % 10 == 0)     -- everybody new every five minutes
        turn = #platforms > 0 and turn + 1 or 0
        Wait(#platforms > 0 and 30000 or 2000)
    end
end)
