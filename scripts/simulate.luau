--!strict
-- Simulation de progression avec les VRAIES formules (Throw, Economy, Rebirth, Config) : un joueur actif
-- lance toutes les THROW_INTERVAL s à la charge CHARGE, plante si une case est libre sinon remplace la plus faible
-- (l'ancienne est vendue), sinon vend ; achète au plus tôt le moins cher entre force et case ; ignore la
-- maturité et les mutations. Deux politiques : sans Renaissance, et Renaissance dès qu'elle est abordable.
-- Usage : lune run scripts/simulate [heures] [cases par achat : 2 (jeu réel) ou 1]
local Config = require("../src/shared/Logic/Config")
local Throw = require("../src/shared/Logic/Throw")
local Economy = require("../src/shared/Logic/Economy")
local Rebirth = require("../src/shared/Logic/Rebirth")
local process = require("@lune/process")

local HOURS = tonumber(process.args[1]) or 25
local SLOTS_PER_BUY = tonumber(process.args[2]) or 2 -- UpgradeService.SLOTS_PER_PURCHASE
local THROW_INTERVAL = 1.6 -- charge ~1 s + délai serveur 0,6 s
local CHARGE = 0.8

-- Courbe visée (minutes de jeu actif cumulées) : le test tolère ±30 %.
local TARGET: { [string]: number } = { verger = 3, desert = 10, marais = 35, montagne = 75, glacier = 166, volcan = 373, ciel = 756 }

type Result = { reached: { [string]: number }, rebirths: number, level: number, slots: number, income: number, rebirthAt: { number } }

local function run(useRebirth: boolean): Result
	local seed = 12345
	local function rng(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end

	local coins, level, slots, n = 0, 0, Config.START_SLOTS, 0
	local garden: { { income: number, sell: number } } = {} -- trié par revenu croissant
	local reached: { [string]: number } = { prairie = 0 }
	local rebirthAt = {}
	local t = 0

	local function baseIncome(): number
		local s = 0
		for _, p in garden do
			s += p.income
		end
		return s * Rebirth.incomeMult(n)
	end

	while t < HOURS * 3600 do
		t += THROW_INTERVAL
		coins += baseIncome() * THROW_INTERVAL
		local distance = Throw.distance(Throw.strengthAt(level) * Rebirth.strengthMult(n), CHARGE)
		local biome = Throw.biomeAt(distance)
		if reached[biome] == nil then
			reached[biome] = t / 60
		end
		local id = Throw.rollPlant(distance, 1, rng)
		local value = Economy.plantIncome({ id = id, mutations = {}, plantedAt = 0, readyAt = 0 })
		local sell = Economy.sellValue(id, Rebirth.incomeMult(n))
		if #garden < slots then
			table.insert(garden, { income = value, sell = sell })
			table.sort(garden, function(a, b) return a.income < b.income end)
		elseif value > garden[1].income then
			coins += garden[1].sell
			garden[1] = { income = value, sell = sell }
			table.sort(garden, function(a, b) return a.income < b.income end)
		else
			coins += sell
		end
		-- Renaissance dès qu'elle est abordable.
		if useRebirth and Rebirth.canRebirth(coins, n) then
			n += 1
			coins, level, slots, garden = 0, 0, Config.START_SLOTS, {}
			table.insert(rebirthAt, t / 60)
		end
		-- Achats : le moins cher entre force et case.
		while true do
			local sc = Economy.strengthCost(level)
			local cc = if slots < Config.MAX_SLOTS then Economy.slotCost(slots + 1) else math.huge
			if math.min(sc, cc) > coins then
				break
			end
			if sc <= cc then
				coins -= sc
				level += 1
			else
				coins -= cc
				slots = math.min(slots + SLOTS_PER_BUY, Config.MAX_SLOTS)
			end
		end
	end
	return { reached = reached, rebirths = n, level = level, slots = slots, income = baseIncome(), rebirthAt = rebirthAt }
end

local function report(title: string, r: Result)
	print(title)
	for _, biome in Config.Biomes do
		local minutes = r.reached[biome.id]
		local target = TARGET[biome.id]
		local text = if minutes then string.format("%8.1f min", minutes) else "  non atteint"
		local gap = ""
		if minutes and target then
			gap = string.format("  (cible %d min, %+.0f %%)", target, (minutes / target - 1) * 100)
		end
		print(string.format("  %-9s %s%s", biome.name, text, gap))
	end
	print(string.format("  Après %g h : %d renaissances, force niv %d, %d cases, %.3g pièces/s", HOURS, r.rebirths, r.level, r.slots, r.income))
	if #r.rebirthAt > 0 then
		local parts = {}
		for i, m in r.rebirthAt do
			table.insert(parts, string.format("%d:%.0f", i, m))
		end
		print("  Renaissances (n:minute) " .. table.concat(parts, " "))
	end
end

print(string.format("Simulation %g h, %d case(s) par achat, un lancer toutes les %.1f s à la charge %.1f", HOURS, SLOTS_PER_BUY, THROW_INTERVAL, CHARGE))
report("Avec Renaissance dès que possible", run(true))
report("Sans Renaissance", run(false))
