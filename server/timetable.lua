-- SERVER. Keeps the trains on the big loop apart in TIME (DPS 2026-12-30).
--
-- The spacing used to count track nodes. Nodes say nothing about the slow city stretch or the stops, so
-- half the nodes was not half the trip. Here each node has its time on a lap: running time at line speed,
-- plus what every stop before it costs. Passenger trains hold half a lap from each other by waiting
-- longer or shorter at stations. The freight runs at the pace that keeps it in the middle of its gap
-- between two passenger trains, and makes up the rest at its own stops (config.stops in configs/freight.lua).

local TRACK = 0
local STOP_EXTRA = 25.0             -- seconds a stop costs on top of its dwell: braking and pulling away
local SHORTEST, LONGEST = 20.0, 90.0    -- seconds at a station; long enough to board, short enough to wait
local SLOWEST = 0.5                 -- the freight's lowest share of line speed

local config = lib.require 'config'
local at                            -- at[node] = seconds into the lap
local metres                        -- metres[node] = metres into the lap
local isStop = {}
local freight = {}                  -- train id -> { stop, since, left }: the stop it stands at or is leaving
local lap, running, length = 0.0, 0.0, 0.0

local function dwellSeconds() return (config.general.stationDwellTime or 30000) / 1000 end

local function freightStops() return #(config.freight and config.freight.stops or {}) end

local function build()
    local track = tracks and tracks[TRACK]
    if not track or not track.numNodes then return false end
    local skip = (config.general.skipStations or {})[TRACK] or {}
    for _, station in ipairs(track:getStationInformation() or {}) do
        if station.node and not skip[station.node] then isStop[station.node] = true end
    end

    local list, along, now, prev = { 0.0 }, { 0.0 }, 0.0, track:getNodeCoords(1)
    for i = 2, track.numNodes + 1 do
        local node = i <= track.numNodes and i or 1
        local here = track:getNodeCoords(node)
        local step = #(vec3(here.x, here.y, here.z) - vec3(prev.x, prev.y, prev.z))
        local seconds = step / DPS_ZoneSpeed(TRACK, node, 29.5)
        length = length + step
        along[i] = length
        running = running + seconds
        now = now + seconds + (isStop[i - 1] and dwellSeconds() + STOP_EXTRA or 0.0)
        list[i] = now
        prev = here
    end
    lap = list[#list]
    metres = along
    at = list
    return true
end

---Seconds into the lap. A train standing at a stop is as far along as the time it has left to stand.
local function position(train)
    local seconds = at[train.currentNode]
    if not seconds or not train.stopsAtStation then return seconds end
    local till = train.private.dwellUntil or (train.GetGhostDebug and train:GetGhostDebug()) or nil
    local left = till and (till - GetGameTimer()) / 1000 or 0
    if left > 0 then return seconds + dwellSeconds() + STOP_EXTRA - left end
    return seconds
end

---Seconds to the nearest train ahead and behind. `passengersOnly` leaves the freight out.
local function gaps(train, passengersOnly)
    local mine = position(train)
    if not mine then return nil end
    local ahead, behind, count = nil, nil, 1
    for i = 1, #(TrackedTrains or {}) do
        local other = TrackedTrains[i]
        if other and other.id ~= train.id and other.trackIndex == TRACK and other.currentNode
            and (other.stopsAtStation or not passengersOnly) then
            local theirs = position(other)
            if theirs then
                count = count + 1
                local gap = (theirs - mine) % lap
                if not ahead or gap < ahead then ahead = gap end
                if not behind or lap - gap < behind then behind = lap - gap end
            end
        end
    end
    return ahead, behind, count
end

---How long this passenger train stands at the stop it has just reached, in ms. nil: not on the big loop,
---or alone there.
---@param train table
---@return number?
function DPS_TimetableDwell(train)
    if train.trackIndex ~= TRACK or not train.currentNode or not (at or build()) then return nil end
    local ahead, _, count = gaps(train, true)
    if not ahead then return nil end
    local seconds = dwellSeconds() + (lap / count - ahead)
    return math.floor(math.max(SHORTEST, math.min(LONGEST, seconds)) * 1000)
end

---The freight's share of line speed, in tenths so it is not resent every second. nil as above.
---@param train table
---@return number?
function DPS_TimetablePace(train)
    if train.trackIndex ~= TRACK or not train.currentNode or not (at or build()) then return nil end
    local ahead, behind = gaps(train, false)
    if not ahead then return nil end
    local pace = running / (lap - freightStops() * 60.0) * (1.0 + 1.5 * (ahead - behind) / (ahead + behind))
    return math.max(SLOWEST, math.min(1.0, math.floor(pace * 10 + 0.5) / 10))
end

---The most the freight may do here because of its own stops, in m/s: down in steps, nothing while it
---stands, up in steps. It stands until it is in the middle of its gap, within shortest and longest.
---nil: no stop near.
---@param train table
---@return number?
function DPS_FreightStop(train)
    if freightStops() == 0 or train.trackIndex ~= TRACK or not train.currentNode or not (at or build()) then return nil end
    local mine = freight[train.id]
    if not mine then mine = {} freight[train.id] = mine end
    local now = GetGameTimer()
    local where = metres[train.currentNode]
    local stop, left = mine.stop, nil
    if stop then
        left = (metres[stop.node] - where) % length
    else
        for _, one in ipairs(config.freight.stops) do       -- the next one, or the one it has just rolled over
            local to = (metres[one.node] - where) % length
            if to >= length - 60.0 then to = 0.0 end
            if not left or to < left then stop, left = one, to end
        end
    end

    if mine.left then                                   -- pulling away
        local seconds = (now - mine.left) / 1000
        if seconds < 10.0 then return 7.5 * (1 + math.floor(seconds / 2.5)) end
        if left > 100.0 and left < length - 100.0 then freight[train.id] = nil end
        return nil
    end
    if mine.since then                                  -- standing
        local stood = (now - mine.since) / 1000
        local ahead, behind = gaps(train, false)
        if stood < config.freight.stopShortest or (stood < config.freight.stopLongest and ahead and ahead < behind) then return 0.0 end
        mine.left = now
        lib.print.info(('Freight left the %s after %d s'):format(stop.name, math.floor(stood)))
        return 7.5
    end
    if left <= 8.0 then                                 -- at the mark, or just over it
        mine.stop, mine.since = stop, now
        return 0.0
    end
    if left <= 60.0 then return 3.0 end
    if left <= 150.0 then return 8.0 end
    if left <= 300.0 then return 15.0 end
    if left <= 500.0 then return 22.0 end
    return nil
end
