--!strict
-- Météo : tirage et effets sur le jardin. Aucune API Roblox ici.

local Config = require("./Config")
local Economy = require("./Economy")

local MUTATION_BY_WEATHER: { [string]: string } = {
	snow = "frozen",
	storm = "golden",
	aurora = "rainbow",
}
local MUTATION_CHANCE = 0.1

local Weather = {}

function Weather.pick(rng: () -> number): string
	local total = 0
	for _, entry in Config.Weather do
		total += entry.weight
	end
	local roll = rng() * total
	local acc = 0
	for _, entry in Config.Weather do
		acc += entry.weight
		if roll < acc then
			return entry.id
		end
	end
	return Config.Weather[#Config.Weather].id
end

function Weather.apply(
	weatherId: string,
	garden: { Economy.PlantState },
	now: number,
	rng: () -> number
): { Economy.PlantState }
	local mutation = MUTATION_BY_WEATHER[weatherId]
	local out: { Economy.PlantState } = {}
	for _, plant in garden do
		local copy: Economy.PlantState = {
			id = plant.id,
			mutations = table.clone(plant.mutations),
			plantedAt = plant.plantedAt,
			readyAt = plant.readyAt,
		}
		if mutation ~= nil and #copy.mutations == 0 and rng() < MUTATION_CHANCE then
			table.insert(copy.mutations, mutation)
		elseif weatherId == "rain" and copy.readyAt > now then
			copy.readyAt = now + (copy.readyAt - now) / 2
		end
		table.insert(out, copy)
	end
	return out
end

return Weather
