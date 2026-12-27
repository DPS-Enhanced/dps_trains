-- Which train set (the game calls it a "variation") each line runs.
--
-- The game keeps a numbered list of train sets. Its own sets come first, and an add-on's
-- trains.xml (TRAINCONFIGS_FILE) appends after them. The game has 28 freight sets (0-27)
-- and then its metro, so the metro is 28 (since game build 3407, which added a set).
-- Seen on Enhanced 2026-12-06: "variation 28 gave engine 868868440, expected 868868440:
-- right". 27 is freight_config27; asked for as a metro it fails to create.
-- prompt_train_bullet appends one set after the game's own, so the bullet train should be
-- 29 (Prompt's notes say 28; that was one off for the metro too). Not yet seen in game.
--
-- On every train it creates, the client logs which model it actually got (dps_core log:
-- "[dps_trains] variation N gave ..."). If a line runs the wrong train, set the right
-- number in server.cfg without touching this file:
--
--     setr dps_trains:metroVariation 28
--     setr dps_trains:bulletVariation 29
--
-- `setr`, not `set`: the client reads these too.

TrainVariations = {
    metro  = GetConvarInt('dps_trains:metroVariation', 28),
    bullet = GetConvarInt('dps_trains:bulletVariation', 29),
    -- The bullet trains run only while prompt_train_bullet is running. Without it the bullet
    -- train set does not exist, and asking the game for a set it does not have crashes clients.
    bulletOn = GetResourceState('prompt_train_bullet') == 'started',
    -- The Streak passenger train, from the streak_train pack. Same rule: only while the pack runs.
    streak = GetConvarInt('dps_trains:streakVariation', 29),
}
-- One passenger train type on the big loop at a time; the bullet train goes first.
TrainVariations.streakOn = not TrainVariations.bulletOn and GetResourceState('streak_train') == 'started'

-- What each set is made of. The client loads these models before it creates the train, and
-- checks the engine it got against the first one.
TrainModels = {
    [TrainVariations.metro] = { `metrotrain` },
    -- the game's own mixed freight (freight_config2), on the big loop while the bullet pack is off
    [2] = { `freight`, `freightcont2`, `freightcont1`, `freightgrain`, `tankercar`, `freightcar` },
}
if TrainVariations.bulletOn then
    TrainModels[TrainVariations.bullet] = { `prompt_bt_head`, `prompt_bt_bistro`, `prompt_bt_pass`, `prompt_bt_tail` }
end
if TrainVariations.streakOn then
    TrainModels[TrainVariations.streak] = { `streak42`, `streakc` }
end
