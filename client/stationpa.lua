-- CLIENT. Plays one line of the station speakers: the recorded words one after the other, from the
-- speaker nearest to you. The server says which line and when, so everybody hears the same.

local playing = false

RegisterNetEvent('dps-trains:stationLine', function(node, kind, minutes)
    local stop = StationLines.stops[node]
    local line = StationLines.Build(node, kind, minutes)
    -- a rider hears the train's own voice (client/announce.lua)
    if playing or not stop or not line or RidingTrain() then return end
    playing = true

    local me, from, near = GetEntityCoords(PlayerPedId()), nil, nil
    for _, speaker in ipairs(stop.speakers) do
        local d = #(me - speaker)
        if not near or d < near then from, near = speaker, d end
    end

    local till = GetGameTimer() + 3000
    while not RequestScriptAudioBank(StationLines.bank, false) and GetGameTimer() < till do Wait(0) end
    if GetGameTimer() >= till then
        playing = false
        lib.print.warn('station speakers: the sound bank did not load')
        return
    end

    local ids = {}
    for _, clip in ipairs(line) do
        local id = GetSoundId()
        ids[#ids + 1] = id
        PlaySoundFromCoord(id, clip, from.x, from.y, from.z, StationLines.set, false, 0, false)
        Wait(StationLines.Gap(clip))
        -- hand back the ones that are done: the game has few sound numbers
        while ids[1] and HasSoundFinished(ids[1]) do ReleaseSoundId(table.remove(ids, 1)) end
    end
    Wait(800)
    for _, id in ipairs(ids) do StopSound(id) ReleaseSoundId(id) end
    ReleaseNamedScriptAudioBank(StationLines.bank)
    playing = false
end)
