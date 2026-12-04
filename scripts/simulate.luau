--!strict
-- Simulation de progression : un joueur actif (lancer toutes les THROW_INTERVAL s, charge moyenne CHARGE),
-- qui plante ses meilleures plantes, vend le reste et achète l'amélioration la plus rentable.
-- Usage : lune run scripts/simulate [heures]
local Config = require("../src/shared/Logic/Config")
local Throw = require("../src/shared/Logic/Throw")
local Economy = require("../src/shared/Logic/Economy")
local process = require("@lune/process")

local HOURS = tonumber(process.args[1]) or 12
local THROW_INTERVAL = 1.6 -- charge ~1 s + délai serveur 0,6 s
local CHARGE = 0.8
local seed = 12345
local function rng(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

local coins, level, slots = 0, 0, Config.START_SLOTS
local garden: { number } = {} -- revenus/s des plantes plantées (on ignore la maturité pour l'ordre de grandeur)
local reached: { [string]: number } = { prairie = 0 }
local t = 0
local function income(): number
	local s = 0
	for _, v in garden do s += v end
	return s
end
local function plant(value: number, sell: number)
	if #garden < slots then
		table.insert(garden, value)
		table.sort(garden)
	elseif value > garden[1] then
		coins += sell * 0 -- l'ancienne retourne au sac puis est vendue : approx. on la vend
		garden[1] = value
		table.sort(garden)
	else
		coins += sell
	end
end
local log = {}
while t < HOURS * 3600 do
	t += THROW_INTERVAL
	coins += income() * THROW_INTERVAL
	local distance = Throw.distance(Throw.strengthAt(level), CHARGE)
	local biome = Throw.biomeAt(distance)
	if reached[biome] == nil then
		reached[biome] = t
		table.insert(log, string.format("%-9s atteint à %6.1f min (force niv %d, %d cases, %.0f pièces/s)", biome, t / 60, level, slots, income()))
	end
	local id = Throw.rollPlant(distance, 1, rng)
	local value = Economy.plantIncome({ id = id, mutations = {}, plantedAt = 0, readyAt = 0 })
	plant(value, Economy.sellValue(id))
	-- achats : le moins cher entre force et case
	while true do
		local sc = Economy.strengthCost(level)
		local cc = if slots < Config.MAX_SLOTS then Economy.slotCost(slots + 1) else math.huge
		if math.min(sc, cc) > coins then break end
		if sc <= cc then coins -= sc; level += 1 else coins -= cc; slots += 1 end
	end
end
for _, line in log do print(line) end
print(string.format("Après %d h : force niv %d, %d cases, %.3g pièces/s", HOURS, level, slots, income()))
