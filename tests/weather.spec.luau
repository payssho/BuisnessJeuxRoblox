--!strict
local expect = require("./expect")
local Weather = require("../src/shared/Logic/Weather")

local function plant(mutations: { string }, readyAt: number)
	return { id = "prairie_common", mutations = mutations, plantedAt = 0, readyAt = readyAt }
end
local zero = function()
	return 0
end

return {
	["pick selon les poids"] = function()
		expect(Weather.pick(function() return 0 end)):toBe("sunny")
		expect(Weather.pick(function() return 0.41 end)):toBe("rain")
		expect(Weather.pick(function() return 0.7 end)):toBe("snow")
		expect(Weather.pick(function() return 0.85 end)):toBe("storm")
		expect(Weather.pick(function() return 0.99 end)):toBe("aurora")
	end,
	["neige ajoute frozen"] = function()
		local g = { plant({}, 0) }
		local out = Weather.apply("snow", g, 100, zero)
		expect(out[1].mutations[1]):toBe("frozen")
		expect(#g[1].mutations):toBe(0)
	end,
	["orage golden, aurore rainbow"] = function()
		expect(Weather.apply("storm", { plant({}, 0) }, 100, zero)[1].mutations[1]):toBe("golden")
		expect(Weather.apply("aurora", { plant({}, 0) }, 100, zero)[1].mutations[1]):toBe("rainbow")
	end,
	["plante déjà mutée intacte"] = function()
		local out = Weather.apply("snow", { plant({ "golden" }, 0) }, 100, zero)
		expect(#out[1].mutations):toBe(1)
		expect(out[1].mutations[1]):toBe("golden")
	end,
	["rng haut : pas de mutation"] = function()
		local out = Weather.apply("snow", { plant({}, 0) }, 100, function() return 0.5 end)
		expect(#out[1].mutations):toBe(0)
	end,
	["pluie divise le temps restant"] = function()
		local out = Weather.apply("rain", { plant({}, 300), plant({}, 50) }, 100, zero)
		expect(out[1].readyAt):toBe(200)
		expect(out[2].readyAt):toBe(50)
	end,
	["soleil ne change rien"] = function()
		local out = Weather.apply("sunny", { plant({}, 300) }, 100, zero)
		expect(out[1].readyAt):toBe(300)
		expect(#out[1].mutations):toBe(0)
	end,
}
