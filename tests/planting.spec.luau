--!strict
local expect = require("./expect")
local Planting = require("../src/shared/Logic/Planting")

local function same(actual: { number }, expected: { number })
	expect(#actual):toBe(#expected)
	for i, v in expected do
		expect(actual[i]):toBe(v)
	end
end

return {
	["sac vide : aucun index"] = function()
		expect(Planting.bestIndex({})):toBe(nil)
	end,
	["choisit la plus rentable"] = function()
		expect(Planting.bestIndex({ "prairie_common", "verger_rare", "prairie_epic" })):toBe(2)
	end,
	["égalité : la première"] = function()
		expect(Planting.bestIndex({ "prairie_common", "prairie_common" })):toBe(1)
	end,
	["plante inconnue ignorée au profit d'une connue"] = function()
		expect(Planting.bestIndex({ "nope", "prairie_common" })):toBe(2)
	end,
	["file : index décalés après chaque retrait"] = function()
		-- revenus : 1, 15, 10 -> on prend 2 (verger_rare), puis l'epic prairie passe en 2.
		same(Planting.queue({ "prairie_common", "verger_rare", "prairie_epic" }, 3), { 2, 2, 1 })
	end,
	["file limitée aux cases libres"] = function()
		same(Planting.queue({ "prairie_common", "verger_rare", "prairie_epic" }, 1), { 2 })
	end,
	["file : pas de case libre"] = function()
		same(Planting.queue({ "prairie_common" }, 0), {})
		same(Planting.queue({ "prairie_common" }, -2), {})
	end,
	["file : plus de cases que de plantes"] = function()
		same(Planting.queue({ "prairie_common" }, 5), { 1 })
	end,
	["file ne modifie pas le sac"] = function()
		local bag = { "prairie_common", "verger_rare" }
		Planting.queue(bag, 2)
		expect(#bag):toBe(2)
	end,
}
