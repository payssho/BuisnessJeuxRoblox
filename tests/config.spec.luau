--!strict
local expect = require("./expect")
local Config = require("../src/shared/Logic/Config")

local DISTANCES = { 0, 100, 500, 2000, 10000, 50000, 250000, 1000000 }
local INCOMES = { 1, 5, 25, 120, 600, 3000, 15000, 80000 }
local BIOME_IDS = { "prairie", "verger", "desert", "marais", "montagne", "glacier", "volcan", "ciel" }
local RARITY_IDS = { "common", "rare", "epic", "legendary", "mythic" }

return {
	["8 biomes dans l'ordre avec distances et revenus"] = function()
		expect(#Config.Biomes):toBe(8)
		for i, biome in Config.Biomes do
			expect(biome.id):toBe(BIOME_IDS[i])
			expect(biome.minDistance):toBe(DISTANCES[i])
			expect(biome.baseIncome):toBe(INCOMES[i])
			expect(#biome.name > 0):toBeTruthy()
		end
	end,

	["raretes: ids, poids, multiplicateurs, maturite"] = function()
		local weights = { 60, 25, 10, 4, 1 }
		local mults = { 1, 3, 10, 40, 200 }
		local maturity = { 0, 0, 300, 1800, 7200 }
		expect(#Config.Rarities):toBe(5)
		for i, r in Config.Rarities do
			expect(r.id):toBe(RARITY_IDS[i])
			expect(r.weight):toBe(weights[i])
			expect(r.mult):toBe(mults[i])
			expect(r.maturity):toBe(maturity[i])
		end
	end,

	["somme des poids de rarete = 100"] = function()
		local sum = 0
		for _, r in Config.Rarities do
			sum += r.weight
		end
		expect(sum):toBe(100)
	end,

	["40 plantes, une par biome et rarete"] = function()
		local count = 0
		for id, plant in Config.Plants do
			count += 1
			expect(plant.id):toBe(id)
			expect(id):toBe(plant.biome .. "_" .. plant.rarity)
			expect(#plant.name > 0):toBeTruthy()
		end
		expect(count):toBe(40)
		for _, b in BIOME_IDS do
			for _, r in RARITY_IDS do
				expect(Config.Plants[b .. "_" .. r] ~= nil):toBeTruthy()
			end
		end
	end,

	["noms de plantes uniques"] = function()
		local seen: { [string]: boolean } = {}
		for _, plant in Config.Plants do
			expect(seen[plant.name]):toBe(nil)
			seen[plant.name] = true
		end
	end,

	["mutations"] = function()
		expect(Config.Mutations.golden.mult):toBe(2)
		expect(Config.Mutations.giant.mult):toBe(3)
		expect(Config.Mutations.frozen.mult):toBe(5)
		expect(Config.Mutations.rainbow.mult):toBe(10)
	end,

	["meteo: ids et poids"] = function()
		local ids = { "sunny", "rain", "snow", "storm", "aurora" }
		local weights = { 40, 25, 15, 15, 5 }
		expect(#Config.Weather):toBe(5)
		for i, w in Config.Weather do
			expect(w.id):toBe(ids[i])
			expect(w.weight):toBe(weights[i])
		end
	end,

	["constantes"] = function()
		expect(Config.THROW_COOLDOWN):toBe(0.6)
		expect(Config.OFFLINE_CAP):toBe(28800)
		expect(Config.OFFLINE_RATE):toBe(0.5)
		expect(Config.START_SLOTS):toBe(6)
		expect(Config.MAX_SLOTS):toBe(24)
		expect(Config.WEATHER_PERIOD):toBe(600)
		expect(Config.MAX_PLANTS_PER_SERVER):toBe(300)
	end,
	["Monetization : ids, prix et packs"] = function()
		local M = Config.Monetization
		local passes = { "coins2x", "strength2x", "autoThrow", "slots6", "vip", "superLuck" }
		local products =
			{ "starter", "luck15", "instantGrow", "forceWeather", "coins25", "coins99", "coins299", "coins999", "mysterySeed", "wheelSpin" }
		for _, key in passes do
			expect(type(M.Passes[key])):toBe("number")
			expect(type(M.Prices[key])):toBe("number")
		end
		for _, key in products do
			expect(type(M.Products[key])):toBe("number")
			expect(type(M.Prices[key])):toBe("number")
		end
		expect(M.Prices.coins2x):toBe(99)
		expect(M.Prices.strength2x):toBe(149)
		expect(M.Prices.autoThrow):toBe(199)
		expect(M.Prices.slots6):toBe(249)
		expect(M.Prices.vip):toBe(399)
		expect(M.Prices.superLuck):toBe(1199)
		expect(M.Prices.starter):toBe(49)
		expect(M.Prices.luck15):toBe(39)
		expect(M.Prices.wheelSpin):toBe(25)
		expect(M.Prices.instantGrow):toBe(19)
		expect(M.Prices.forceWeather):toBe(99)
		expect(M.Prices.coins25):toBe(25)
		expect(M.Prices.coins99):toBe(99)
		expect(M.Prices.coins299):toBe(299)
		expect(M.Prices.coins999):toBe(999)
		expect(M.Prices.mysterySeed):toBe(29)
		expect(M.CoinPacks.coins999.floor):toBe(15000)
		expect(M.CoinPacks.coins999.seconds):toBe(21600)
		expect(Config.MAX_TOTAL_SLOTS):toBe(30)
	end,
	["chance de mutation Géante à la plantation"] = function()
		expect(Config.GIANT_CHANCE):toBe(0.05)
		expect(Config.Mutations.giant ~= nil):toBeTruthy()
	end,
	["biome : distances géantes et NaN ne font pas d'erreur"] = function()
		local Throw = require("../src/shared/Logic/Throw")
		expect(Throw.biomeAt(5000000)):toBe("ciel")
		expect(Throw.biomeAt(1e300)):toBe("ciel")
		expect(Throw.biomeAt(math.huge)):toBe("ciel")
		expect(Throw.biomeAt(0 / 0)):toBe(Config.Biomes[1].id)
		expect(Throw.biomeAt(-5)):toBe(Config.Biomes[1].id)
	end,
}
