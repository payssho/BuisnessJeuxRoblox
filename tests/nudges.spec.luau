--!strict
local expect = require("./expect")
local Nudges = require("../src/shared/Logic/Nudges")
local Season = require("../src/shared/Logic/Season")
local Economy = require("../src/shared/Logic/Economy")
local Config = require("../src/shared/Logic/Config")
local Rebirth = require("../src/shared/Logic/Rebirth")

local NOW = 1_800_000_000

local function base(): { [string]: any }
	return {
		coins = 0,
		strengthLevel = 1,
		slots = 6,
		slotBonus = 0,
		bag = {},
		garden = {},
		dailyStatus = { canClaim = false, day = 1 },
		quests = {},
		season = { id = 1, xp = 0, free = {}, premium = {} },
		passes = {},
		luckBoostUntil = 0,
		coinsBoostUntil = 0,
		starterOffer = false,
	}
end

local function compute(state: { [string]: any }, lastRareAt: number?)
	return Nudges.compute(state, { now = NOW, lastRareAt = lastRareAt })
end

return {
	["état neutre : aucune flèche"] = function()
		local out = compute(base())
		for _, key in Nudges.keys() do
			expect(out[key]):toBe(false)
		end
	end,
	["upgrades : pièces >= coût de Force ou de case"] = function()
		local s = base()
		s.coins = Economy.strengthCost(1) - 1
		expect(compute(s).upgrades):toBe(false)
		s.coins = Economy.strengthCost(1)
		expect(compute(s).upgrades):toBe(true)
		local t = base()
		t.strengthLevel = 40 -- Force hors de prix
		t.slots = 8
		t.coins = Economy.slotCost(9) - 1
		expect(compute(t).upgrades):toBe(false)
		t.coins = Economy.slotCost(9)
		expect(compute(t).upgrades):toBe(true)
		t.slots = Config.MAX_SLOTS -- cases au maximum : plus d'achat de case
		t.coins = Economy.strengthCost(40) - 1
		expect(compute(t).upgrades):toBe(false)
	end,
	["daily : réclamable seulement"] = function()
		local s = base()
		s.dailyStatus = { canClaim = true, day = 2 }
		expect(compute(s).daily):toBe(true)
		s.dailyStatus = nil
		expect(compute(s).daily):toBe(false)
	end,
	["quests : terminée et non réclamée"] = function()
		local s = base()
		s.quests = { { target = 10, progress = 9, claimed = false }, { target = 5, progress = 5, claimed = true } }
		expect(compute(s).quests):toBe(false)
		s.quests[1].progress = 10
		expect(compute(s).quests):toBe(true)
		s.quests[1].claimed = true
		expect(compute(s).quests):toBe(false)
	end,
	["season : palier atteint non réclamé, premium seulement avec le pass"] = function()
		local s = base()
		expect(compute(s).season):toBe(false)
		s.season.xp = Season.xpForTier(2)
		expect(compute(s).season):toBe(true)
		s.season.free = { ["1"] = true, ["2"] = true }
		expect(compute(s).season):toBe(false) -- premium non réclamable sans pass
		s.passes = { seasonPass = true }
		expect(compute(s).season):toBe(true)
		s.season.premium = { ["1"] = true, ["2"] = true }
		expect(compute(s).season):toBe(false)
	end,
	["bag : plante plantable avec case libre, ou sac plein"] = function()
		local s = base()
		expect(compute(s).bag):toBe(false)
		s.bag = { "meadow_common" }
		expect(compute(s).bag):toBe(true)
		s.garden = { 1, 2, 3, 4, 5, 6 } -- jardin plein
		expect(compute(s).bag):toBe(false)
		s.slotBonus = 6
		expect(compute(s).bag):toBe(true)
		local full = base()
		full.garden = { 1, 2, 3, 4, 5, 6 }
		for i = 1, 20 do
			full.bag[i] = "meadow_common"
		end
		expect(compute(full).bag):toBe(true) -- sac plein même sans case
	end,
	["shop : offre de départ"] = function()
		local s = base()
		s.starterOffer = true
		expect(compute(s).shop):toBe(true)
	end,
	["shop : lancer Épique+ récent sans boost actif"] = function()
		local s = base()
		expect(compute(s, nil).shop):toBe(false)
		expect(compute(s, NOW - 10).shop):toBe(true)
		expect(compute(s, NOW - 59).shop):toBe(true)
		expect(compute(s, NOW - 60).shop):toBe(false)
		s.luckBoostUntil = NOW + 100
		expect(compute(s, NOW - 10).shop):toBe(false)
		s.luckBoostUntil = 0
		s.coinsBoostUntil = NOW + 100
		expect(compute(s, NOW - 10).shop):toBe(false)
		s.coinsBoostUntil = NOW - 1 -- boost expiré
		expect(compute(s, NOW - 10).shop):toBe(true)
	end,
	["wheel : flèche seulement si au moins un tour est disponible"] = function()
		local s = base()
		expect(compute(s).wheel):toBe(false)
		s.wheelSpins = 0
		expect(compute(s).wheel):toBe(false)
		s.wheelSpins = 1
		expect(compute(s).wheel):toBe(true)
		s.wheelSpins = 3
		expect(compute(s).wheel):toBe(true)
		s.wheelSpins = "x"
		expect(compute(s).wheel):toBe(false)
	end,
	["état incomplet : pas d'erreur"] = function()
		local out = Nudges.compute({}, { now = NOW })
		for _, key in Nudges.keys() do
			expect(out[key]):toBe(false)
		end
	end,
	["rebirth : pièces >= coût de la prochaine renaissance"] = function()
		local s = base()
		s.coins = Rebirth.cost(0) - 1
		expect(compute(s).rebirth):toBe(false)
		s.coins = Rebirth.cost(0)
		expect(compute(s).rebirth):toBe(true)
		s.rebirths = 1 -- le coût suivant est 25 fois plus élevé
		expect(compute(s).rebirth):toBe(false)
		s.coins = Rebirth.cost(1)
		expect(compute(s).rebirth):toBe(true)
	end,
}
