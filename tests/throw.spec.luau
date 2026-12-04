--!strict
local expect = require("./expect")
local Throw = require("../src/shared/Logic/Throw")

local function seeded(seed: number): () -> number
	local s = seed
	return function()
		s = s * 16807 % 2147483647
		return s / 2147483647
	end
end

return {
	["strengthAt(0) vaut 40"] = function()
		expect(Throw.strengthAt(0)):toBe(40)
	end,
	["strengthAt croit de 1.35 par niveau"] = function()
		expect(Throw.strengthAt(2)):toBeCloseTo(40 * 1.8225)
		expect(Throw.strengthAt(10)):toBeCloseTo(40 * 1.35 ^ 10)
	end,
	["distance charge pleine, nulle, bornee"] = function()
		expect(Throw.distance(40, 1)):toBe(40)
		expect(Throw.distance(40, 0)):toBe(10)
		expect(Throw.distance(40, 1.5)):toBe(40)
		expect(Throw.distance(40, -2)):toBe(10)
	end,
	["biomeAt"] = function()
		expect(Throw.biomeAt(99)):toBe("prairie")
		expect(Throw.biomeAt(100)):toBe("verger")
		expect(Throw.biomeAt(5e6)):toBe("ciel")
		expect(Throw.biomeAt(-5)):toBe("prairie")
		expect(Throw.biomeAt(0 / 0)):toBe("prairie")
	end,
	["rollRarity extremes"] = function()
		expect(Throw.rollRarity(1, function() return 0 end)):toBe("common")
		expect(Throw.rollRarity(1, function() return 0.9999 end)):toBe("mythic")
	end,
	["rollPlant compose biome et rarete"] = function()
		expect(Throw.rollPlant(100, 1, function() return 0 end)):toBe("verger_common")
	end,
	["la chance augmente les non-Communes"] = function()
		local function count(luck: number): number
			local rng = seeded(12345)
			local n = 0
			for _ = 1, 10000 do
				if Throw.rollRarity(luck, rng) ~= "common" then
					n += 1
				end
			end
			return n
		end
		expect(count(2) > count(1)):toBe(true)
	end,
	["niveaux très élevés : portée finie jusqu'à 1000, infinie (sans erreur ni NaN) au-delà"] = function()
		local s = Throw.strengthAt(1000)
		expect(s == s and s < math.huge):toBe(true)
		local d = Throw.distance(s, 1)
		expect(d == d and d < math.huge):toBe(true)
		local huge = Throw.strengthAt(1e6)
		expect(huge == math.huge):toBe(true)
		local far = Throw.distance(huge, 1)
		expect(far == math.huge):toBe(true)
		expect(Throw.biomeAt(far)):toBe("ciel")
	end,
	["NaN : aucune erreur, biome de départ"] = function()
		local nan = 0 / 0
		expect(type(Throw.strengthAt(nan))):toBe("number")
		expect(type(Throw.distance(nan, nan))):toBe("number")
		expect(type(Throw.distance(100, nan))):toBe("number")
		expect(Throw.biomeAt(Throw.distance(nan, 0.5))):toBe(Throw.biomeAt(0))
	end,
	["displayOdds : somme exactement 100, une décimale"] = function()
		for _, luck in { 1, 1.2, 2, 2.4, 4, 4.8 } do
			local total = 0
			for _, entry in Throw.displayOdds(luck) do
				total += entry.percent * 10
				expect(entry.percent * 10 % 1):toBeCloseTo(0)
			end
			expect(math.floor(total + 0.5)):toBe(1000)
		end
	end,
}
