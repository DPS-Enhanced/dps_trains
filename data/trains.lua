-- The models of each train set the lines run, by set number. The numbers and models are kept
-- in shared/variations.lua, so this file and configs/metro.lua can never disagree.
local list = {}
for index, models in pairs(TrainModels) do
    list[#list + 1] = { index = index, models = models }
end
return list
