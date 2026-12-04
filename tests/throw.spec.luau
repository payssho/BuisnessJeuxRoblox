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
}
