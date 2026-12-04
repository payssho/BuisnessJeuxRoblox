--!strict
-- Roue de la chance : tours disponibles, tirage d'une case, probabilités, nouveaux biomes. Aucune API Roblox ici.
-- Données : profile.wheel = { lastFreeDay, bonusSpins, biomesSeen }. Le jour est le jour UTC (floor(now / 86400)).

local Config = require("./Config")

export type Segment = { id: string, kind: string, weight: number, seconds: number?, floor: number?, rarity: string? }
export type WheelState = { lastFreeDay: number, bonusSpins: number, biomesSeen: { [string]: boolean } }

local Wheel = {}

Wheel.SEGMENTS = Config.Wheel.SEGMENTS :: { Segment }
Wheel.COUNT = #Wheel.SEGMENTS

local TOTAL_WEIGHT = 0
for _, segment in Wheel.SEGMENTS do
	TOTAL_WEIGHT += segment.weight
end

local function bonusOf(wheel: WheelState): number
	local n = wheel.bonusSpins
	return if type(n) == "number" and n == n and n > 0 then math.floor(n) else 0
end

-- Le tour gratuit du jour n'est pas encore pris.
function Wheel.freeAvailable(wheel: WheelState, dayIndex: number): boolean
	return wheel.lastFreeDay ~= dayIndex
end

-- Tours utilisables maintenant : le gratuit du jour (0 ou 1) + les tours en réserve.
function Wheel.spinsAvailable(wheel: WheelState, dayIndex: number): number
	return bonusOf(wheel) + (if Wheel.freeAvailable(wheel, dayIndex) then 1 else 0)
end

-- Consomme un tour : le gratuit du jour d'abord, puis un tour en réserve. Renvoie "free", "bonus" ou nil (aucun tour).
function Wheel.consume(wheel: WheelState, dayIndex: number): string?
	if Wheel.freeAvailable(wheel, dayIndex) then
		wheel.lastFreeDay = dayIndex
		return "free"
	end
	local bonus = bonusOf(wheel)
	if bonus > 0 then
		wheel.bonusSpins = bonus - 1
		return "bonus"
	end
	return nil
end

-- Indice de la case tirée (1..8) selon les poids. rng() dans [0, 1[.
function Wheel.pick(rng: () -> number): number
	local target = math.clamp(rng(), 0, 1 - 1e-9) * TOTAL_WEIGHT
	local acc = 0
	for i, segment in Wheel.SEGMENTS do
		acc += segment.weight
		if target < acc then
			return i
		end
	end
	return Wheel.COUNT
end

-- Probabilités en pourcentage, dans l'ordre des cases ; la somme fait 100.
function Wheel.odds(): { { id: string, percent: number } }
	local out = {}
	for _, segment in Wheel.SEGMENTS do
		table.insert(out, { id = segment.id, percent = segment.weight / TOTAL_WEIGHT * 100 })
	end
	return out
end

-- Biomes atteints (distance >= minDistance) et pas encore fêtés, du plus proche au plus lointain.
-- Le premier biome (Prairie) compte comme déjà vu au départ.
function Wheel.newBiomes(seen: { [string]: boolean }, maxDistance: number): { string }
	local out = {}
	for i, biome in Config.Biomes do
		if i > 1 and seen[biome.id] ~= true and maxDistance >= biome.minDistance then
			table.insert(out, biome.id)
		end
	end
	return out
end

-- Marque des biomes comme fêtés.
function Wheel.markSeen(wheel: WheelState, biomes: { string })
	for _, id in biomes do
		wheel.biomesSeen[id] = true
	end
end

return Wheel
