--!strict
local expect = require("./expect")
local Wheel = require("../src/shared/Logic/Wheel")
local Config = require("../src/shared/Logic/Config")
local Throw = require("../src/shared/Logic/Throw")

local function fresh(): Wheel.WheelState
	return { lastFreeDay = -1, bonusSpins = 0, biomesSeen = {} }
end

return {
	["8 cases, poids entiers positifs"] = function()
		expect(#Wheel.SEGMENTS):toBe(8)
		local total = 0
		for _, segment in Wheel.SEGMENTS do
			total += segment.weight
		end
		expect(total):toBe(100) -- le poids est directement le pourcentage affiché
		local ids: { [string]: boolean } = {}
		for _, segment in Wheel.SEGMENTS do
			expect(segment.weight > 0):toBe(true)
			expect(ids[segment.id]):toBe(nil)
			ids[segment.id] = true
		end
	end,
	["odds : somme 100, une entrée par case dans l'ordre"] = function()
		local odds = Wheel.odds()
		local sum = 0
		for i, entry in odds do
			sum += entry.percent
			expect(entry.id):toBe(Wheel.SEGMENTS[i].id)
		end
		expect(#odds):toBe(8)
		expect(sum):toBeCloseTo(100, 1e-9)
	end,
	["pick : rng 0 -> case 1, rng proche de 1 -> case 8"] = function()
		expect(Wheel.pick(function()
			return 0
		end)):toBe(1)
		expect(Wheel.pick(function()
			return 0.9999999
		end)):toBe(8)
		expect(Wheel.pick(function()
			return 1
		end)):toBe(8)
	end,
	["pick : toutes les cases sont atteignables, fréquences proportionnelles aux poids"] = function()
		local counts: { [number]: number } = {}
		local steps = 10000
		for n = 0, steps - 1 do
			local i = Wheel.pick(function()
				return n / steps
			end)
			counts[i] = (counts[i] or 0) + 1
		end
		for i, segment in Wheel.SEGMENTS do
			expect(counts[i]):toBe(segment.weight * steps / 100)
		end
	end,
	["tour gratuit : une fois par jour"] = function()
		local w = fresh()
		expect(Wheel.freeAvailable(w, 20000)):toBe(true)
		expect(Wheel.spinsAvailable(w, 20000)):toBe(1)
		expect(Wheel.consume(w, 20000)):toBe("free")
		expect(Wheel.freeAvailable(w, 20000)):toBe(false)
		expect(Wheel.spinsAvailable(w, 20000)):toBe(0)
		expect(Wheel.consume(w, 20000)):toBe(nil)
		expect(Wheel.freeAvailable(w, 20001)):toBe(true) -- le lendemain
	end,
	["tours en réserve : cumulés, le gratuit part d'abord"] = function()
		local w = fresh()
		w.bonusSpins = 3
		expect(Wheel.spinsAvailable(w, 5)):toBe(4)
		expect(Wheel.consume(w, 5)):toBe("free")
		expect(w.bonusSpins):toBe(3)
		expect(Wheel.consume(w, 5)):toBe("bonus")
		expect(Wheel.consume(w, 5)):toBe("bonus")
		expect(Wheel.consume(w, 5)):toBe("bonus")
		expect(w.bonusSpins):toBe(0)
		expect(Wheel.consume(w, 5)):toBe(nil)
	end,
	["newBiomes : Prairie vue au départ, aucun biome à distance 0"] = function()
		expect(#Wheel.newBiomes({}, 0)):toBe(0)
		expect(#Wheel.newBiomes({}, 99)):toBe(0)
	end,
	["newBiomes : seulement les biomes atteints et pas encore vus, du plus proche au plus loin"] = function()
		local out = Wheel.newBiomes({}, 600)
		expect(#out):toBe(2)
		expect(out[1]):toBe("verger")
		expect(out[2]):toBe("desert")
		local seen = { verger = true }
		out = Wheel.newBiomes(seen, 600)
		expect(#out):toBe(1)
		expect(out[1]):toBe("desert")
		expect(#Wheel.newBiomes({ verger = true, desert = true }, 600)):toBe(0)
		expect(#Wheel.newBiomes({}, Config.Biomes[#Config.Biomes].minDistance)):toBe(#Config.Biomes - 1)
	end,
	["markSeen : un biome fêté ne revient plus"] = function()
		local w = fresh()
		local out = Wheel.newBiomes(w.biomesSeen, 120)
		Wheel.markSeen(w, out)
		expect(#Wheel.newBiomes(w.biomesSeen, 120)):toBe(0)
		expect(#Wheel.newBiomes(w.biomesSeen, 600)):toBe(1)
	end,
	["rarityOdds : somme 100, chance x1 = poids de Config, chance x2 = plus de rare"] = function()
		local base = Throw.rarityOdds(1)
		local sum = 0
		for _, e in base do
			sum += e.percent
		end
		expect(sum):toBeCloseTo(100, 1e-9)
		expect(base[1].percent):toBeCloseTo(60, 1e-9)
		local lucky = Throw.rarityOdds(2)
		expect(lucky[1].percent < base[1].percent):toBe(true)
		expect(lucky[5].percent > base[5].percent):toBe(true)
	end,
}
