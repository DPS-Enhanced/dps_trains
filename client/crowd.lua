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
