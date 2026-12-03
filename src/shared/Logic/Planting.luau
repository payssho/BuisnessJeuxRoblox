--!strict
-- Choix des plantes à planter depuis le sac (bouton « Planter le meilleur »). Aucune API Roblox ici.

local Economy = require("./Economy")

local Planting = {}

-- Revenu par seconde d'une plante fraîchement plantée (sans mutation).
function Planting.freshIncome(plantId: string): number
	return Economy.plantIncome({ id = plantId, mutations = {}, plantedAt = 0, readyAt = 0 })
end

-- Index de la plante la plus rentable du sac (le premier en cas d'égalité), nil si le sac est vide.
function Planting.bestIndex(bag: { string }): number?
	local best: number? = nil
	local bestIncome = -math.huge
	for i, plantId in bag do
		local income = Planting.freshIncome(plantId)
		if income > bestIncome then
			best = i
			bestIncome = income
		end
	end
	return best
end

-- Jardin plein : index de la plante la plus faible (revenu avec mutations, la première en cas d'égalité)
-- si la plante newId, fraîchement plantée, rapporte strictement plus ; sinon nil.
function Planting.replacementIndex(garden: { Economy.PlantState }, newId: string): number?
	local weakest: number? = nil
	local weakestIncome = math.huge
	for i, plant in garden do
		local income = Economy.plantIncome(plant)
		if income < weakestIncome then
			weakest = i
			weakestIncome = income
		end
	end
	if weakest ~= nil and Planting.freshIncome(newId) > weakestIncome then
		return weakest
	end
	return nil
end

-- Suite des index à envoyer un par un à Remotes.Plant, en simulant le serveur après chaque envoi :
-- case libre → la plante quitte le sac (table.remove) ; jardin plein → elle remplace la plus faible,
-- qui reprend sa place dans le sac. S'arrête quand plus rien n'améliore le revenu ; au plus #bag envois.
-- garden (facultatif) : plantes déjà en terre, non modifiées.
function Planting.queue(bag: { string }, freeSlots: number, garden: { Economy.PlantState }?): { number }
	local remaining = table.clone(bag)
	local simGarden = table.clone(garden or {})
	local free = math.max(0, math.floor(freeSlots))
	local out: { number } = {}
	for _ = 1, #bag do
		local index = Planting.bestIndex(remaining)
		if index == nil then
			break
		end
		local plantId = remaining[index]
		local fresh = { id = plantId, mutations = {}, plantedAt = 0, readyAt = 0 }
		if free > 0 then
			free -= 1
			table.remove(remaining, index)
			table.insert(simGarden, fresh)
		else
			local weakest = Planting.replacementIndex(simGarden, plantId)
			if weakest == nil then
				break
			end
			remaining[index] = simGarden[weakest].id
			simGarden[weakest] = fresh
		end
		table.insert(out, index)
	end
	return out
end

return Planting
