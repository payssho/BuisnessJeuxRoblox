--!strict
local expect = require("./expect")
local Rebirth = require("../src/shared/Logic/Rebirth")
local Data = require("../src/shared/Logic/Data")
local Config = require("../src/shared/Logic/Config")

return {
	["cost : 1 M × 25^n"] = function()
		expect(Rebirth.cost(0)):toBe(1_000_000)
		expect(Rebirth.cost(1)):toBe(25_000_000)
		expect(Rebirth.cost(2)):toBe(625_000_000)
		expect(Rebirth.cost(6)):toBe(1_000_000 * 25 ^ 6)
	end,
	["multiplicateurs de revenu et de force"] = function()
		expect(Rebirth.incomeMult(0)):toBe(1)
		expect(Rebirth.incomeMult(1)):toBe(1.5)
		expect(Rebirth.incomeMult(4)):toBe(3)
		expect(Rebirth.strengthMult(0)):toBe(1)
		expect(Rebirth.strengthMult(2)):toBeCloseTo(1.3)
	end,
	["n invalide (nil, NaN, négatif) compte pour 0"] = function()
		expect(Rebirth.cost(-3)):toBe(1_000_000)
		expect(Rebirth.cost(0 / 0)):toBe(1_000_000)
		expect(Rebirth.incomeMult((nil :: any) :: number)):toBe(1)
		expect(Rebirth.strengthMult(-1)):toBe(1)
	end,
	["canRebirth : seuil exact, NaN refusé"] = function()
		expect(Rebirth.canRebirth(999_999, 0)):toBe(false)
		expect(Rebirth.canRebirth(1_000_000, 0)):toBe(true)
		expect(Rebirth.canRebirth(1_000_000, 1)):toBe(false)
		expect(Rebirth.canRebirth(25_000_000, 1)):toBe(true)
		expect(Rebirth.canRebirth(0 / 0, 0)):toBe(false)
	end,
	["apply : remet à zéro pièces, force, cases, jardin, sac ; n + 1 ; un tour de roue"] = function()
		local d: any = Data.template()
		d.coins = 5e9
		d.strengthLevel = 30
		d.slots = 20
		d.bag = { "verger_common" }
		d.garden = { { id = "ciel_mythic", mutations = {}, plantedAt = 0, readyAt = 0 } }
		d.rebirths = 2
		d.wheel.bonusSpins = 1
		Rebirth.apply(d)
		expect(d.coins):toBe(0)
		expect(d.strengthLevel):toBe(0)
		expect(d.slots):toBe(Config.START_SLOTS)
		expect(#d.bag):toBe(0)
		expect(#d.garden):toBe(0)
		expect(d.rebirths):toBe(3)
		expect(d.wheel.bonusSpins):toBe(2)
	end,
	["apply : garde passes, saison, roue, quotidien, quêtes, codes, stats, record, doré"] = function()
		local d: any = Data.template()
		d.season = { id = 3, xp = 120, free = { ["1"] = true }, premium = { ["2"] = true } }
		d.wheel = { lastFreeDay = 20000, bonusSpins = 0, biomesSeen = { verger = true, desert = true } }
		d.daily = { streak = 4, lastClaimDay = 19999 }
		d.quests = { { target = 3, progress = 1, claimed = false } }
		d.questDay = 20000
		d.codes = { LANCE = true }
		d.stats = { throws = 99, harvests = 98 }
		d.maxDistance = 123456
		d.goldenPending = 2
		d.starterPackBought = true
		d.luckBoostUntil = 77
		d.coinsBoostUntil = 88
		d.firstJoin = 42
		Rebirth.apply(d)
		expect(d.season.xp):toBe(120)
		expect(d.season.free["1"]):toBe(true)
		expect(d.season.premium["2"]):toBe(true)
		expect(d.wheel.lastFreeDay):toBe(20000)
		expect(d.wheel.biomesSeen.desert):toBe(true)
		expect(d.daily.streak):toBe(4)
		expect(#d.quests):toBe(1)
		expect(d.questDay):toBe(20000)
		expect(d.codes.LANCE):toBe(true)
		expect(d.stats.throws):toBe(99)
		expect(d.maxDistance):toBe(123456)
		expect(d.goldenPending):toBe(2)
		expect(d.starterPackBought):toBe(true)
		expect(d.luckBoostUntil):toBe(77)
		expect(d.coinsBoostUntil):toBe(88)
		expect(d.firstJoin):toBe(42)
		expect(d.wheel.bonusSpins):toBe(1)
	end,
	["apply : profil sans rebirths ni roue ne plante pas"] = function()
		local d: any = { coins = 2e6 }
		Rebirth.apply(d)
		expect(d.rebirths):toBe(1)
		expect(d.coins):toBe(0)
	end,
	["apply deux fois : deux renaissances, le coût monte"] = function()
		local d: any = Data.template()
		Rebirth.apply(d)
		Rebirth.apply(d)
		expect(d.rebirths):toBe(2)
		expect(Rebirth.canRebirth(d.coins, d.rebirths)):toBe(false)
	end,
	["visible : dès 5 % du coût ou après une renaissance"] = function()
		expect(Rebirth.visible(0, 0)):toBe(false)
		expect(Rebirth.visible(49_999, 0)):toBe(false)
		expect(Rebirth.visible(50_000, 0)):toBe(true)
		expect(Rebirth.visible(0, 1)):toBe(true)
		expect(Rebirth.visible(0 / 0, 0)):toBe(false)
	end,
}
