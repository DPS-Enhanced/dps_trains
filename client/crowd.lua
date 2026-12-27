-- The people on and around the trains (DPS Enhanced, 2026-12-27): who they are and how they look.
-- Used by client/ridertools.lua (riders) and client/platforms.lua (waiting on the platform).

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

-- The game dresses a new ped at random, so the look is rolled too. The cut of the clothes stays the
-- one in the person's photo, which is fully dressed; face, hair and colours differ.
function DressPerson(ped, roll)
    for part = 0, 11 do
        local kinds = GetNumberOfPedDrawableVariations(ped, part)
        if kinds > 0 then
            local kind = (part == 0 or part == 2) and roll(0, kinds - 1) or 0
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

-- ============================================
-- What a rider has in hand, and taking people away again
-- ============================================
-- The same moves and props as in our emote menu, on the upper body only: the legs stay seated.
local HOLDS = {
    text   = { dict = 'cellphone@', clip = 'cellphone_text_read_base', prop = `prop_phone_ing`, bone = 28422 },
    call   = { dict = 'cellphone@', clip = 'cellphone_call_listen_base', prop = `prop_phone_ing`, bone = 28422 },
    book   = { dict = 'cellphone@', clip = 'cellphone_text_read_base', prop = `prop_novel_01`, bone = 6286,
               at = vec3(0.15, 0.03, -0.065), turn = vec3(0.0, 180.0, 90.0) },
    coffee = { dict = 'amb@world_human_drinking@coffee@male@idle_a', clip = 'idle_c', prop = `p_amb_coffeecup_01`, bone = 28422 },
}
local held = {}     -- [ped] = { obj =, dict =, clip = }

function PutAway(ped)
    local thing = held[ped]
    if not thing then return end
    held[ped] = nil
    if DoesEntityExist(thing.obj) then DeleteEntity(thing.obj) end
    if DoesEntityExist(ped) then StopAnimTask(ped, thing.dict, thing.clip, 2.0) end
end

function TakeInHand(ped, name)
    PutAway(ped)
    local how = HOLDS[name]
    if not how or not lib.requestModel(how.prop, 2000) or not lib.requestAnimDict(how.dict, 2000) then return end
    if not DoesEntityExist(ped) then return end
    local pos = GetEntityCoords(ped)
    local obj = CreateObjectNoOffset(how.prop, pos.x, pos.y, pos.z, false, false, false)
    SetModelAsNoLongerNeeded(how.prop)
    if obj == 0 then return end
    local at, turn = how.at or vec3(0.0, 0.0, 0.0), how.turn or vec3(0.0, 0.0, 0.0)
    SetEntityCollision(obj, false, false)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, how.bone), at.x, at.y, at.z, turn.x, turn.y, turn.z,
        true, true, false, true, 1, true)
    TaskPlayAnim(ped, how.dict, how.clip, 3.0, -3.0, -1, 49, 0.0, false, false, false)
    RemoveAnimDict(how.dict)
    held[ped] = { obj = obj, dict = how.dict, clip = how.clip }
end

-- A gang member at a station is only waiting: no gun, no quarrel with players or other gangs.
function JustWaiting(ped)
    RemoveAllPedWeapons(ped, true)
    SetPedRelationshipGroupHash(ped, IsPedMale(ped) and `CIVMALE` or `CIVFEMALE`)
end

-- Somebody made out of sight comes into view softly.
function ShowPerson(ped)
    SetEntityAlpha(ped, 0, false)
    SetEntityVisible(ped, true, false)
    CreateThread(function()
        for alpha = 51, 204, 51 do
            Wait(60)
            if not DoesEntityExist(ped) then return end
            SetEntityAlpha(ped, alpha, false)
        end
        Wait(60)
        if DoesEntityExist(ped) then ResetEntityAlpha(ped) end
    end)
end

function RemovePerson(ped)
    PutAway(ped)
    if GetResourceState('dps_npc') == 'started' then exports.dps_npc:Rest(ped) end
    if DoesEntityExist(ped) then DeleteEntity(ped) end
end

-- ============================================
-- Nobody twice: the people the game itself puts on the street
-- ============================================
local here = {}     -- [model hash] = how many crowds near you have this person
local crowds = 0    -- crowds near you

-- People who live on the street stay away from stations and trains.
local STREET = { 'a_f_m_tramp_01', 'a_f_m_trampbeac_01', 'a_m_m_tramp_01', 'a_m_m_trampbeac_01', 'a_m_o_tramp_01',
    'a_f_m_skidrow_01', 'a_m_m_skidrow_01', 'a_m_y_methhead_01', 'a_f_y_rurmeth_01', 'a_m_m_rurmeth_01', 'a_m_o_acult_01',
    'a_m_o_acult_02', 'a_m_y_acult_01', 'a_m_y_acult_02', 'a_m_m_acult_01', 'a_f_m_fatcult_01', 'a_m_m_hillbilly_01', 'a_m_m_hillbilly_02' }
local STREET_DOES = { 'WORLD_HUMAN_BUM_SLUMPED', 'WORLD_HUMAN_BUM_STANDING', 'WORLD_HUMAN_BUM_FREEWAY', 'WORLD_HUMAN_BUM_WASH' }
local street = {}
for _, model in ipairs(STREET) do street[joaat(model)] = true end

function CrowdIsHere(models, on)
    local before = crowds
    crowds = math.max(0, crowds + (on and 1 or -1))
    if (before > 0) ~= (crowds > 0) then
        for hash in pairs(street) do SetPedModelIsSuppressed(hash, crowds > 0) end
        for _, what in ipairs(STREET_DOES) do SetScenarioTypeEnabled(what, crowds == 0) end
    end
    for _, model in ipairs(models) do
        local hash = joaat(model)
        local n = math.max(0, (here[hash] or 0) + (on and 1 or -1))
        here[hash] = n > 0 and n or nil
        SetPedModelIsSuppressed(hash, n > 0)
    end
end

-- The game stops making them; the ones already walking about go when you are not looking.
CreateThread(function()
    while true do
        Wait(2000)
        if crowds > 0 then
            local me = GetEntityCoords(PlayerPedId())
            for _, ped in ipairs(GetGamePool('CPed')) do
                local model = GetEntityModel(ped)
                local kind = (here[model] or street[model]) and not IsPedAPlayer(ped) and GetEntityPopulationType(ped) or 0
                if kind >= 2 and kind <= 5 and (not IsEntityOnScreen(ped) or #(GetEntityCoords(ped) - me) > 60.0)
                    and (not NetworkGetEntityIsNetworked(ped) or NetworkHasControlOfEntity(ped)) then
                    SetEntityAsMissionEntity(ped, true, true)
                    DeleteEntity(ped)
                end
            end
        end
    end
end)

-- ============================================
-- A station holds only the people we chose
-- ============================================
-- The game puts its own people on benches and at machines: the same face again and again, some with
-- no shirt on, and indoors they run into the walls. They are kept out while you are near; police, medics and anybody in a car may pass.
local ours = {}     -- [stop key] = { spots =, inside =, blocks =, since =, out = }
local SERVES = { [6] = true, [20] = true, [21] = true, [27] = true, [29] = true }

function StationIsOurs(key, stop)
    local old = ours[key]
    if old then
        ours[key] = nil
        for _, id in ipairs(old.blocks) do RemoveScenarioBlockingArea(id, false) end
    end
    if not stop then return end
    local s = { spots = {}, blocks = {}, out = 0 }
    for _, list in ipairs({ stop.spots, stop.benches or {} }) do
        for _, at in ipairs(list) do s.spots[#s.spots + 1] = vec3(at.x, at.y, at.z) end
    end
    local hall = stop.hall
    s.inside = hall and (hall.middle or hall.windows and hall.windows[1].xyz)
    local function block(low, high)
        s.blocks[#s.blocks + 1] = AddScenarioBlockingArea(low.x, low.y, low.z, high.x, high.y, high.z, false, true, true, false)
    end
    if stop.building then
        -- with the steps and doors around it
        s.low, s.high = stop.building.low - vec3(4.0, 4.0, 1.0), stop.building.high + vec3(4.0, 4.0, 1.0)
        s.inside = (stop.building.low + stop.building.high) / 2
    elseif s.inside then
        s.low, s.high = s.inside - vec3(17.0, 17.0, 3.0), s.inside + vec3(17.0, 17.0, 5.0)
    end
    s.box = stop.building ~= nil        -- the box is the building itself, not only around it
    if s.low then block(s.low, s.high) end
    for first = 1, #s.spots, 12 do
        local low, high = s.spots[first], s.spots[first]
        for n = first + 1, math.min(first + 11, #s.spots) do
            local at = s.spots[n]
            low = vec3(math.min(low.x, at.x), math.min(low.y, at.y), math.min(low.z, at.z))
            high = vec3(math.max(high.x, at.x), math.max(high.y, at.y), math.max(high.z, at.z))
        end
        block(low - vec3(3.0, 3.0, 3.0), high + vec3(3.0, 3.0, 4.0))
    end
    ours[key] = s
end

-- Gone at once when nobody looks, else quickly faded.
local going = {}
local function sendAway(ped, seen)
    going[ped] = true
    SetEntityAsMissionEntity(ped, true, true)
    CreateThread(function()
        for alpha = 204, 0, -51 do
            if not seen or not DoesEntityExist(ped) then break end
            SetEntityAlpha(ped, alpha, false)
            Wait(60)
        end
        if DoesEntityExist(ped) then DeleteEntity(ped) end
        going[ped] = nil
    end)
end

local function isIn(s, ped, at, building)
    if building ~= 0 and GetInteriorFromEntity(ped) == building then return true end
    if s.box and at.x > s.low.x and at.x < s.high.x and at.y > s.low.y and at.y < s.high.y and at.z > s.low.z and at.z < s.high.z then return true end
    for _, spot in ipairs(s.spots) do
        if #(at - spot) < 5.0 then return true end
    end
    return false
end

CreateThread(function()
    local closed        -- the hall where the game makes nobody; it can keep one place at a time
    while true do
        Wait(next(ours) and 400 or 2500)
        local mine = PlayerPedId()
        local me = GetEntityCoords(mine)
        local near, best
        for _, s in pairs(ours) do
            local far = s.low and #(me - s.inside)
            if far and (not best or far < best) then near, best = s, far end
        end
        if near ~= closed then
            ClearPedNonCreationArea()
            if near then SetPedNonCreationArea(near.low.x, near.low.y, near.low.z, near.high.x, near.high.y, near.high.z) end
            closed = near
        end
        for key, s in pairs(ours) do
            local building = s.inside and GetInteriorAtCoords(s.inside.x, s.inside.y, s.inside.z + 1.0) or 0
            for _, ped in ipairs(GetGamePool('CPed')) do
                local kind = not IsPedAPlayer(ped) and GetEntityPopulationType(ped) or 0
                if kind >= 2 and kind <= 5 and not going[ped] and IsPedHuman(ped) and not SERVES[GetPedType(ped)] and not IsPedInAnyVehicle(ped, true)
                    and (not NetworkGetEntityIsNetworked(ped) or NetworkHasControlOfEntity(ped)) then
                    local at = GetEntityCoords(ped)
                    if isIn(s, ped, at, building) then
                        local model = GetEntityModel(ped)
                        sendAway(ped, #(at - me) < 40.0 and IsEntityOnScreen(ped))
                        s.out = s.out + 1
                        if s.out <= 12 then
                            lib.print.info(('station %s: one of the game\'s own people sent away, model %s, at %.1f, %.1f'):format(key, model, at.x, at.y))
                        end
                    end
                end
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for key in pairs(ours) do StationIsOurs(key) end
    ClearPedNonCreationArea()
end)
