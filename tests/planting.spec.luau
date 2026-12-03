--!strict
local expect = require("./expect")
local Planting = require("../src/shared/Logic/Planting")

local function p(id: string, mutations: { string }?): any
	return { id = id, mutations = mutations or {}, plantedAt = 0, readyAt = 0 }
end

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
	["remplacement : la plus faible si la nouvelle rapporte plus"] = function()
		-- revenus : 5, 1, 3
		local garden = { p("verger_common"), p("prairie_common"), p("prairie_rare") }
		expect(Planting.replacementIndex(garden, "prairie_epic")):toBe(2)
	end,
	["remplacement : refusé si égal ou moins bien"] = function()
		local garden = { p("verger_common"), p("prairie_common") }
		expect(Planting.replacementIndex(garden, "prairie_common")):toBe(nil)
		expect(Planting.replacementIndex(garden, "nope")):toBe(nil)
	end,
	["remplacement : mutations comptées pour la plus faible"] = function()
		-- prairie_common géante = 3, prairie_rare = 3 : verger_common (5) ne bat que ces deux-là ;
		-- égalité de faiblesse → la première.
		local garden = { p("verger_common"), p("prairie_common", { "giant" }), p("prairie_rare") }
		expect(Planting.replacementIndex(garden, "verger_common")):toBe(2)
		expect(Planting.replacementIndex({ p("prairie_common", { "giant" }) }, "prairie_rare")):toBe(nil)
	end,
	["remplacement : jardin vide → nil"] = function()
		expect(Planting.replacementIndex({}, "ciel_mythic")):toBe(nil)
	end,
	["file : jardin plein, remplace tant que ça rapporte plus"] = function()
		-- jardin : 1, 1 ; sac : 15, 10, 1
		-- envoi 1 : verger_rare (index 2) remplace le 1er prairie_common, qui revient en position 2 du sac
		-- sac : prairie_common, prairie_common, prairie_epic → envoi 2 : prairie_epic (index 3)
		-- sac : prairie_common, prairie_common, prairie_common → plus d'amélioration.
		local garden = { p("prairie_common"), p("prairie_common") }
		same(Planting.queue({ "prairie_common", "verger_rare", "prairie_epic" }, 0, garden), { 2, 3 })
		expect(#garden):toBe(2)
	end,
	["file : cases libres puis remplacements"] = function()
		-- 1 case libre : verger_rare (15) planté ; puis prairie_epic (10) remplace prairie_common (1).
		local garden = { p("prairie_common") }
		same(Planting.queue({ "prairie_common", "verger_rare", "prairie_epic" }, 1, garden), { 2, 2 })
	end,
	["file : jamais plus d'envois que de plantes dans le sac"] = function()
		local garden = { p("prairie_common"), p("prairie_common"), p("prairie_common") }
		local out = Planting.queue({ "ciel_mythic", "ciel_mythic" }, 0, garden)
		expect(#out <= 2):toBeTruthy()
		-- envoi 1 : mythique (1) remplace ; la commune revient en 1, la 2e mythique reste en 2.
		same(out, { 1, 2 })
	end,
}
