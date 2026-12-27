-- The people on and around the trains (DPS Enhanced, 2026-12-27): who they are and how they look.
-- Used by client/ridertools.lua (riders) and client/platforms.lua (waiting on the platform).

local CROWDS = require "data.crowds"

-- Dice that fall the same in every player's game: the same seeds give the same rolls, so everybody
-- sees the same people in the same places. Called like math.random.
function SharedDice(...)
    local s = 2166136261
    for _, seed in ipairs({ ... }) do s = ((s ~ seed) * 16777619) & 0xFFFFFFFF end
    return function(a, b)
        if not b then a, b = 1, a end
        s = (s * 1664525 + 1013904223) & 0xFFFFFFFF
        return a + (s >> 8) % (b - a + 1)
    end
end

-- The game dresses a new ped at random, so the look is rolled too.
function DressPerson(ped, roll)
    for part = 0, 11 do
        local kinds = GetNumberOfPedDrawableVariations(ped, part)
        if kinds > 0 then
            local kind = roll(0, kinds - 1)
            local colours = GetNumberOfPedTextureVariations(ped, part, kind)
            local colour = colours > 0 and roll(0, colours - 1) or 0
            if colours > 0 and IsPedComponentVariationValid(ped, part, kind, colour) then
                SetPedComponentVariation(ped, part, kind, colour, 0)
            else
                SetPedComponentVariation(ped, part, 0, 0, 0)
            end
        end
    end
    ClearAllPedProps(ped)
end

-- Who this is: mostly people from the area, some from anywhere, now and then a rare
-- one. As many women as men, and nobody twice on one train while there is a choice.
function PickPerson(area, met, roll)
    local model
    for _ = 1, 6 do
        local list = roll(CROWDS.rareOneIn) == 1 and CROWDS.rare
            or roll(100) <= CROWDS.localShare and CROWDS.areas[area] or CROWDS.anywhere
        local people = roll(2) == 1 and list.women or list.men
        model = people[roll(#people)]
        if not met[model] then break end
    end
    met[model] = true
    return model
end
