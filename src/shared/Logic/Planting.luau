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

-- Suite des index à envoyer un par un à Remotes.Plant, en simulant le table.remove du serveur
-- après chaque envoi. Au plus freeSlots envois.
function Planting.queue(bag: { string }, freeSlots: number): { number }
	local remaining = table.clone(bag)
	local out: { number } = {}
	for _ = 1, math.max(0, math.floor(freeSlots)) do
		local index = Planting.bestIndex(remaining)
		if index == nil then
			break
		end
		table.insert(out, index)
		table.remove(remaining, index)
	end
	return out
end

return Planting
