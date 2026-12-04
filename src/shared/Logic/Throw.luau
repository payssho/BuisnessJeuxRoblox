--!strict
-- Formules de lancer et tirage de plante. Aucune API Roblox ici.

local Config = require("./Config")

local Throw = {}

function Throw.strengthAt(level: number): number
	return 40 * 1.35 ^ level
end

function Throw.distance(strength: number, charge: number): number
	local c = math.clamp(charge, 0, 1)
	return strength * (0.25 + 0.75 * c)
end

function Throw.biomeAt(distance: number): string
	local result = Config.Biomes[1].id
	-- NaN : toute comparaison est fausse, on reste sur le premier biome.
	for _, biome in Config.Biomes do
		if biome.minDistance <= distance then
			result = biome.id
		end
	end
	return result
end

function Throw.rollRarity(luck: number, rng: () -> number): string
	local weights = {}
	local total = 0
	for i, rarity in Config.Rarities do
		local w = rarity.weight
		if i > 1 then
			w *= luck
		end
		weights[i] = w
		total += w
	end
	local target = rng() * total
	local acc = 0
	for i, rarity in Config.Rarities do
		acc += weights[i]
		if target < acc then
			return rarity.id
		end
	end
	return Config.Rarities[#Config.Rarities].id
end

-- Probabilités affichées (en %) d'un tirage de rareté pour une chance donnée : mêmes poids que rollRarity.
function Throw.rarityOdds(luck: number): { { id: string, percent: number } }
	local total = 0
	for i, rarity in Config.Rarities do
		total += if i > 1 then rarity.weight * luck else rarity.weight
	end
	local out = {}
	for i, rarity in Config.Rarities do
		local w = if i > 1 then rarity.weight * luck else rarity.weight
		table.insert(out, { id = rarity.id, percent = w / total * 100 })
	end
	return out
end

function Throw.rollPlant(distance: number, luck: number, rng: () -> number): string
	return Throw.biomeAt(distance) .. "_" .. Throw.rollRarity(luck, rng)
end

return Throw
