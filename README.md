<p align="center"><img src=".github/dps-logo.svg" alt="DelPerroSands" width="360"></p>

# dps_trains

The DelPerroSands railway for FiveM on GTAV Enhanced: the game's own metro on
the city line, and passenger trains and freight on the big loop, with real station
stops and trains that run to a timetable whether or not anyone is watching them.

Forked from [Ehbw-Trains](https://github.com/Ehbw) and substantially rewritten.
Credit to the upstream author for the track-node architecture and train
tracking that everything here is built on. This is the Enhanced build of
[dps-trains](https://github.com/DaemonAlex/dps-trains).

## On DPS Enhanced (2.2.0)

| | |
|---|---|
| **The big loop** (track 0) | 2 AERION bullet trains, half the loop apart, and 1 freight train between them. ~35 mph in the city, ~66 mph outside it |
| **City line** (track 3) | 3 of the game's own metros, ~45 mph |
| **Cable car** | off |

- **The Streak passenger train** (2.1.0) comes from a separate pack,
  `streak_train`, started before this resource. The pack holds the models and
  one train set, number 29. It is not in this repository: the models come from
  the Overhauled Trains pack for GTA V, whose notes give no sharing terms. The
  trains stop at the 5 stations on the big loop and open their doors. At a
  coach, `[E] Board Train` puts you in one of its 19 seats
  (`configs/metro.lua` `coachSeats`), and a few local NPC riders sit in each
  coach. The engine takes no passengers. Without the pack, the big loop runs 2
  freight trains as before. The bullet train goes first if both packs run. It is
  not running on DPS Enhanced now: the bullet train has the big loop. Not yet
  seen in game.

- **The bullet train** (2.2.0) is `prompt_train_bullet` by Prompt Studio (a paid
  asset pack, not in this repository): a power car, a bistro car, 3 passenger
  cars and a car carrier. Start it before this resource. The bullet trains are
  only asked for while the pack is started, because asking the game for a train
  set it does not have crashes clients. Ridden in game on 27 December 2026.
- **Its doors, seats and lamps are put on by `client/bullet.lua`.** The doors are
  separate props, 19 on each train, plus the loading ramp that is the back wall
  of the last car and stays shut. A car gets its doors as soon as it exists in
  a player's game, at any distance, and each door is attached to its car, so it
  moves with it as one piece. Side doors are shut while the train rolls and the
  platform side opens at a station (`side` in `data/tracks-0.lua`). The doors
  between cars open for any player who walks up, and everybody sees them open. Where everything goes is read from the pack's own `train_pack.lua`
  when the game starts; none of the pack's data or code is here. `/bulletdoors`
  prints what your game has put on each car.
- **You walk on and off the bullet train** (2.3.0, `client/bulletseats.lua`).
  Walk in through the open doors and through the train from car to car. Look at a
  free seat next to you and `[E] Sit`: you step to it, turn and sit down.
  `[E] Stand up` puts you back in the aisle. The window seat of a pair fills
  first. A seat holds one player (`server/bulletseats.lua`), and an NPC rider
  makes way for a player. The moves are the game's own chair animations.
  Walking, the doors and sitting down were seen in game on 27 December 2026. A
  rider who stands up is watched for a second and a half and caught if the floor
  does not hold (2.3.3, not yet seen in game).
- **Trains keep their distance on the big loop** (2.2.0). Passenger trains wait
  longer at a station when the train ahead is close. With a passenger train pack the
  gaps are kept in time, not distance (`server/timetable.lua`, 2.13.0): the two
  passenger trains half a lap apart, the freight midway between them. The freight
  drops its speed, down to half, and stands at its own three stops (`config.stops`
  in `configs/freight.lua`) until its gap is right. Any train eases off
  about 3,200 ft behind the one ahead and stops about 900 ft behind it.
- **The bucket fix is built in** (`server/bucketfix.lua`, was `dps-bucketfix`).
  A train is only offered to players in routing bucket 0. Anyone left in bucket
  1 by a spawn or character script is moved back to 0 a few seconds after their
  character loads, and by a sweep every 15 seconds. Other buckets are left
  alone. Turn it off with `set dps_trains:bucketFix 0`. Do not run
  `dps-bucketfix` as well.
- **`/traindebug`** (admins, or the server console) prints every train, and now
  every player too: their bucket, the nearest train and its distance, and any
  train that has set them aside. It answers "why does no train appear".
- **Station platforms are clear** (`client/stationclear.lua`, the train part of
  `dps-stationclear`). The game's farm fence stands across several platforms; it
  is hidden at eight stations when a player comes near. `/clearfence` hides it
  within 40 m of where you stand. Do not run `dps-stationclear` as well.
- **Riding is built in** (`client/ridertools.lua`, was `dps-traintools`). At a
  station next to a metro or freight train, `[E] Board Train`. Riding: `[E] Disembark` when the
  train stands, `[E] Disembark at next stop` while it moves, and you step off
  when it halts. Metro cars carry a few local NPC riders, and now and then a
  freight train has a stowaway. Metro seats come from `configs/metro.lua`
  `seatOffsets`; freight spots are in the file. `/boardtrain`, `/disembark`,
  `/seatmark` (prints the car model and your offset to the server console) and
  `/traindoors` (door parts per car; add `0`, `1` or `2` to open the doors,
  `off` to close them). Do not run `dps-traintools` as well.
- **NPC riders and people on the platforms** (2.7.0, `data/crowds.lua`,
  `server/crowd.lua`, `client/platforms.lua`, `client/ridertools.lua`). Each station
  has an `area` in `shared/stations.lua`: commuters from Paleto Bay, country people
  from Sandy, office workers downtown, and so on for the metro. Everybody was picked
  from their photo and is fully dressed; about one in 14 is a rare one. The server
  picks each person by name, so every player sees the same people. Nobody is there
  twice: trains and platforms never share a person, two trains do not, and neither do
  two platforms close together. The game's own street people of the same model, and
  its homeless people, are kept away while you are near.
- They wait like people do, and never hold one pose: each has a role, and does small
  things once with a rest in between (`dps_npc`). Some walk a few steps, some talk in pairs. They look at who comes near and at the train,
  and run from shooting. Riders read, call or drink. The moves go by the server's
  clock, so all players see the same. At Sandy Shores they stand on
  its low platform and sit on the benches; its measures are in `server/crowd.lua`.
- Paleto Bay has its own hours (`areaTimes` in `data/crowds.lua`), and people who walk
  about in the hall (`client/hall.lua`). Their places and paths are in `server/crowd.lua`.
- **The Transit phone app is built in** (`client/transitapp.lua` and
  `web/transit/`, was `dps-transitapp`). It is an sd-phone app now, not
  lb-phone, drawn in the DPS look and following the phone's light or dark
  setting. It lists stations nearest first, the next train and the one after,
  and a button to route to the station. Only trains that stop are listed: the
  freight on the big loop passes through, so it is left off. It reads the board
  every 5 seconds while it is open; it cannot change a train. Without
  `sd-phone` started, nothing is added and nothing breaks. Do not run
  `dps-transitapp` as well. `getArrivalBoard` is still exported for other
  scripts. Not yet seen in game (6 December 2026).
- **One resource for the railway.** The old DPS train helpers are being folded
  in here, not run beside it (Damon, 6 December 2026).
- **No `dps-trains-stock`.** The BigDaddy rolling stock is left out. The only
  add-on train is the Streak.
- **One place for the train set numbers:** `shared/variations.lua`. The game
  numbers its train sets: 28 freight sets (0 to 27), then its metro at **28**.
  Seen on DPS Enhanced on 6 December 2026: `variation 28 gave engine
  868868440, expected 868868440: right`. The bullet train is appended after
  the game's own, so it should be **29** (not yet seen in game). Every train the
  client creates writes that line to the server log through `dps_core` (`right`
  or `WRONG`). Without `dps_core` started, the line is printed in that client's
  own console. If it says WRONG, set the right number in `server.cfg`, with
  `setr` so the client sees it too:

  ```cfg
  setr dps_trains:metroVariation 28
  setr dps_trains:bulletVariation 29
  setr dps_trains:streakVariation 29
  ```

  The bullet train and the Streak are both 29 because only one of the two packs
  should run. With both, the second one started is 30.

  A number past the end of the game's list crashes clients, so only ever move
  these to a number the log has shown.
- **Station announcements** need `dps-voice`, which is not on the Enhanced
  server yet. Without it, nothing is said and nothing is logged.
- `game 'gta5enhanced'`. The resource is named `dps_trains`; the old name
  `dps-trains` is still accepted.

Install on Enhanced:

```cfg
ensure ox_lib
ensure prompt_train_bullet
ensure dps_trains
```

Then a full server restart and a new join: the game reads train sets only at join.

## What it is for

GTA trains in FiveM are scenery. They pass at random, they do not stop for you,
and nobody can say when the next one comes. This script turns them into public
transport. Passenger trains run to a timetable, stop at their stations, open
their doors and wait. A player can plan a trip across the map without a car.

## One resource, and what it works with

The railway is one resource. It needs `ox_lib` and `dps_npc`. Boarding,
riding, the Transit phone app, the bucket fix and the platform fence fix are
all inside it.

| Works with | Needed? | What it adds |
|---|---|---|
| `ox_lib` | required | |
| `dps_npc` | required, 0.3.0 or newer | how the people at the stations behave |
| `streak_train` | optional | the Streak passenger trains on the big loop, with one freight. Without it the big loop runs 2 freight trains. |
| `prompt_train_bullet` | optional | bullet trains on the big loop, with one freight, in place of the Streak |
| `sd-phone` | optional | the Transit app on the phone |
| `dps_core` | optional | the train set check line goes to the server log |
| `dps-voice` | optional | the voice you hear on the train |
| `prompt_audio` | optional | the recorded words for the station speakers |
| `ox_target` | optional | "Drive Train" and "Sit in Seat" on the third eye |

**On its own.** With `ox_lib` and `dps_npc` you get three metros on the city line and two of
the game's freight trains on the big loop. The metros stop at stations and open
their doors. The freight passes stations and keeps its doors shut; it has its own stops at the lumber yard,
the Quarry and the power plant. Every train
carries an NPC driver. Small station blips show on the map. Staff get
`traindebug`, `boarddebug` and `trainspace` in the server console.

**With the bullet train pack (prompt_train_bullet).** The big loop runs two
bullet trains, with one freight between them. They stop at stations and open
their doors. dps_trains asks the game for the train set by number
(`bulletVariation` in `shared/variations.lua`), loads its models, and reads the
door, seat and lamp positions from the pack's `train_pack.lua`. It calls no code
from Prompt's train script, which must not run beside it. The pack must be
started before dps_trains: the check is made once, when dps_trains starts.

**With sd-phone.** Players get a Transit app with live arrival times. The app
reads the same board as the `getArrivalBoard` export. It is added only when
`sd-phone` is started.

**With dps-voice.** A rider hears "Next station, Davis" and "Now arriving at
Davis". Only the rider hears it. dps_trains sends the line to `dps-voice`
through its `Say` export. Without dps-voice there is no announcement, and
nothing is logged.

**With ox_target.** The third eye shows "Drive Train" at the cab and "Sit in
Seat" in a metro carriage. The bridge in `client/bridge/ox_target.lua` loads
only when `ox_target` is started. Without it, one warning is written to the
client log.

**With a paid cable car (rtx_cablecar).** The game counts a cable car as a
train, and dps_trains deletes trains it did not create. The `cablecar` model
is on a protected list in `configs/general.lua` (`protectedTrainModels`), so
the cable car is left alone. A second list there, `protectedTrainResources`,
names `rtx_cablecar`, but no code reads it. dps_trains calls nothing in that
script.

**With dps-traintracks.** That resource adds one extra track to the game.
dps_trains can run trains on a track when its number is in
`config.usedTracks` and there is a `data/tracks-<number>.lua` file for it. The
list is `{0, 1, 3}` now. Track 12 came out on 29 October 2026, so no train
runs there.

## Requirements

| | |
|---|---|
| Server artifact | **10188 or newer** |
| OneSync | **required**, declared in the manifest |
| `ox_lib` | required, 3.21.0 or newer |
| `dps_npc` | required, 0.3.0 or newer |
| `sd-phone` | only for the Transit app |
| `sv_entityLockdown` | `inactive`, unless the server has the `CREATE_TRAIN` native |

`useServerSetter` is off in `configs/general.lua`. If it is turned on and the
server has no `CREATE_TRAIN` native, the server prints an error and creates no
tracks and no trains. The resource itself still starts. The same happens when
`sv_entityLockdown` is not `inactive` on such a server. Trains are created by
nearby clients;
see [How a train actually works](#how-a-train-actually-works).

## Installation

1. **Put `dps_trains`** into your resources folder.

2. **Start it after `ox_lib` and `dps_npc`**, and after the passenger train pack if you run
   one:

   ```cfg
   ensure ox_lib
   ensure dps_npc
   ensure prompt_train_bullet   # optional
   ensure dps_trains
   ```

3. **Check the train set numbers.** They are in `shared/variations.lua`: the
   metro is 28 and the add-on passenger train is 29. A number the game does not have
   **crashes clients**. To change one, set it in `server.cfg` with `setr`
   (`dps_trains:metroVariation`, `dps_trains:streakVariation`,
   `dps_trains:bulletVariation`). The freight
   uses set 2, written in `configs/freight.lua`.

4. **Reboot and rejoin.** The game reads train sets only at join. A resource
   restart does not reload them.

5. **Verify** with `traindebug` in the server console. You should see one line
   per train with a node that advances between calls. `handle=nil` is normal for
   a train with no player near it.

## Configuration

| File | What it controls |
|---|---|
| `shared/variations.lua` | the train set number for the metro, the Streak and the bullet train, and the models of each set |
| `configs/metro.lua` | the metros and the passenger trains, and their seats: where each starts, which set, which track, what speed. An entry with `index = 0` runs on the big loop. The rest run on the city line (track 3). |
| `configs/freight.lua` | freight trains: one beside passenger trains on the big loop, two without them |
| `configs/general.lua` | the speed used when a start location gives none, dwell time, skipped stations, the fallback model list |
| `data/tracks-<number>.lua` | the nodes and the stations of each track |
| `server/main.lua` | station names on the arrival board, keyed by node |

A start location is a coordinate (`coords`) or a node index (`node`). The train
snaps to the nearest track node, so spacing is exact. Use
`trainspace <track> <count>` to generate evenly spaced ones.

To change the number of trains, edit `startLocations` in `configs/metro.lua`
or `configs/freight.lua`. `config.count` in the same file is the upper limit.
It must not be lower than the number of entries.

## Service

| | |
|---|---|
| **The big loop** (track 0), with `streak_train` started | 2 Streak passenger trains that stop at stations, and 1 freight that does not. The freight waits about 900 ft behind a stopped train. |
| **The big loop** (track 0), with `prompt_train_bullet` started | 2 bullet trains that stop at stations, and 1 freight that does not. |
| **The big loop** (track 0), without it | 2 of the game's mixed freight trains (set 2). They do not stop. |
| **City line** (track 3) | 3 trains, the yellow Los Santos metro (the game's own), 20.1 m/s (~45 mph) |
| **Speed on the big loop** | 15.6 m/s (~35 mph) in the city, nodes 2260 to 3000, and 29.5 m/s (~66 mph) everywhere else: `SPEED_ZONES` and `OPEN_SPEED` in `server/CTrain.lua`. The speeds in the start locations are not used on track 0. |
| **Speed ceiling** | 30 m/s (~67 mph) |
| **Station dwell** | 30 s |
| **Calling points** | 6 on the big loop (5 stations) |

The metros and the bullet trains are set in `configs/metro.lua`. They stop and
open their doors. The freight is set in `configs/freight.lua`. It passes every
station and its doors stay shut.

### Calling points

These are the stops on the big loop for trains that stop there, which is the
passenger trains. Node numbers are from `data/tracks-0.lua`.

```
 659  Paleto Bay                  2925  Downtown LS (Northbound)
2357  Downtown LS (Southbound)    4153  Sandy Shores
```

Downtown LS appears twice because the line calls at it **in both
directions**. It is the same station, not a duplicate. Quarry (nodes 1464 and
3891), Power Plant (1701) and Port Depot (2667) were dropped on 2 November 2026:
their lines are commented out in `data/tracks-0.lua`. Downtown LS was
added on 29 September 2026; Market Square, added the same day, was removed on
27 December 2026. The two older Downtown passes
(nodes 2434 and 2865, named Davis Interchange on the arrival board) were
removed the same day and are skipped the same way as Wind Farm.

**Wind Farm (node 1555) is skipped**, via `config.general.skipStations`. It sat
520 m from Quarry, so with braking starting 500 m out a train decelerated across
the entire gap and never reached line speed between them. Its line in
`data/tracks-0.lua` is commented out as well.

There are two ways to drop a stop. Comment out its line in the `stations` list
of `data/tracks-<number>.lua`, or add its node to `skipStations` in
`configs/general.lua`. A skipped stop is left out of the stop logic and off the
arrival board.

## How a train actually works

A train exists in one of two states, and the difference is the source of most
bugs in this resource.

**Ghost**: no entity, just a position the server advances. This is what makes
the timetable honest: a train is somewhere specific even when nobody is near it,
so when you reach a platform the service is where it should be.

**Materialised**: a real entity, created by a nearby client. The server does
not create trains itself here (`useServerSetter` is off), so a train can only
exist while a player is near enough to own it. The server asks a player to
create the train when one is within 400 m of it (`recreateTrainDistance`). It
removes the train when no player has it in scope, or when its owner is more
than 500 m away (`deleteDistance`).

The two states must behave identically or the service falls apart:

- **Ghosts advance by distance covered**, not one node per tick. One node per
  tick on a 1-second interval is ~7 m/s, against a materialised train's 30. The
  same service ran four times faster whenever somebody watched it.
- **Ghosts observe station dwells too.** The station cycle lives inside
  `if self.handle`, so ghosts used to skip every platform. That made trains
  materialise *past* the station a player was standing at, and meant only
  observed trains lost dwell time, which is what made the fleet bunch.
- **Ghosts obey headway holds** (2026-08-28). A held ghost simply stops
  advancing. Before this, a ghost could drive straight through the (usually
  dwelling) train ahead, swapping running order and permanently pairing
  services.
- **Ghosts pay the braking bill.** A materialised train loses ~25 s per stop to
  the 500 m braking ramp and the acceleration back to line speed; a ghost stops
  instantly, so it holds that long extra at each platform to stay on the same
  clock.
- **Every stop is gap-regulated**, ghost or materialised. `DPS_RegulatedDwell`
  scales the dwell at the moment the stop begins: bunched trains hold up to 2×
  and drop back into slot, a train with an oversized gap ahead cuts to 0.4× and
  catches up. The old regulation only ever saw materialised trains, so the
  fleet ran unregulated whenever nobody was near it, which is most of the
  time.

## Sharp edges

**Keep `TrainModels` in step with the train sets.** `data/trains.lua` is not a
generated list here. It reads the models of each set from `TrainModels` in
`shared/variations.lua` and tells the client which models to load before it
creates a train. A set that is not in `TrainModels` makes the client load the
fallback list in `configs/general.lua` (`trainModels`) instead. Do not run
`parseTrainConfig`: it would write over `data/trains.lua`.

**An add-on's train sets come after the game's own.** The game's sets are 0 to
27 (freight) and 28 (its metro). A pack's `TRAINCONFIGS_FILE` appends after
them, so the bullet train should be 29. This resource registers no train set
file itself; `prompt_train_bullet` brings its own.

The numbers are not worked out from the game build. They are fixed defaults in
`shared/variations.lua`, 28 and 29, and each can be set from `server.cfg`. The
metro has been 28 since game build 3407, which added a set.

**An invalid variation index crashes clients** that are not on canary. There is
no graceful failure.

**Speed control is asymmetric.** `SetTrainCruiseSpeed` sets a target the engine
works toward, giving natural acceleration and braking. `SetTrainSpeed` forces
velocity instantly. Applied to every change it makes trains leap off the mark
and slam to lower speeds; applied *only* to a commanded stop it is
imperceptible, because staged braking has the train at ~3 m/s by then. A cruise
target of zero does not stop a moving train. That single fact caused station
stops, headway holds and bunching to fail simultaneously.

**Station coordinates sit well off the rails**: 76 m at
Davis Interchange Northbound even at closest approach. A pure distance test for
"at the platform" is unreachable at some stops, so the trigger also matches the
station **node**, within **1 node** and only on the approach side (was 5 nodes
/ 22 m, which parked trains up to ~35 m short of city platforms). By trigger
time staged braking has the train at 3 m/s, so the 1-second server sampling
covers ~3 m per tick and cannot step over the window. The distance test is
8 m now.

**Private fields are not writable from outside the class.** `server/main.lua`
cannot assign to `train.private.*`; doing so throws and aborts that pass of the
update loop. Headway holds and dwell regulation both did this and had never
executed successfully. Keep per-train flags in module-local tables keyed by id.

**30 m/s is a hard ceiling.** `CTrainGameStateDataNode` cannot represent a
higher cruise speed, so anything above it desyncs trains between clients
regardless of `unlimitSpeed`. Note `server/main.lua` reads the `speed` of each
start location, then `config.general.defaultSpeed`. It does **not** read
`config.freight.speed`.

**Reboot rather than restarting the resource.** There is an `onResourceStop`
handler that deletes this resource's trains. But the bullet trains are only
set up if `prompt_train_bullet` was started first, and the game reads train
sets only at join. A change there needs a full boot plus a client rejoin.

**CfxLua syntax** (backtick hashes, `+=`) appears throughout. Vanilla `luac`
cannot parse these files, so mask before syntax-checking:

```sh
sed 's/`[A-Za-z0-9_]*`/0x1234/g; s/+=/=/g; s/?\./\./g' file.lua > /tmp/x.lua
luac5.4 -p /tmp/x.lua
```

## Safeguards

- **Headway hold**: a train within 40 nodes of the one ahead stops until the
  gap clears. Applies to ghosts too (they hold by not advancing), and the hold
  is visible on `private.headwayHold` via `Train:SetHeadwayHold`, so the
  arrival board can show "delayed" and the speed logic cannot fight it.
- **Paleto block.** The Paleto platform and its approach take one train at a
  time. A train within 260 m of the platform keeps the block. Any other train
  within 700 m holds until it has left.
- **Physical separation: removed.** It held a train whenever another was
  within 60 m on the ground, but track 0 folds back on itself and the check
  could not tell a legitimate parallel pass from a head-on one, so it stopped
  trains dead every time services met on adjacent rails. The pass-through it
  guarded against was actually the node-4226 stranding bug, fixed at source in
  `getClosestTrackNodeWithinRange`; same-direction following is covered by the
  headway hold.
- **Stranded-train recovery**: a materialised train that has not advanced for
  120 s is culled and respawned. Trains within 40 nodes of a station are exempt:
  the ghost dwell happens *before* materialisation, so a train can be legitimately
  stopped at a platform with no dwell flag set.
- **Orphan cleanup**: `onResourceStop` deletes this resource's train entities.
  Without it every restart left untracked trains running that ignored every
  command, because the rogue sweep only culls trains *missing* the `e_trn` state
  bag and an orphan still carries it.

## Admin / debug

| | |
|---|---|
| `traindebug` | server console or admins. Every train: id, type, track, node, handle, dwell (mat *and* ghost), hold, coords. Plus a per-track **gap table** vs the ideal spacing (the one-line health check for bunching), and a line for each player |
| `boarddebug` | arrival-board internals: stations, cumulative distances |
| `trainspace <track> <count>` | evenly spaced node coordinates for start locations |
| `setr ox:printlevel:dps_trains debug` | verbose lifecycle logging |
| `/trainStats` | admins: every train's id, type and whether it has an entity, in chat |
| `/findTrain <id>` | admins: where a train is, in chat |
| `/setTrainSpeed <id> <speed>` | admins: sets a train's speed, 0 to 30. Only with `config.enableExampleCommands` |
| `/driveTrain`, `/sitInSeat <index>` | in game: drive the closest train, sit in a metro seat. Only with `config.enableExampleCommands` |
| `parseTrainNode <file>`, `parseTrainConfig <file>` | server console: the track and train set parsers. Only with `config.enableParser` |

Server exports: `getArrivalBoard`, `getMetroTrains`, `getFreightTrains`,
`createTrain`, `removeTrain`, `getClosestTrackAndNode`, `getClosestStation`,
`getStationInformation`, `getTrainIDByEntity`, `getTrainById`, `setSpeed`,
`setTrainVelocity`. Client exports: `driveTrain`, `sitInSeat`.

`handle=nil` means ghost, a number means materialised. `traindebug` gives
positions as **node indices**. `CTrain` derives `currentCoords` from the node,
so spacing is exact rather than eyeballed off a map.

`/trackprobe` (in game) prints which train tracks the game engine has loaded to
the server console. Use it after adding track data.

## Recent changes

- **30 December 2026. 2.13.0.** The big loop keeps a timetable: its two passenger trains stay half a lap apart in time, and the freight stays midway between them. The freight stops at the lumber yard, the Quarry and the power plant for 30 to 100 seconds, longer when it needs to fall back into its place. Carriages are always removed with their engine. Nobody waits at Sandy Shores or Downtown Los Santos any more; one employee stays. Checked in a simulation of the loop and on a server without players. Not yet ridden in game.
- **29 December 2026. 2.12.1.** The crowds follow `/noon` and `/time` too. The clock comes from `dps_core` (0.10.0 or newer). Not seen in game yet.
- **28 December 2026. 2.12.0.** Station speakers at Los Santos, Sandy Shores and Paleto Bay: a chime and the words for the train that is really coming, 5 and 2 minutes before, when it comes in (with its track in Los Santos) and when it leaves. Everybody at the station hears the same line at the same moment, from the nearest speaker; people on the train hear the train's own voice instead. Uses the recordings in `prompt_audio`; without it the stations stay silent. Test: `lua5.4 tests/stationlines.lua`. Not yet heard in game.
- **28 December 2026. 2.11.1.** A passenger train could drive through a stop, seen at Los Santos on the way in: a train that came back into view still thought it had made that stop. It starts fresh now, brakes again after waiting for a train ahead, and halts when it rolls over a stop. Not yet seen in game.
- **27 December 2026. 2.11.0.** The big Los Santos station is staffed and full: customer service at the ticket desk, two guards, a cleaner, travellers at the ticket machines, people in groups and alone on both floors, and people on the benches inside and on both platforms. Never fewer than 10 inside and 7 on each platform, up to 22 and 14 in the rush; rough company late at night. Two of our own add-on people (dps_extrapeds) are inside at a time. Its hours are `stopTimes` in `data/crowds.lua`. Not yet seen in game.
- **27 December 2026. 2.10.4.** At Los Santos the northbound train opens its doors on the left, where its platform is; it opened them towards the other track. People wait on that platform now too. Not yet seen in game.
- **27 December 2026. 2.10.3.** The whole hall of the Los Santos station is closed to the game's own people, who ran about in it and into the walls. At every station they now fade out even when you look at them, and the game makes none in the hall nearest to you. Not yet seen in game.
- **27 December 2026. 2.10.2.** A station holds only the people we chose. The game's own street people are kept off its benches, machines and platforms, at every stop: they gave the same face many times over, and bare chests. Not yet seen in game.
- **27 December 2026. 2.10.1.** Two guards at Paleto Bay, each at a fixed post: one inside by the doors, one outside. Not yet seen in game.
- **27 December 2026. 2.10.0.** Paleto Bay station is staffed and used: customer service at the round desk, a guard on his round, somebody who sweeps the hall, and travellers who buy tickets at the machines, read the board and get a coffee. People sit on the benches inside and out. It is busy when commuters leave and come home (6:00 to 9:00 and 17:00 to 19:00), and calm at night. No stop has only one person at night any more. Needs dps_npc 0.3.0. Not yet seen in game.
- **27 December 2026. 2.9.1.** The crowds follow the clock players see. It starts at 7:00 with every server start; the night crowd came by day before.
- **27 December 2026. 2.9.0.** Nobody holds one pose any more. Everybody at a station has a role (commuter, tired worker, tourist, hustler, clerk, guard) and does small things once: looks down the track, checks the time, reads a message and puts the phone away, rubs an eye. Two people who talk take turns. The behaviour is in [dps_npc](https://github.com/DPS-Enhanced/dps_npc) 0.2.0, which is now needed. Not yet seen in game.
- **27 December 2026. 2.8.1.** Standing people keep their legs straight in every pose, and the guard outside Sandy Shores station can be seen.
- **27 December 2026. 2.8.0.** Crowds follow the time of day, at every stop and on every train: busy by day, about half as many from 19:00, and one to three rough types from 23:00 to 6:00. The hours and numbers are in `data/crowds.lua`. Staff stay all night. Not yet seen in game.
- **27 December 2026. 2.7.5.** Two security guards inside the Sandy Shores station. Not yet seen in game.
- **27 December 2026. 2.7.4.** Nobody floats or drops in any more: people at every stop, on every seat and on the trains are placed out of sight and only shown once they stand on the floor or sit. Not yet seen in game.
- **27 December 2026. 2.7.3.** People sit inside the Sandy Shores station too, on the chairs and the round bench, and one person in a transit uniform stands behind a ticket window (tickets can not be bought yet). Not yet seen in game.
- **27 December 2026. 2.7.2.** The people on the benches sit like players on the train; at first some stood in the bench or sat in the air. Not yet seen in game.
- **27 December 2026. 2.7.1.** People at Sandy Shores: on the platform and on the benches. Not yet seen in game.
- **27 December 2026. 2.7.0.** NPC riders and platform people: nobody twice, everybody dressed, natural behaviour, nobody standing in a bench. Not yet seen in game.
- **27 December 2026. 2.6.1.** Platform people are set down on the real floor as you come near; some floated at Paleto Bay. Near you they are not held still, and walk back to their spot when bumped. The doors between cars open again on a moving train (broken since 2.4.0). Nobody can run out through the ramp at the back of the last car. Paleto's people are middle-income commuters, Sandy's are rural. Not yet seen in game.
- **27 December 2026. 2.6.0.** People wait on the platforms, matched to the area. They do not walk on or off yet. Not yet seen in game.
- **27 December 2026. 2.5.0.** NPC riders match the area their train came from: 195 of the game's own people in nine areas, with rare ones now and then. Trains no longer stop at Market Square. Not yet seen in game.
- **27 December 2026. 2.4.0.** Every player sees the same train. The doors between cars open in everybody's game when any player walks up to them. The NPC riders are the same people in the same seats for everyone, on every train. Not yet seen in game by two players.
- **27 December 2026. 2.3.3.** Standing up on the moving bullet train no longer drops you through the floor. Not yet seen in game.
- **27 December 2026. 2.3.2.** Passenger trains no longer stop at Lumber Mill. It is off the map, the arrivals board and the announcements too.
- **27 December 2026. 2.3.1.** The bullet train's last car has its back wall, the loading ramp. Doors open on both sides at Paleto Bay. The seats know each car by its model number, not its name, because `[E] Sit` did not work in game. Not yet seen in game.
- **27 December 2026. 2.3.0.** On the bullet train you walk on, pick a seat, sit down and stand up again, and walk off. `[E] Board Train` is gone there. Riders no longer vanish when the train leaves a station that has an inside. The metro is unchanged. Not yet seen in game.
- **27 December 2026. 2.2.1.** The bullet train's doors open on the station's own side at every stop. At Sandy Shores the train now pulls further in, so the passenger cars stand in the station.
- **26 December 2026. 2.2.0.** The bullet train has the big loop, with doors, seats and lamps (`client/bullet.lua`). Trains there run at 66 mph outside the city and 35 mph in it. Trains ease off behind the one ahead, and the freight paces itself. On the big loop the doors shut 3 seconds before a train leaves. The city line is unchanged. Not yet seen in game.
- **20 December 2026. 2.0.3.** Small fixes. The map no longer shows station blips for Quarry, Wind Farm, Power Plant and Port Depot, which were dropped from the line. Seven metro blips had the wrong name; each now carries the name `shared/stations.lua` gives that platform. `config.variation` in `configs/metro.lua` was empty because of a wrong name; it is now the metro set number. The warning for too many metro start locations had a typo that would have raised an error; fixed. The two spare train labels in `server/main.lua` now say Metro and AERION Bullet Train and take their set numbers from `shared/variations.lua`. The model list for station announcements (`client/announce.lua`) is now read from `TrainModels`, so it holds the trains this build runs.
- **20 December 2026. 2.0.2.** Two fixes that were running on the test server and are now in the repo. The server no longer goes on with a train a player reports when the server cannot see that train; it writes a warning and stops there. The game build is read from `sv_enforceGameBuild` as text and turned into a number, with 3258 when the setting is empty.
- **15 December 2026. 2.0.1.** Fixed "invalid native" at `client/main.lua:478` on GTAV Enhanced, shown each time a train was created. The setting for whether a train stops for things on the track was chosen by game build number, and Enhanced reports a high build without having that native. The native is now tried, vehicle flag 43 is the way back, and if a game has neither the train keeps the game's own behaviour and says so once in the client log.
- **5 December 2026. DPS Enhanced, 2.0.0.** Runs on GTAV Enhanced. The big loop runs two AERION bullet trains (prompt_train_bullet); the city line runs three of the game's own metros. dps-trains-stock is not used. Train set numbers moved to `shared/variations.lua`, settable from server.cfg, and every new train logs whether its number gave the right train. Station announcements are skipped when dps-voice is not running.

- **12 November 2026. Station names put right.** Every metro stop now carries the game's own station name, the same name the HUD shows. Five stops were named for the wrong place (for example, Puerto Del Sol was announced as Little Seoul), 11 of the 21 stops had no name, and Davis was missing. Both platforms of a station now share its name. On the country line, Paleto Bay was keyed to the wrong stop node and so had no name. The list was checked stop by stop against the nearest game station.
- **10 November 2026.** Train list updated for the stock now running.
- **2 November 2026.** The light rail runs the Rags metro set. The country line calls at five passenger stops only: Sandy Shores, Lumber Mill, Paleto Bay, Downtown Los Santos and Market Square.
- **12 November 2026.** README: what it is for, how it works alone and with paid scripts, other DPS scripts.
- **1 November 2026.** The yellow metro runs the light rail and the tram set
  runs the country mainline. Station announcements follow the line you are on,
  so swapping trains between lines changes nothing. Roxwood Junction is no
  longer a mainline stop.
- **31 October 2026.** One shared station list (`shared/stations.lua`) for the
  client and the server. Station announcements are spoken through dps-voice.
  Consist numbers are worked out from the game build (build 3570).
- **29 October 2026.** The Roxwood line is off: track 12 is out of
  `config.usedTracks` and the Roxwood shuttle no longer spawns. Tram consist
  added.
- **4 October 2026.** Trains reverse at a terminus. Only tracks the game has
  are enabled. `/trackprobe` added.
- **29 September 2026.** Downtown LS and Market Square stops added. The old
  Downtown stop removed. Regional line speed set to 23.1 m/s.
- **22 September 2026.** Metro seat map rebuilt: 18 seats along both walls.
  Gentler departure from stations.

## Author

Made by [DaemonAlex](https://github.com/DaemonAlex) for DelPerroSands.

The engine is forked from [Ehbw-Trains](https://github.com/Ehbw) by Ehbw. The
bullet train comes from the `prompt_train_bullet` pack, which is not part of
this repo.

## Other DPS scripts

All of these are made for DelPerroSands and run together on one Qbox server. Each one works on
its own. The ones marked "pairs with" do more when both are running.

| Script | What it does |
|---|---|
| [dps-inventory](https://github.com/DaemonAlex/dps-inventory) | The inventory: ox_inventory with equipment slots, backpacks, armour plates and a self status panel, in the DelPerroSands colours. |
| [dps-medical](https://github.com/DaemonAlex/dps-medical) | Patient records, illness and diagnostic tests. A companion to wasabi_ambulance. Pairs with dps-inventory: symptoms and diagnoses show on the status panel. |
| [dps-insurance](https://github.com/DaemonAlex/dps-insurance) | Ties m-Insurance into the MDT, impound, hospital and medical chart, and raises premiums for incidents other scripts report. Pairs with dps-medical and dps-fuel. |
| [dps-studio](https://github.com/DaemonAlex/dps-studio) | Build rooms, doors and portals in game from one panel (`/studio`), with owners and managers so staff do not have to support them. |
| [dps-shops](https://github.com/DaemonAlex/dps-shops) | Shop clerks who greet, react to robberies, talk back through dps-ainpcs and remember trouble, plus player-owned stores with delivery runs. Pairs with dps-ainpcs. |
| [dps-fleet](https://github.com/DaemonAlex/dps-fleet) | Vehicle browser and workshop on one panel: extras, liveries and mods for emergency vehicles. |
| [dps-parking](https://github.com/DaemonAlex/dps-parking) | Parking with valet, impound, violations and reserved spots. |
| [dps-vehiclepersistence](https://github.com/DaemonAlex/dps-vehiclepersistence) | Vehicles stay where they were parked. Pairs with dps-parking. |
| [dps-towjob](https://github.com/DaemonAlex/dps-towjob) | Queue-based tow job with jg-mechanic integration. |
| [dps-services](https://github.com/DaemonAlex/dps-services) | Request a tow and follow it live on the lb-phone and lb-tablet. Pairs with dps-towjob. |
| [dps-autoshops](https://github.com/DaemonAlex/dps-autoshops) | Self-service repair shops when no mechanic is on duty. |
| [dps-cityworker](https://github.com/DaemonAlex/dps-cityworker) | City infrastructure job and career. |
| [dps-ainpcs](https://github.com/DaemonAlex/dps-ainpcs) | NPCs you can talk to, with trust, quests and intel. Other scripts can make their own NPCs talk (dps-shops clerks). |
| [dps-badpeds](https://github.com/DaemonAlex/dps-badpeds) | Police interaction with NPCs: stops, arrests, intel and jail records. |
| [dps-gangwars](https://github.com/DaemonAlex/dps-gangwars) | Ambient gang NPCs, territory population and war reinforcements. |
| [dps-rotations](https://github.com/DaemonAlex/dps-rotations) | Moves dealers, harvests and other spots on a fixed schedule. |
| [dps-transitapp](https://github.com/DaemonAlex/dps-transitapp) | Live train arrival boards on the lb-phone. |
| [dps-faceplant](https://github.com/DaemonAlex/dps-faceplant) | City help, reports and staff tools on the lb-phone and lb-tablet. |
| [dps-chat](https://github.com/DaemonAlex/dps-chat) | A command box for voice-only servers. No chat feed. |
| [dps-filmmode](https://github.com/DaemonAlex/dps-filmmode) | One key hides every HUD layer and gives a smooth free camera for recording. |
| [dps-fuel](https://github.com/DaemonAlex/dps-fuel) | Gas station drive-offs for the ox_fuel nozzle: ripped hose, pump fire, station camera and a police call, by odds. Pairs with dps-insurance. |
| [dps-voice](https://github.com/DaemonAlex/dps-voice) | Spoken lines for NPCs, station announcements, dispatch and shops, from local voice models first. Pairs with dps-ainpcs. |
| [dps-bags](https://github.com/DaemonAlex/dps-bags) | Real bags for ox_inventory: the bag you carry shows on your character. |
| [dps-items](https://github.com/DaemonAlex/dps-items) | Item rules for ox_inventory: locked items, glovebox seats and an exploit watch. |
| [dps-furniture](https://github.com/DaemonAlex/dps-furniture) | Puts streamed furniture packs into the qs-housing furniture shop. |
| [dps-shellbrowser](https://github.com/DaemonAlex/dps-shellbrowser) | Staff tool to look at every qs-housing shell and set its door. |
| [dps-signs](https://github.com/DaemonAlex/dps-signs) | Rotates city messages across the SmartSigns road boards. |
| [dps-stationclear](https://github.com/DaemonAlex/dps-stationclear) | Hides map props that are in the way and keeps stray game peds off chosen spots. |
| [dps-citymap](https://github.com/DaemonAlex/dps-citymap) | A ready-made map of the whole city, cut into tiles for in-game screens. |
| [dps-cayo](https://github.com/DaemonAlex/dps-cayo) | Switches on the game's own Cayo Perico island, and nothing else. |
| [dps-aviation](https://github.com/DaemonAlex/dps-aviation) | Flight behaviour: aircraft idle instead of cutting out, sane taxi speed, a real start sequence. |
| [dps-airlines](https://github.com/DaemonAlex/dps-airlines) | Airlines job: passenger flights, cargo, charters, flight school and maintenance. |
| [dps-traintools](https://github.com/DaemonAlex/dps-traintools) | Rider tools for trains: board, sit, get off at a stop, ambient passengers. Pairs with dps-trains. |
| [dps-trains-stock](https://github.com/DaemonAlex/dps-trains-stock) | Train models and carriage sets for the train system. No scripts. Pairs with dps-trains. |
| [dps-traintracks](https://github.com/DaemonAlex/dps-traintracks) | Extra train track data. No scripts. Pairs with dps-trains. |
| [dps-crossings](https://github.com/DaemonAlex/dps-crossings) | Level crossings that close when a train comes. Pairs with dps-trains. |
| [dps-transit](https://github.com/DaemonAlex/dps-transit) | Passenger rail planning and scheduling (older system; dps-trains runs today). |
| [dps-maritime](https://github.com/DaemonAlex/dps-maritime) | Dock work and boat deliveries with progression. |
| [dps-maritime-maps](https://github.com/DaemonAlex/dps-maritime-maps) | Map files for the Jetsam docks, the map half of dps-maritime. |
| [dps-proracing](https://github.com/DaemonAlex/dps-proracing) | Circuit racing with lobbies, an AI practice grid and lap times. |
| [dps-carmenu](https://github.com/DaemonAlex/dps-carmenu) | Staff vehicle browser and spawner over the live Qbox vehicle list. |
| [dps-clothingbrowser](https://github.com/DaemonAlex/dps-clothingbrowser) | Staff tool to browse, identify and export clothing and uniforms. |
| [dps-lootpeds](https://github.com/DaemonAlex/dps-lootpeds) | Loot dead NPCs, with loot tables per model. |
| [dps-hookers](https://github.com/DaemonAlex/dps-hookers) | Adults-only RP (18+), adapted from MH Hookers by MaDHouSe. |
| [dps-weatherbridge](https://github.com/DaemonAlex/dps-weatherbridge) | Lets qb-weathersync and Renewed-Weathersync scripts work with night_natural_disasters. |
| [dps-fixes](https://github.com/DaemonAlex/dps-fixes) | Small server fixes kept in one resource. |
| [dps-bucketfix](https://github.com/DaemonAlex/dps-bucketfix) | Puts players back in the main world after spawning. |
| [dps-unfocus](https://github.com/DaemonAlex/dps-unfocus) | One key that frees a player stuck in a menu. |
| [dps-welcomecam](https://github.com/DaemonAlex/dps-welcomecam) | Aims the first camera a new player sees. |
| [dps-handlingdump](https://github.com/DaemonAlex/dps-handlingdump) | Developer tool: saves the stock handling of every vanilla vehicle. |
| [dps-weaponsounds](https://github.com/DaemonAlex/dps-weaponsounds) | Custom weapon sounds (planning; no code yet). |
| [dps-events](https://github.com/DaemonAlex/dps-events) | Playtime reward events (planning; no code yet). |
