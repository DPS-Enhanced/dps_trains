-- SERVER. The speakers at Los Santos, Sandy Shores and Paleto Bay. Once a second, after the trains
-- have moved, this looks at how far each passenger train is from each stop and says what is due.
-- A line goes only to the players at that station; all of them get it at the same moment.

local config = require 'config'

local TRACK = 0
local ARRIVING_AT = 550.0       -- metres of track before the stop: the train is braking
local HEAR = 65.0               -- metres from a speaker
local HOLD = 15000              -- ms a line may wait for the one before it; later it is stale
local BRAKING = 12.0            -- seconds a stop on the way costs on top of its dwell

local times                     -- times[node] = seconds from node 1 at line speed; metres the same
local metres
local last = {}                 -- "train:stop" -> what was true a second ago
local busy = {}                 -- hall -> GetGameTimer() when its speakers are free
local waiting = {}              -- hall -> { node, kind, minutes, till }

local function measure()
    local track = tracks and tracks[TRACK]
    if not track or not track.numNodes then return false end
    local t, m, prev = { 0.0 }, { 0.0 }, track:getNodeCoords(1)
    if not prev then return false end
    for i = 2, track.numNodes do
        local at = track:getNodeCoords(i)
        if not at then return false end
        local d = #(vec3(at.x, at.y, at.z) - vec3(prev.x, prev.y, prev.z))
        m[i] = m[i - 1] + d
        t[i] = t[i - 1] + d / DPS_ZoneSpeed(TRACK, i, 29.5)
        prev = at
    end
    times, metres = t, m
    return true
end

local function ahead(list, from, to)
    if to >= from then return list[to] - list[from] end
    return list[#list] - list[from] + list[to]
end

local function listeners(stop)
    local found = {}
    for _, id in ipairs(GetPlayers()) do
        local ped = GetPlayerPed(id)
        if ped ~= 0 and GetPlayerRoutingBucket(id) == 0 then
            local at = GetEntityCoords(ped)
            for _, speaker in ipairs(stop.speakers) do
                if #(at - speaker) <= HEAR then found[#found + 1] = tonumber(id) break end
            end
        end
    end
    return found
end

local function say(node, kind, minutes)
    local stop = StationLines.stops[node]
    local now = GetGameTimer()
    if (busy[stop.hall] or 0) > now then
        -- "in five minutes" is dropped when the speakers are in use; the rest waits its turn
        if kind ~= 'soon' then waiting[stop.hall] = { node = node, kind = kind, till = now + HOLD } end
        return
    end
    local line = StationLines.Build(node, kind, minutes)
    if not line then return end
    local who = listeners(stop)
    if #who == 0 then return end
    busy[stop.hall] = now + StationLines.Length(line) + 800
    for _, id in ipairs(who) do TriggerClientEvent('dps-trains:stationLine', id, node, kind, minutes) end
    lib.print.info(('Station speakers, stop %d: %s%s, %d listening'):format(node, kind, minutes and (' in %d min'):format(minutes) or '', #who))
end

---Called by server/main.lua once a second with every train on the network.
function DPS_StationSpeakers(trains)
    if GetResourceState('prompt_audio') ~= 'started' then return end
    if not times and not measure() then return end
    local now = GetGameTimer()

    for hall, w in pairs(waiting) do
        if (busy[hall] or 0) <= now then
            waiting[hall] = nil
            if now <= w.till then say(w.node, w.kind) end
        end
    end

    for i = 1, #trains do
        local train = trains[i]
        local at = train and train.currentNode
        if train and train.trackIndex == TRACK and train.stopsAtStation and at and metres[at] then
            local ghostUntil = train:GetGhostDebug()
            local dwell = train.private.dwellUntil or ghostUntil
            local standing = dwell ~= nil and dwell > now
            for node in pairs(StationLines.stops) do
                local left = ahead(metres, at, node)
                -- "here" allows for a train that halts a few nodes past its mark
                local here = standing and (left < 60.0 or ahead(metres, node, at) < 60.0)
                local eta = ahead(times, at, node) + (standing and not here and (dwell - now) / 1000 or 0)
                for other in pairs(StationLines.stops) do
                    local d = ahead(metres, at, other)
                    if other ~= node and d > 60.0 and d < left then
                        eta = eta + (config.general.stationDwellTime or 30000) / 1000 + BRAKING
                    end
                end

                local key = train.id .. ':' .. node
                local was = last[key]
                if was then
                    if here and not was.here then
                        say(node, 'arrived')
                    elseif was.here and not here then
                        say(node, 'departed')
                    elseif not here and not was.here and left < was.left then
                        if left <= ARRIVING_AT and was.left > ARRIVING_AT then
                            say(node, 'arriving')
                        elseif left > ARRIVING_AT then
                            for _, minutes in ipairs(StationLines.minutes) do
                                if eta <= minutes * 60 and was.eta > minutes * 60 then say(node, 'soon', minutes) end
                            end
                        end
                    end
                end
                last[key] = { here = here, left = left, eta = eta }
            end
        end
    end
end
