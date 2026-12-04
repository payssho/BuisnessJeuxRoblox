--!strict
-- Économie : revenu, coûts, multiplicateurs. Aucune API Roblox ici.

local Config = require("./Config")

export type PlantState = { id: string, mutations: { string }, plantedAt: number, readyAt: number }
export type IncomeBoosts = { coins2x: boolean, friend: boolean, group: boolean, coins3x: boolean?, rebirthMult: number? }
export type LuckBoosts = { vip: boolean, superLuck: boolean, luckBoostUntil: number, paidLuckUntil: number? }

local Economy = {}

local biomeIncome: { [string]: number } = {}
for _, biome in Config.Biomes do
	biomeIncome[biome.id] = biome.baseIncome
end
local rarityMult: { [string]: number } = {}
for _, rarity in Config.Rarities do
	rarityMult[rarity.id] = rarity.mult
end

-- Revenu par seconde d'une plante (0 si l'id est inconnu ; mutations inconnues ignorées).
function Economy.plantIncome(plant: PlantState): number
	local def = Config.Plants[plant.id]
	if def == nil then
		return 0
	end
	local income = (biomeIncome[def.biome] or 0) * (rarityMult[def.rarity] or 0)
	for _, mutationId in plant.mutations do
		local mutation = Config.Mutations[mutationId]
		if mutation then
			income *= mutation.mult
		end
	end
	return income
end

-- Prix de vente d'une plante du sac : 10 s de revenu d'une plante fraîche (sans mutation), au moins 5.
-- incomeMult : multiplicateur de Renaissance (Rebirth.incomeMult), 1 par défaut.
function Economy.sellValue(plantId: string, incomeMult: number?): number
	local income = Economy.plantIncome({ id = plantId, mutations = {}, plantedAt = 0, readyAt = 0 })
	return math.max(5, math.floor(income * 10 * (incomeMult or 1)))
end

-- Prix d'une plante retirée du jardin quand le sac est plein : prix de vente × multiplicateurs de ses mutations.
function Economy.uprootValue(plant: PlantState, incomeMult: number?): number
	local value = Economy.sellValue(plant.id, incomeMult)
	for _, mutationId in plant.mutations do
		local mutation = Config.Mutations[mutationId]
		if mutation then
			value *= mutation.mult
		end
	end
	return value
end

function Economy.incomePerSecond(garden: { PlantState }, now: number, boosts: IncomeBoosts): number
	local base = 0
	for _, plant in garden do
		if plant.readyAt <= now then
			base += Economy.plantIncome(plant)
		end
	end
	local social = 1 + (if boosts.friend then 0.10 else 0) + (if boosts.group then 0.05 else 0)
	-- x2 (pass) et x3 (boost 10 min) se multiplient : x6 ensemble.
	-- Renaissance : multiplicateur permanent (Rebirth.incomeMult), absent = 1.
	local rebirth = boosts.rebirthMult
	return base
		* (if boosts.coins2x then 2 else 1)
		* (if boosts.coins3x == true then 3 else 1)
		* social
		* (if type(rebirth) == "number" and rebirth == rebirth then rebirth else 1)
end

-- Coût pour passer le niveau de force L -> L+1.
function Economy.strengthCost(level: number): number
	return math.floor(4000 * 1.8 ^ level)
end

-- Coût de la case n (la 7e case est la première payante).
function Economy.slotCost(slotNumber: number): number
	return math.floor(16000 * 2.6 ^ (slotNumber - 7))
end

-- Pièces d'un pack Robux : au moins `floor`, sinon `seconds` de revenu courant (arrondi bas).
function Economy.packCoins(floor: number, seconds: number, incomePerSecond: number): number
	local income = if incomePerSecond == incomePerSecond and incomePerSecond > 0 then incomePerSecond else 0
	return math.max(floor, math.floor(income * seconds))
end

-- Multiplicateur de chance effectif. restricted = objets aléatoires payants restreints (PolicyService) :
-- toute chance achetée en Robux est ignorée (VIP +20 %, Super Chance, boost payant paidLuckUntil) ;
-- la chance gratuite (roue, saison : luckBoostUntil) reste. Un seul x2 temporel, jamais cumulé.
function Economy.luck(boosts: LuckBoosts, now: number, restricted: boolean?): number
	local luck = 1
	if boosts.vip and restricted ~= true then
		luck *= 1.2
	end
	if boosts.superLuck and restricted ~= true then
		luck *= 2
	end
	local paid = restricted ~= true and (boosts.paidLuckUntil or 0) > now
	if boosts.luckBoostUntil > now or paid then
		luck *= 2
	end
	return luck
end

return Economy
