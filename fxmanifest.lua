fx_version 'cerulean'
use_experimental_fxv2_oal 'yes'
lua54 'yes'
game 'gta5enhanced'

name 'dps_trains'
author 'DPS Enhanced'
version '2.13.0'

description 'DPS Enhanced railway: the game metro on the city line, passenger trains and freight on the big loop'

dependencies
{
    '/server:10188',
    '/onesync',
    'ox_lib',
    'dps_npc',
    'dps_core'
}

shared_script '@ox_lib/init.lua'

shared_script 'shared/variations.lua'  -- DPS Enhanced: which train set each line runs, one place for both sides

shared_script 'shared/stations.lua'  -- DPS 2026-10-31: one station list for both the client's proximity test and the server's names, so they cannot drift apart
shared_script 'shared/stationlines.lua'  -- DPS 2026-12-28: what the station speakers say, for both sides

client_scripts {
    'client/main.lua',
    'client/stationblips.lua',  -- DPS: small short-range STOP blips only; no moving vehicle blips
    'client/drive.lua',
    'client/announce.lua',  -- DPS 2026-10-31: metro station announcements, spoken through dps-voice
    'client/stationpa.lua',  -- DPS 2026-12-28: the station speakers; after announce
    'client/stationclear.lua',  -- DPS 2026-12-06: hides the farm fence on station platforms (was dps-stationclear)
    'client/bullet.lua',        -- DPS 2026-12-26: the bullet train's doors, seats and lamps; before ridertools
    'client/crowd.lua',         -- DPS 2026-12-27: who the NPC people are; before ridertools and platforms
    'client/hall.lua',          -- DPS 2026-12-27: people who walk about in a station; before platforms
    'client/platforms.lua',     -- DPS 2026-12-27: people waiting on the platforms
    'client/ridertools.lua',    -- DPS 2026-12-06: board, ride, get off, NPC riders, /traindoors (was dps-traintools)
    'client/bulletseats.lua',   -- DPS 2026-12-27: sit and stand on the bullet train; after bullet and ridertools
    'client/transitapp.lua'    -- DPS 2026-12-06: the Transit phone app on sd-phone (was dps-transitapp)
}

files {
    'configs/*.lua',
    'config.lua',
    'client/bridge/*.lua',
    'data/trains.lua',
    'data/crowds.lua',
    "locales/*.json",
    'web/transit/index.html',
    'web/transit/icon.svg',
    'web/transit/fonts/*.woff2'
}

server_scripts
{
    'server/CTracks.lua',
    'server/crowd.lua',  -- DPS 2026-12-27: which area's people ride a train; before CTrain
    'server/timetable.lua',  -- DPS 2026-12-30: keeps the big loop's trains apart in time; before CTrain
    'server/CTrain.lua',
    'server/stationpa.lua',  -- DPS 2026-12-28: when the station speakers say what; before main
    'server/main.lua',
    'server/parser/tracks.lua',
    'server/parser/trains.lua',
    'server/announce.lua',  -- DPS 2026-10-31: turns a station number into one spoken line
    'server/bulletseats.lua',  -- DPS 2026-12-27: one player per seat on the bullet train
    'server/bucketfix.lua' -- DPS 2026-12-06: players stranded in bucket 1 back to 0 (was dps-bucketfix)
}

escrow_ignore
{
    'server/parser/xmlparser.lua',
    'configs/*.lua',
    'config.lua',
    'data/*.lua',
    'types.lua',
    'client/bridge/*.lua'
}