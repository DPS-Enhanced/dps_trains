-- Which train set (the game calls it a "variation") each line runs.
--
-- The game keeps a numbered list of train sets. Its own sets come first, and an add-on's
-- trains.xml (TRAINCONFIGS_FILE) appends after them. prompt_train_bullet appends one set,
-- the AERION bullet train, which Prompt says lands at 28 on Enhanced. The game's own metro
-- is the last of the game's sets, so it sits one before that: 27.
--
-- These two numbers are the guess. On every train it creates, the client logs which model
-- it actually got (dps_core log: "[dps_trains] variation N gave ..."). If a line runs the
-- wrong train, set the right number in server.cfg without touching this file:
--
--     setr dps_trains:metroVariation 27
--     setr dps_trains:bulletVariation 28
--
-- `setr`, not `set`: the client reads these too.

TrainVariations = {
    metro  = GetConvarInt('dps_trains:metroVariation', 27),
    bullet = GetConvarInt('dps_trains:bulletVariation', 28),
    -- The bullet trains run only while prompt_train_bullet is running. Without it the bullet
    -- train set does not exist, and asking the game for a set it does not have crashes clients.
    bulletOn = GetResourceState('prompt_train_bullet') == 'started',
}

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
