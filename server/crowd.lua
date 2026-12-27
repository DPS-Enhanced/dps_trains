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
local function timeOfDay(area)
    local minutes = minutesNow()
    local hour = minutes // 60
    if said ~= hour then
        said = hour
        lib.print.info(('crowds: game clock %02d:%02d'):format(hour, minutes % 60))
    end
    local times = CROWDS.areaTimes[area] or CROWDS.times
    for _, t in ipairs(times) do
        if t.from < t.till and hour >= t.from and hour < t.till or t.from > t.till and (hour >= t.from or hour < t.till) then return t end
    end
    return times[#times]
end

local function between(range) return range and math.random(range[1], range[2]) or 0 end

local COUNTRY = { sandy = true, paleto = true }

-- `count` different people for an area, none of them in `met`. `rough`: % of them from the rough
-- lists, `most` of those at the most.
local function pick(area, side, count, met, rough, most)
    local out, hard = {}, 0
    for n = 1, count do
        local own = CROWDS.areas[area] or CROWDS.anywhere
        local model = hard < (most or count) and math.random(100) <= (rough or 0) and anyoneFrom(CROWDS.rough[COUNTRY[area] and 'country' or 'city'], side, met)
        if model then hard = hard + 1 end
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
    -- Paleto Bay: the spots beside the track are fine; benches, hall and places are read from the
    -- station's map files
    ['0:659'] = {
        bench = 'prop_bench_06',
        benches = { vec4(180.27, 6347.86, 31.37, 30.0), vec4(187.20, 6351.84, 31.37, 30.0), vec4(194.63, 6356.07, 31.37, 30.0), vec4(202.07, 6360.29, 31.37, 30.0), vec4(209.54, 6364.47, 31.36, 30.0),
            vec4(216.99, 6368.68, 31.36, 30.0), vec4(223.70, 6372.38, 31.37, 30.0), vec4(174.72, 6358.82, 31.34, 210.0), vec4(181.31, 6362.56, 31.35, 210.0), vec4(188.73, 6366.80, 31.35, 210.0),
            vec4(196.17, 6371.03, 31.37, 210.0), vec4(203.60, 6375.27, 31.37, 210.0), vec4(211.03, 6379.52, 31.37, 210.0), vec4(217.71, 6383.31, 31.33, 210.0), vec4(174.37, 6359.43, 31.33, 30.0),
            vec4(180.96, 6363.18, 31.35, 30.0), vec4(188.38, 6367.42, 31.35, 30.0), vec4(195.82, 6371.65, 31.36, 30.0), vec4(203.25, 6375.89, 31.36, 30.0), vec4(210.68, 6380.13, 31.36, 30.0), vec4(217.36, 6383.93, 31.33, 30.0) },
        hall = {
            room = 'room01_trainstation',
            middle = vec3(163.71, 6374.59, 30.59),
            chair = 'prop_bench_06',
            chairs = { vec4(158.82, 6361.91, 30.59, 29.2), vec4(177.07, 6372.09, 30.59, 29.2), vec4(155.17, 6362.09, 30.59, 299.2), vec4(178.78, 6375.27, 30.59, 119.2), vec4(151.81, 6367.72, 30.59, 299.2),
                vec4(175.84, 6381.13, 30.59, 119.2), vec4(148.79, 6373.54, 30.59, 299.2), vec4(172.40, 6386.71, 30.59, 119.2), vec4(150.55, 6376.74, 30.59, 209.2), vec4(168.80, 6386.92, 30.59, 209.2) },
            -- customer service, in the round desk (Damon 2026-12-27); tickets come from the machines
            info = { model = 's_m_m_lsmetro_01', chair = vec4(162.70, 6373.91, 30.59, 109.2) },
            -- the way people walk: points, and which ones have a free line between them
            points = {
                wsw = vec2(157.70, 6364.02), sw = vec2(160.95, 6365.83), w1 = vec2(163.03, 6366.99), s = vec2(166.78, 6369.09), s1 = vec2(170.19, 6370.99),
                se = vec2(171.58, 6371.77), sf = vec2(175.51, 6373.96), e = vec2(168.61, 6377.09), f = vec2(172.54, 6379.29), wnw = vec2(151.56, 6375.03),
                nw = vec2(154.81, 6376.84), n1 = vec2(156.89, 6378.00), n = vec2(160.64, 6380.09), n2 = vec2(164.05, 6381.99), ne = vec2(165.45, 6382.77),
                nf = vec2(169.38, 6384.96), ds = vec2(168.27, 6367.75), dso = vec2(169.25, 6366.00), so = vec2(169.83, 6364.95),
            },
            links = { { 'wsw', 'sw' }, { 'sw', 'w1' }, { 'w1', 's' }, { 's', 's1' }, { 's1', 'se' }, { 'se', 'sf' }, { 'se', 'e' }, { 'e', 'ne' }, { 'sf', 'f' }, { 'f', 'nf' },
                { 'wnw', 'nw' }, { 'nw', 'n1' }, { 'n1', 'n' }, { 'n', 'n2' }, { 'n2', 'ne' }, { 'ne', 'nf' }, { 's', 'ds' }, { 'ds', 'dso' }, { 'dso', 'so' } },
            -- where travellers wait, each with machines and a spot to read the board of their own
            homes = {
                { point = 'w1', at = vec4(163.46, 6366.21, 30.59, 29.2), board = { point = 's', at = vec4(164.25, 6368.70, 30.59, 11.2) },
                    tickets = { { point = 'e', at = vec4(170.80, 6375.13, 30.59, 299.2) }, { point = 'e', at = vec4(168.64, 6379.00, 30.59, 299.2) }, { point = 'f', at = vec4(171.59, 6378.17, 30.59, 119.2) } },
                    extra = { place = { point = 'sw', at = vec4(161.39, 6365.05, 30.59, 209.2) }, ms = 12000, act = 'buttons', after = 'coffee' } },
                { point = 's1', at = vec4(170.63, 6370.20, 30.59, 29.2), board = { point = 's', at = vec4(168.44, 6371.04, 30.59, 47.2) },
                    tickets = { { point = 'e', at = vec4(170.25, 6376.12, 30.59, 299.2) }, { point = 'e', at = vec4(168.08, 6379.99, 30.59, 299.2) }, { point = 'f', at = vec4(171.09, 6379.06, 30.59, 119.2) } },
                    extra = { place = { point = 'se', at = vec4(173.10, 6371.47, 30.59, 209.2) }, ms = 27000, act = 'machine' } },
                { point = 'n1', at = vec4(156.50, 6378.70, 30.59, 209.2), board = { point = 'n', at = vec4(158.99, 6378.14, 30.59, 227.2) },
                    tickets = { { point = 'e', at = vec4(169.69, 6377.11, 30.59, 299.2) }, { point = 'f', at = vec4(172.69, 6376.19, 30.59, 119.2) }, { point = 'f', at = vec4(170.53, 6380.06, 30.59, 119.2) } } },
                { point = 'n2', at = vec4(163.66, 6382.69, 30.59, 209.2), board = { point = 'n', at = vec4(163.18, 6380.48, 30.59, 191.2) },
                    tickets = { { point = 'e', at = vec4(169.19, 6378.00, 30.59, 299.2) }, { point = 'f', at = vec4(172.14, 6377.17, 30.59, 119.2) }, { point = 'f', at = vec4(169.98, 6381.05, 30.59, 119.2) } } },
            },
            walkers = {
                { kind = 'guard', model = 's_m_m_security_01', stops = {
                    { place = { point = 's', at = vec4(169.59, 6369.39, 30.59, 29.2) }, role = 'guard', from = 20000, to = 38000 },
                    { place = { point = 'n', at = vec4(157.89, 6379.70, 30.59, 209.2) }, role = 'guard', from = 20000, to = 38000 },
                    { place = { point = 'f', at = vec4(172.76, 6381.36, 30.59, 119.2) }, role = 'guard', from = 20000, to = 38000 },
                    { place = { point = 'wsw', at = vec4(156.65, 6363.44, 30.59, 299.2) }, role = 'guard', from = 20000, to = 38000 },
                    { place = { point = 'so', at = vec4(171.11, 6365.43, 30.59, 209.2) }, role = 'guard', from = 20000, to = 38000 },
                } },
                { kind = 'cleaner', model = 's_m_m_janitor', stops = {
                    { place = { point = 'f', at = vec4(173.58, 6380.09, 30.59, 119.2) }, role = 'cleaner', from = 12000, to = 20000 },
                    { place = { point = 'wsw', at = vec4(158.73, 6365.05, 30.59, 70.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'wnw', at = vec4(152.93, 6375.45, 30.59, 250.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'sf', at = vec4(175.37, 6374.22, 30.59, 20.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'f', at = vec4(170.74, 6382.52, 30.59, 160.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'ne', at = vec4(164.68, 6382.92, 30.59, 300.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'w1', at = vec4(164.01, 6367.89, 30.59, 340.0) }, role = 'sweeper', from = 22000, to = 36000 },
                } },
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
            local spots = line and line.from and spotsOn(line) or spotsBeside(track, station.node, station.side or 1, trackIndex == 0 and RANGE.country or RANGE.metro)
            local mid = spots[#spots // 2 + 1]
            if mid then
                platforms[#platforms + 1] = { key = key, area = areaOfStation(station.coords),
                    centre = vec3(mid.x, mid.y, mid.z + 1.0), below = trackIndex == 3, spots = spots,
                    floor = line and line.from and line.from.z, bench = line and line.bench, benches = line and line.benches, hall = line and line.hall }
            end
        end
    end
end

lib.callback.register('dps_trains:platforms', function() return platforms end)

-- New people on every platform nobody is near. Returns true when any changed.
function RefreshPlatforms(crowds, where, all)
    local changed = false
    for _, stop in ipairs(platforms) do
        local now, seen = timeOfDay(stop.area), false
        for i = 1, #where do
            if #(where[i] - stop.centre) < UNSEEN then seen = true break end
        end
        local old = crowds[stop.key]
        if not old or not seen and (all or old.time ~= now.name) then
            local met = {}
            -- nobody who waits looks like the staff
            for _, w in ipairs(stop.hall and stop.hall.walkers or {}) do met[w.model] = true end
            for _, other in ipairs(platforms) do
                if other ~= stop and crowds[other.key] and #(other.centre - stop.centre) < CLOSE then
                    for _, model in ipairs(crowds[other.key].people) do met[model] = true end
                end
            end
            -- how many: `people` holds the ones on their feet first, then the benches, then inside
            local many = stop.benches and now.seated or now
            local crowd = { seed = math.random(1, 0x3FFFFFFF), time = now.name, stand = between(many.stand),
                bench = stop.benches and between(many.bench) or 0, hall = stop.hall and between(many.hall) or 0 }
            crowd.people = pick(stop.area, 'platform', crowd.stand + crowd.bench + crowd.hall, met, now.rough, now.roughMost)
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
