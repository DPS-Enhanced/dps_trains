-- SHARED. What the speakers say at the three stations of the big loop, put together from the
-- recorded words in prompt_audio. No game calls in here: tests/stationlines.lua runs it on its own.
StationLines = { bank = 'dlc_promptaudio/prompt_audio', set = 'prompt_train' }

-- Every clip, and how long until the next word may start (ms). Measured: the files end in silence.
local CLIPS = {
    pa_intro_chime = 3900, pa_train = 790, pa_to = 660, pa_via = 520, pa_in = 600, pa_minutes = 900,
    pa_is_arriving = 1010, pa_has_arrived = 1350, pa_has_departed = 1100, pa_on_track = 980,
    pa_dest_los_santos = 1100, pa_dest_paleto_bay = 1080, pa_dest_sandy_shores = 1280,
    pa_station_los_santos_track_1 = 2500,
    pa_num_1 = 700, pa_num_2 = 580, pa_num_3 = 550, pa_num_4 = 520, pa_num_5 = 600,
    pa_num_6 = 880, pa_num_7 = 710, pa_num_8 = 560, pa_num_9 = 690, pa_num_10 = 600,
}

-- The stops of track 0 by node. hall: stops that share their speakers never talk over each other.
-- speakers: where the sound comes from; each player hears the nearest one.
StationLines.stops = {
    [659] = {
        hall = 'paleto', dest = { 'pa_dest_los_santos' },
        speakers = { vec3(181.0, 6355.0, 35.0), vec3(203.0, 6367.5, 35.0), vec3(224.0, 6379.5, 35.0), vec3(163.71, 6374.59, 34.2) },
    },
    [2357] = {   -- in from Paleto: this is where that service ends
        hall = 'los_santos', dest = { 'pa_dest_los_santos' }, track = 1, ends = 'pa_station_los_santos_track_1',
        speakers = { vec3(732.0, -541.0, 30.0), vec3(717.0, -563.0, 29.5), vec3(705.0, -584.0, 29.0), vec3(695.0, -606.0, 28.7), vec3(749.0, -555.0, 30.5) },
    },
    [2925] = {
        hall = 'los_santos', dest = { 'pa_dest_paleto_bay', 'pa_via', 'pa_dest_sandy_shores' }, track = 2,
        speakers = { vec3(720.0, -526.0, 30.0), vec3(704.0, -549.0, 29.5), vec3(692.0, -571.0, 29.0), vec3(680.0, -599.0, 28.7), vec3(749.0, -555.0, 30.5) },
    },
    [4153] = {
        hall = 'sandy', dest = { 'pa_dest_paleto_bay' },
        speakers = { vec3(1883.0, 3558.0, 41.5), vec3(1905.0, 3571.0, 41.5), vec3(1909.0, 3583.0, 41.5) },
    },
}

StationLines.minutes = { 5, 2 }   -- said this long before a train comes in

---The clips of one line, in order, or nil when there is nothing to say.
---@param node number  the stop
---@param kind string  soon | arriving | arrived | departed
---@param minutes number?
function StationLines.Build(node, kind, minutes)
    local stop = StationLines.stops[node]
    if not stop then return nil end
    local line = {}
    local function add(clip) line[#line + 1] = clip end
    if kind ~= 'departed' then add('pa_intro_chime') end
    add('pa_train') add('pa_to')
    for _, clip in ipairs(stop.dest) do add(clip) end
    if kind == 'soon' then
        -- only "minutes" was recorded, so never one
        if not minutes or minutes < 2 or minutes > 10 then return nil end
        add('pa_is_arriving') add('pa_in') add('pa_num_' .. math.floor(minutes)) add('pa_minutes')
    elseif kind == 'arriving' then
        add('pa_is_arriving')
        if stop.track then add('pa_on_track') add('pa_num_' .. stop.track) end
    elseif kind == 'arrived' then
        if not stop.ends then return nil end
        add('pa_has_arrived') add(stop.ends)
    elseif kind == 'departed' then
        if stop.ends then return nil end
        add('pa_has_departed')
    else
        return nil
    end
    return line
end

function StationLines.Gap(clip) return CLIPS[clip] end

---How long a whole line takes (ms).
function StationLines.Length(line)
    local ms = 0
    for _, clip in ipairs(line) do ms = ms + CLIPS[clip] end
    return ms
end
