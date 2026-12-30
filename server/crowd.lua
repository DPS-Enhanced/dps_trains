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
-- The time players see, in minutes, /noon and /time included: dps_core keeps the clock.
local function minutesNow() return exports.dps_core:GameMinutes() % 1440 end

local said
local function timeOfDay(area, key)
    local minutes = minutesNow()
    local hour = minutes // 60
    if said ~= hour then
        said = hour
        lib.print.info(('crowds: game clock %02d:%02d'):format(hour, minutes % 60))
    end
    local times = CROWDS.stopTimes[CROWDS.sameHours[key] or key] or CROWDS.areaTimes[area] or CROWDS.times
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
        local model = hard < (most or count) and math.random(100) <= (rough or 0) and (anyoneFrom(CROWDS.rough[COUNTRY[area] and 'country' or 'city'], side, met)
            or not COUNTRY[area] and anyoneFrom(CROWDS.rough.country, side, met))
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

-- The names for inside, in a new order; members of one crew side by side, so that they stand together.
local CREWS = { 'balla', 'fam', 'kor', 'chi', 'arm', 'mex', 'azteca', 'salva', 'strpunk', 'vagos', 'lost' }
local function mixHall(crowd)
    local first, alone, crews = crowd.stand + crowd.bench, {}, {}
    for n = first + 1, #crowd.people do
        local model, crew = crowd.people[n], nil
        for _, name in ipairs(CREWS) do
            if model:find('^g_') and model:find('_' .. name) then crew = name break end
        end
        local list = alone
        if crew then
            crews[crew] = crews[crew] or {}
            list = crews[crew]
        end
        list[#list + 1] = model
    end
    local out = shuffled(alone)
    for _, name in ipairs(CREWS) do
        for _, model in ipairs(crews[name] or {}) do out[#out + 1] = model end
    end
    for n, model in ipairs(out) do crowd.people[first + n] = model end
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

-- Stations where nobody waits, with one employee: the one at the ticket window or information desk.
local NOBODY_WAITS = { ['0:4153'] = true, ['0:2925'] = true, ['0:2357'] = true }     -- Sandy Shores, Downtown Los Santos both ways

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
            -- one by the doors inside, one outside facing the platform
            guards = {
                { model = 's_m_m_security_01', at = vec4(169.59, 6369.39, 30.59, 29.2) },
                { model = 's_m_m_armoured_02', at = vec4(171.11, 6365.43, 30.59, 209.2), outside = true },
            },
            -- the way people walk: points, and which ones have a free line between them
            points = {
                wsw = vec2(157.70, 6364.02), sw = vec2(160.95, 6365.83), w1 = vec2(163.03, 6366.99), s = vec2(166.78, 6369.09), s1 = vec2(170.19, 6370.99),
                se = vec2(171.58, 6371.77), sf = vec2(175.51, 6373.96), e = vec2(168.61, 6377.09), f = vec2(172.54, 6379.29), wnw = vec2(151.56, 6375.03),
                nw = vec2(154.81, 6376.84), n1 = vec2(156.89, 6378.00), n = vec2(160.64, 6380.09), n2 = vec2(164.05, 6381.99), ne = vec2(165.45, 6382.77),
                nf = vec2(169.38, 6384.96),
            },
            links = { { 'wsw', 'sw' }, { 'sw', 'w1' }, { 'w1', 's' }, { 's', 's1' }, { 's1', 'se' }, { 'se', 'sf' }, { 'se', 'e' }, { 'e', 'ne' }, { 'sf', 'f' }, { 'f', 'nf' },
                { 'wnw', 'nw' }, { 'nw', 'n1' }, { 'n1', 'n' }, { 'n', 'n2' }, { 'n2', 'ne' }, { 'ne', 'nf' } },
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

    -- Los Santos, northbound: its platform is on the left of the train
    ['0:2925'] = {
        bench = 'prop_bench_06',
        benches = { vec4(718.24, -527.85, 26.41, 234.9), vec4(722.95, -521.31, 26.57, 234.2), vec4(709.17, -541.54, 26.09, 237.4), vec4(704.67, -548.70, 25.92, 238.7),
            vec4(700.65, -555.51, 25.76, 240.2), vec4(696.69, -562.59, 25.60, 241.3), vec4(692.85, -569.76, 25.44, 242.2), vec4(689.19, -577.09, 25.28, 243.5),
            vec4(682.15, -592.31, 25.07, 245.8), vec4(679.15, -599.66, 25.07, 247.8), vec4(676.34, -607.12, 25.07, 249.6), vec4(685.61, -584.50, 25.12, 244.6),
            vec4(713.46, -534.85, 26.25, 236.5) },
    },
    -- Los Santos, southbound, with the hall: two floors, tickets and customer service on the lower one.
    -- Places are read from the station's map files; the benches outside were tagged by Damon.
    ['0:2357'] = {
        bench = 'prop_bench_06',
        benches = { vec4(731.20, -537.30, 26.41, 55.0), vec4(731.79, -537.71, 26.41, 235.0), vec4(735.94, -530.71, 26.57, 52.6), vec4(736.52, -531.15, 26.57, 232.6),
            vec4(726.80, -543.78, 26.24, 57.0), vec4(727.40, -544.17, 26.25, 237.0), vec4(722.69, -550.27, 26.09, 57.9), vec4(723.30, -550.65, 26.09, 237.9),
            vec4(718.64, -556.98, 25.93, 59.2), vec4(719.26, -557.35, 25.93, 239.2), vec4(714.62, -563.63, 25.77, 60.8), vec4(715.26, -563.99, 25.77, 240.8),
            vec4(710.77, -570.46, 25.60, 61.6), vec4(711.40, -570.81, 25.60, 241.6), vec4(707.10, -577.30, 25.44, 62.6), vec4(707.74, -577.63, 25.44, 242.6),
            vec4(703.53, -584.29, 25.28, 63.3), vec4(704.18, -584.62, 25.28, 243.3), vec4(700.13, -591.21, 25.12, 65.8), vec4(700.79, -591.50, 25.12, 245.8),
            vec4(696.96, -598.33, 25.07, 65.8), vec4(697.62, -598.62, 25.07, 245.8), vec4(694.04, -605.52, 25.07, 68.4), vec4(694.71, -605.79, 25.07, 248.4),
            vec4(691.30, -612.81, 25.07, 71.1), vec4(691.98, -613.04, 25.07, 251.1), vec4(719.59, -565.62, 25.17, 239.4), vec4(725.70, -555.67, 25.43, 238.5),
            vec4(728.71, -550.66, 25.54, 237.6), vec4(735.05, -541.45, 25.78, 236.4) },
        hall = {
            room = 'room01_trainstation',
            middle = vec3(749.00, -555.00, 26.94),
            chair = 'prop_bench_06',
            chairs = { vec4(757.99, -575.16, 32.64, 90.0), vec4(753.65, -543.21, 32.64, 90.0), vec4(753.65, -549.96, 32.64, 90.0), vec4(757.99, -553.91, 32.64, 90.0),
                vec4(750.19, -557.10, 32.64, 270.0), vec4(750.19, -563.41, 32.64, 270.0), vec4(754.35, -543.21, 32.64, 270.0), vec4(750.19, -549.98, 32.64, 270.0),
                vec4(750.19, -571.98, 32.64, 270.0), vec4(754.35, -549.96, 32.64, 270.0), vec4(750.19, -543.23, 32.64, 270.0), vec4(757.99, -549.42, 32.64, 90.0),
                vec4(753.65, -563.39, 32.64, 90.0), vec4(750.19, -535.52, 32.64, 270.0), vec4(757.99, -544.98, 32.64, 90.0), vec4(754.35, -563.39, 32.64, 270.0),
                vec4(757.99, -561.96, 32.64, 90.0), vec4(757.99, -540.63, 32.64, 90.0), vec4(753.65, -571.96, 32.64, 90.0), vec4(757.99, -566.50, 32.64, 90.0),
                vec4(753.65, -535.54, 32.64, 90.0), vec4(754.35, -571.96, 32.64, 270.0), vec4(757.99, -570.84, 32.64, 90.0), vec4(754.35, -535.54, 32.64, 270.0),
                vec4(742.26, -557.29, 26.94, 268.3), vec4(742.12, -561.73, 26.94, 268.1), vec4(742.00, -566.13, 26.94, 268.3), vec4(741.87, -570.54, 26.94, 268.3),
                vec4(742.60, -544.74, 26.94, 268.1), vec4(742.75, -540.35, 26.94, 268.1), vec4(742.87, -536.00, 26.94, 268.3), vec4(742.49, -549.12, 26.94, 268.1) },
            info = { model = 's_m_m_lsmetro_01', chair = vec4(751.86, -553.89, 26.94, 89.0) },
            -- one inside by the platform doors, one outside them
            guards = {
                { model = 's_m_m_security_01', at = vec4(744.19, -550.84, 26.94, 262.0) },
                { model = 's_m_m_armoured_02', at = vec4(739.59, -550.64, 25.96, 90.0), outside = true },
            },
            points = {
                w1 = vec2(744.49, -570.44), w3 = vec2(744.49, -557.64), a1 = vec2(748.69, -570.44), a2 = vec2(748.69, -566.94), a3 = vec2(748.69, -563.94),
                a4 = vec2(748.69, -557.64), a5 = vec2(748.69, -553.34), a6 = vec2(748.69, -549.04), a7 = vec2(748.69, -542.04), a8 = vec2(748.69, -535.04),
                b1 = vec2(752.99, -570.44), b2 = vec2(752.99, -566.94), b3 = vec2(752.99, -563.94), b4 = vec2(752.99, -557.64), b5 = vec2(753.29, -549.04),
                b6 = vec2(753.29, -542.04), b7 = vec2(753.29, -535.04),
            },
            links = { { 'w1', 'a1' }, { 'w3', 'a4' }, { 'a1', 'a2' }, { 'a2', 'a3' }, { 'a3', 'a4' }, { 'a4', 'a5' }, { 'a5', 'a6' },
                { 'a6', 'a7' }, { 'a7', 'a8' }, { 'b1', 'b2' }, { 'b2', 'b3' }, { 'b3', 'b4' }, { 'b5', 'b6' }, { 'b6', 'b7' },
                { 'a1', 'b1' }, { 'a4', 'b4' }, { 'a6', 'b5' }, { 'a8', 'b7' } },
            homes = {
                { point = 'a1', at = vec4(747.09, -572.14, 26.94, 0.0), board = { point = 'b2', at = vec4(754.39, -569.24, 26.94, 285.0) },
                    tickets = { { point = 'a2', at = vec4(749.80, -566.94, 26.94, 270.0) }, { point = 'a2', at = vec4(749.80, -565.80, 26.94, 270.0) } } },
                { point = 'a3', at = vec4(746.89, -564.74, 26.94, 270.0), board = { point = 'a2', at = vec4(747.49, -567.54, 26.94, 142.0) },
                    tickets = { { point = 'a3', at = vec4(749.80, -564.66, 26.94, 270.0) }, { point = 'a3', at = vec4(749.80, -563.64, 26.94, 270.0) } } },
                { point = 'a4', at = vec4(746.79, -558.94, 26.94, 200.0), board = { point = 'a6', at = vec4(747.29, -547.74, 26.94, 23.0) },
                    tickets = { { point = 'a3', at = vec4(749.80, -562.51, 26.94, 270.0) }, { point = 'a3', at = vec4(749.80, -561.37, 26.94, 270.0) } },
                    extra = { place = { point = 'b5', at = vec4(754.24, -546.34, 26.94, 270.0) }, ms = 12000, act = 'buttons' } },
                { point = 'b1', at = vec4(754.39, -572.24, 26.94, 60.0), board = { point = 'b2', at = vec4(754.39, -568.14, 26.94, 270.0) },
                    tickets = { { point = 'b2', at = vec4(751.96, -566.94, 26.94, 90.0) }, { point = 'b2', at = vec4(751.96, -565.80, 26.94, 90.0) } } },
                { point = 'b3', at = vec4(754.59, -562.74, 26.94, 90.0), board = { point = 'b2', at = vec4(754.39, -567.04, 26.94, 255.0) },
                    tickets = { { point = 'b3', at = vec4(751.96, -564.66, 26.94, 90.0) }, { point = 'b3', at = vec4(751.96, -563.64, 26.94, 90.0) } },
                    extra = { place = { point = 'b6', at = vec4(754.24, -545.04, 26.94, 270.0) }, ms = 12000, act = 'buttons' } },
                { point = 'b4', at = vec4(754.29, -558.34, 26.94, 120.0), board = { point = 'b6', at = vec4(753.99, -540.04, 26.94, 282.0) },
                    tickets = { { point = 'b3', at = vec4(751.96, -562.51, 26.94, 90.0) }, { point = 'b3', at = vec4(751.96, -561.37, 26.94, 90.0) } },
                    extra = { place = { point = 'b6', at = vec4(754.34, -537.98, 26.94, 270.0) }, ms = 12000, act = 'buttons', after = 'coffee' } },
            },
            walkers = {
                { kind = 'cleaner', model = 's_m_m_janitor', stops = {
                    { place = { point = 'b7', at = vec4(754.69, -534.34, 26.94, 110.0) }, role = 'cleaner', from = 12000, to = 20000 },
                    { place = { point = 'w1', at = vec4(744.69, -572.24, 26.94, 20.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'a8', at = vec4(749.29, -533.74, 26.94, 180.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'b1', at = vec4(751.69, -572.64, 26.94, 10.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'a6', at = vec4(749.79, -547.94, 26.94, 200.0) }, role = 'sweeper', from = 22000, to = 36000 },
                    { place = { point = 'w3', at = vec4(744.69, -557.54, 26.94, 300.0) }, role = 'sweeper', from = 22000, to = 36000 },
                } },
            },
            -- people on their feet: two who talk (and one who listens), or somebody alone
            groups = {
                { vec4(745.89, -561.34, 26.94, 270.0), vec4(746.89, -561.34, 26.94, 90.0), vec4(746.39, -560.44, 26.94, 180.0) },
                { vec4(744.39, -543.34, 26.94, 0.0), vec4(744.39, -542.34, 26.94, 180.0) },
                { vec4(750.29, -533.34, 26.94, 270.0), vec4(751.19, -533.34, 26.94, 90.0) },
                { vec4(752.09, -530.94, 32.64, 270.0), vec4(753.09, -530.94, 32.64, 90.0), vec4(752.59, -530.04, 32.64, 180.0) },
                { vec4(752.09, -557.94, 32.64, 270.0), vec4(753.09, -557.94, 32.64, 90.0) },
                { vec4(747.09, -533.34, 26.94, 190.0) },
                { vec4(744.49, -565.44, 26.94, 270.0) },
                { vec4(750.99, -569.54, 32.64, 90.0) },
                { vec4(750.89, -540.94, 32.64, 90.0) },
                { vec4(756.09, -554.94, 32.64, 120.0) },
            },
        },
    },
}

-- Halls the game's own people must stay out of, corner to corner, where the stop has no `hall` yet.
local LOS_SANTOS = { low = vec3(741.1, -578.8, 26.9), high = vec3(758.6, -528.8, 37.5) }
local BUILDINGS = { ['0:2357'] = LOS_SANTOS, ['0:2925'] = LOS_SANTOS }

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
            if NOBODY_WAITS[key] and line and line.hall then line.hall.guards, line.hall.walkers = nil, {} end
            local spots = line and line.from and spotsOn(line) or spotsBeside(track, station.node, station.side or 1, trackIndex == 0 and RANGE.country or RANGE.metro)
            local mid = spots[#spots // 2 + 1]
            if mid then
                platforms[#platforms + 1] = { key = key, area = areaOfStation(station.coords),
                    centre = vec3(mid.x, mid.y, mid.z + 1.0), below = trackIndex == 3, spots = spots,
                    floor = line and line.from and line.from.z, bench = line and line.bench, benches = line and line.benches, hall = line and line.hall,
                    building = BUILDINGS[key] }
            end
        end
    end
end

lib.callback.register('dps_trains:platforms', function() return platforms end)

-- New people on every platform nobody is near. Returns true when any changed.
function RefreshPlatforms(crowds, where, all)
    local changed = false
    for _, stop in ipairs(platforms) do
        local now, seen = timeOfDay(stop.area, stop.key), false
        for i = 1, #where do
            if #(where[i] - stop.centre) < UNSEEN then seen = true break end
        end
        local old = crowds[stop.key]
        if not old or not seen and (all or old.time ~= now.name) then
            local met = {}
            for _, other in ipairs(platforms) do
                -- nobody who waits looks like the staff, here or at a stop close by
                local hall = #(other.centre - stop.centre) < CLOSE and other.hall
                if hall then
                    for _, w in ipairs(hall.walkers or {}) do met[w.model] = true end
                    for _, g in ipairs(hall.guards or {}) do met[g.model] = true end
                    if hall.info then met[hall.info.model] = true end
                    if hall.clerk then met[hall.clerk] = true end
                end
                if other ~= stop and crowds[other.key] and #(other.centre - stop.centre) < CLOSE then
                    for _, model in ipairs(crowds[other.key].people) do met[model] = true end
                end
            end
            -- how many: `people` holds the ones on their feet first, then the benches, then inside
            local many = stop.benches and now.seated or now
            local crowd = { seed = math.random(1, 0x3FFFFFFF), time = now.name, stand = between(many.stand),
                bench = stop.benches and between(many.bench) or 0, hall = stop.hall and between(many.hall) or 0 }
            if NOBODY_WAITS[stop.key] then crowd.stand, crowd.bench, crowd.hall = 0, 0, 0 end
            local own = crowd.hall > 0 and CROWDS.ours[stop.key] or {}
            local some = math.min(#own, 2)
            crowd.people = pick(stop.area, 'platform', crowd.stand + crowd.bench + crowd.hall - some, met, now.rough, now.roughMost)
            local list = shuffled(own)
            for n = 1, some do crowd.people[#crowd.people + 1] = list[n] end
            mixHall(crowd)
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
