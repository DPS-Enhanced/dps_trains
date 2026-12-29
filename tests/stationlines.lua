-- lua5.4 tests/stationlines.lua   (from the resource folder)
vec3 = function(x, y, z) return setmetatable({ x = x, y = y, z = z }, { __sub = function(a, b) return vec3(a.x - b.x, a.y - b.y, a.z - b.z) end, __len = function(a) return math.sqrt(a.x ^ 2 + a.y ^ 2 + a.z ^ 2) end }) end
vec = vec3
local bad = 0
local function check(what, ok) if not ok then bad = bad + 1 end print((ok and 'PASS ' or 'FAIL ') .. what) end
dofile('shared/stationlines.lua')
local function words(...) local l = StationLines.Build(...) return l and table.concat(l, ' '):gsub('pa_', '') or 'nil' end
check('five minutes at Paleto', words(659, 'soon', 5) == 'intro_chime train to dest_los_santos is_arriving in num_5 minutes')
check('track two in Los Santos', words(2925, 'arriving') == 'intro_chime train to dest_paleto_bay via dest_sandy_shores is_arriving on_track num_2')
check('Sandy names no track', words(4153, 'arriving') == 'intro_chime train to dest_paleto_bay is_arriving')
check('the end of the line says so', words(2357, 'arrived') == 'intro_chime train to dest_los_santos has_arrived station_los_santos_track_1')
check('nothing leaves for Los Santos from Los Santos', words(2357, 'departed') == 'nil')
check('never "one minutes"', words(659, 'soon', 1) == 'nil')
check('unknown stop', words(1, 'soon', 5) == 'nil')
local all = true
for node in pairs(StationLines.stops) do for _, k in ipairs({ 'soon', 'arriving', 'arrived', 'departed' }) do
    for _, clip in ipairs(StationLines.Build(node, k, 5) or {}) do if not StationLines.Gap(clip) then all = false print(clip) end end
end end
check('every clip has its length', all)

-- One lap of a train on the real track, with somebody at every station.
local clock, sent, resource = 0, {}, 'started'
GetGameTimer = function() return clock end
GetResourceState = function() return resource end
GetPlayers = function() return { '1', '2', '3', '4' } end
local where = { ['1'] = vec3(200.0, 6366.0, 32.0), ['2'] = vec3(717.0, -560.0, 26.0), ['3'] = vec3(1890.0, 3562.0, 38.0), ['4'] = vec3(0.0, 0.0, 70.0) }
GetPlayerPed = function(id) return tonumber(id) end
GetPlayerRoutingBucket = function() return 0 end
GetEntityCoords = function(ped) return where[tostring(ped)] end
TriggerClientEvent = function(_, id, node, kind, min) sent[#sent + 1] = { t = clock / 1000, id = id, node = node, kind = kind, min = min } end
lib = { print = { info = function() end } }
require = function() return { general = { stationDwellTime = 30000 } } end
DPS_ZoneSpeed = function(_, n) return n >= 2260 and n <= 3000 and 15.6 or 29.5 end
local data = dofile('data/tracks-0.lua').nodes
tracks = { [0] = { numNodes = #data, getNodeCoords = function(_, i) return data[i] end } }
dofile('server/stationpa.lua')
local train = { id = 7, trackIndex = 0, stopsAtStation = true, currentNode = 100, private = {}, GetGhostDebug = function() return nil, false end }
local freight = { id = 8, trackIndex = 0, stopsAtStation = false, currentNode = 600, private = {}, GetGhostDebug = function() end }
local reached, served, budget = {}, nil, 0   -- what is left of a second is kept, or the train runs fast
for _ = 1, 1500 do
    clock = clock + 1000
    if train.private.dwellUntil and clock >= train.private.dwellUntil then train.private.dwellUntil = nil end
    if not train.private.dwellUntil then
        budget = budget + DPS_ZoneSpeed(0, train.currentNode)
        while budget > 0 do
            local n = train.currentNode % #data + 1
            budget = budget - #(data[n] - data[train.currentNode])
            train.currentNode = n
            if StationLines.stops[n] and served ~= n then served, budget = n, 0 reached[n] = reached[n] or clock / 1000 train.private.dwellUntil = clock + 42000 break end
        end
    end
    DPS_StationSpeakers({ train, freight })
end
local function first(node, kind, min) for _, s in ipairs(sent) do if s.node == node and s.kind == kind and s.min == min then return s end end end
for node, at in pairs(reached) do
    local a, two = first(node, 'arriving'), first(node, 'soon', 2)
    check(('stop %d: arriving is said before it stands there'):format(node), a and a.t < at)
    if two and two.t < at then check(('stop %d: "2 minutes" is true within 15 s (%d s)'):format(node, at - two.t), math.abs(at - two.t - 120) <= 15) end
end
check('five minutes is said at Sandy', first(4153, 'soon', 5) ~= nil)
check('it leaves Paleto once a lap', first(659, 'departed') ~= nil)
check('the end of the line is said', first(2357, 'arrived') ~= nil)
local far, overlap, free = false, false, {}
for _, s in ipairs(sent) do
    if s.id == 4 then far = true end
    local hall = StationLines.stops[s.node].hall
    if free[hall] and s.t < free[hall] then overlap = true end
    free[hall] = s.t + StationLines.Length(StationLines.Build(s.node, s.kind, s.min)) / 1000
end
check('nobody far away gets a line', not far)
check('one hall never talks over itself', not overlap)
local n = #sent resource = 'missing'; train.currentNode = 640; DPS_StationSpeakers({ train }); DPS_StationSpeakers({ train })
check('silent without prompt_audio', #sent == n)
for _, s in ipairs(sent) do if s.t < 1150 then print(('  %4d s  stop %d  %s %s'):format(s.t, s.node, s.kind, s.min or '')) end end
print(bad == 0 and 'ALL PASS' or bad .. ' FAILED') os.exit(bad == 0)
