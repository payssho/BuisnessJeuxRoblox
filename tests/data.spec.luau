--!strict
local expect = require("./expect")
local Data = require("../src/shared/Logic/Data")
local Config = require("../src/shared/Logic/Config")

return {
	["template valeurs par défaut"] = function()
		local t = Data.template()
		expect(t.coins):toBe(0)
		expect(t.strengthLevel):toBe(0)
		expect(t.slots):toBe(Config.START_SLOTS)
		expect(#t.bag):toBe(0)
		expect(#t.garden):toBe(0)
		expect(t.daily.streak):toBe(0)
		expect(t.daily.lastClaimDay):toBe(nil)
		expect(t.questDay):toBe(-1)
		expect(t.lastSeen):toBe(0)
		expect(t.starterPackBought):toBe(false)
		expect(t.luckBoostUntil):toBe(0)
		expect(t.maxDistance):toBe(0)
		expect(t.stats.throws):toBe(0)
		expect(t.stats.harvests):toBe(0)
		expect(next(t.codes)):toBe(nil)
		expect(next(t.quests)):toBe(nil)
		expect(next(t.receipts.ids)):toBe(nil)
		expect(#t.receipts.order):toBe(0)
	end,
	["template renvoie des tables indépendantes"] = function()
		local a = Data.template()
		local b = Data.template()
		expect(a ~= b):toBe(true)
		expect(a.bag ~= b.bag):toBe(true)
		expect(a.daily ~= b.daily):toBe(true)
		expect(a.stats ~= b.stats):toBe(true)
		expect(a.receipts ~= b.receipts):toBe(true)
		expect(a.receipts.ids ~= b.receipts.ids):toBe(true)
		a.stats.throws = 5
		table.insert(a.bag, "x")
		expect(b.stats.throws):toBe(0)
		expect(#b.bag):toBe(0)
	end,
	["reconcile ancien profil sans nouveaux champs"] = function()
		local saved: any = { coins = 42, bag = { "a" } }
		local p = Data.reconcile(saved)
		expect(p.coins):toBe(42)
		expect(p.bag[1]):toBe("a")
		expect(p.slots):toBe(Config.START_SLOTS)
		expect(p.stats.throws):toBe(0)
		expect(p.receipts.ids ~= nil):toBe(true)
		expect(p.maxDistance):toBe(0)
	end,
	["reconcile profond complète les tables imbriquées"] = function()
		local saved: any = { stats = { throws = 7 }, daily = { lastClaimDay = 3 } }
		local p = Data.reconcile(saved)
		expect(p.stats.throws):toBe(7)
		expect(p.stats.harvests):toBe(0)
		expect(p.daily.lastClaimDay):toBe(3)
		expect(p.daily.streak):toBe(0)
	end,
	["reconcile garde les valeurs existantes même false/0"] = function()
		local saved: any = { starterPackBought = true, coins = 0, slots = 9 }
		local p = Data.reconcile(saved)
		expect(p.starterPackBought):toBe(true)
		expect(p.slots):toBe(9)
	end,
	["reconcile ne modifie pas l'entrée"] = function()
		local saved: any = { stats = { throws = 1 } }
		local p = Data.reconcile(saved)
		expect(saved.coins):toBe(nil)
		expect(saved.stats.harvests):toBe(nil)
		expect(p ~= saved):toBe(true)
		expect(p.stats ~= saved.stats):toBe(true)
	end,
	["reconcile garde les clés inconnues"] = function()
		local saved: any = { futurField = "x" }
		local p: any = Data.reconcile(saved)
		expect(p.futurField):toBe("x")
	end,
	["reconcile tolère nil et non-table"] = function()
		expect(Data.reconcile(nil :: any).coins):toBe(0)
		expect(Data.reconcile("oops" :: any).slots):toBe(Config.START_SLOTS)
		expect(Data.reconcile(12 :: any).stats.throws):toBe(0)
	end,
	["reconcile remplace un sous-champ de mauvais type"] = function()
		local saved: any = { stats = "corrompu" }
		local p = Data.reconcile(saved)
		expect(p.stats.throws):toBe(0)
	end,
	["firstJoin : 0 par défaut, complété sur une vieille sauvegarde"] = function()
		expect(Data.template().firstJoin):toBe(0)
		local p = Data.reconcile({ coins = 5 } :: any)
		expect(p.firstJoin):toBe(0)
		expect(Data.reconcile({ firstJoin = 123 } :: any).firstJoin):toBe(123)
	end,
	["profil ancien sans season / goldenPending / coinsBoostUntil : champs ajoutés, saison à zéro"] = function()
		local saved: any = { coins = 10 }
		local p = Data.reconcile(saved)
		expect(p.season.xp):toBe(0)
		expect(p.season.id):toBe(0)
		expect(next(p.season.free)):toBe(nil)
		expect(next(p.season.premium)):toBe(nil)
		expect(p.goldenPending):toBe(0)
		expect((p :: any).nextGolden):toBe(nil)
		expect(p.plantXp.xp):toBe(0)
		expect(p.coinsBoostUntil):toBe(0)
		local Season = require("../src/shared/Logic/Season")
		local reconciled = Season.reconcile(p.season, Config.Season.START)
		expect(reconciled.id):toBe(1)
		expect(reconciled.xp):toBe(0)
	end,
	["profil avec season sauvegardée : conservée"] = function()
		local saved: any = { season = { id = 1, xp = 55, free = { ["1"] = true }, premium = {} }, goldenPending = 3, coinsBoostUntil = 99 }
		local p = Data.reconcile(saved)
		expect(p.season.xp):toBe(55)
		expect(p.season.free["1"]):toBe(true)
		expect(p.goldenPending):toBe(3)
		expect(p.coinsBoostUntil):toBe(99)
	end,
	["ancien nextGolden = true : devient goldenPending = 1 (et le champ disparaît)"] = function()
		local p = Data.reconcile({ nextGolden = true } :: any)
		expect(p.goldenPending):toBe(1)
		expect((p :: any).nextGolden):toBe(nil)
		expect(Data.reconcile({ nextGolden = false } :: any).goldenPending):toBe(0)
	end,
	["profil ancien sans wheel : roue vierge ajoutée ; wheel sauvegardée conservée"] = function()
		local p = Data.reconcile({ coins = 10 } :: any)
		expect(p.wheel.lastFreeDay):toBe(-1)
		expect(p.wheel.bonusSpins):toBe(0)
		expect(next(p.wheel.biomesSeen)):toBe(nil)
		local saved: any = { wheel = { lastFreeDay = 20000, bonusSpins = 2, biomesSeen = { verger = true } } }
		local q = Data.reconcile(saved)
		expect(q.wheel.lastFreeDay):toBe(20000)
		expect(q.wheel.bonusSpins):toBe(2)
		expect(q.wheel.biomesSeen.verger):toBe(true)
		-- wheel partielle : champs manquants complétés
		local r = Data.reconcile({ wheel = { bonusSpins = 1 } } :: any)
		expect(r.wheel.lastFreeDay):toBe(-1)
		expect(r.wheel.bonusSpins):toBe(1)
		expect(type(r.wheel.biomesSeen)):toBe("table")
	end,
	["templates : wheel non partagée entre deux profils"] = function()
		local a, b = Data.template(), Data.template()
		a.wheel.biomesSeen.verger = true
		expect(b.wheel.biomesSeen.verger):toBe(nil)
	end,
	["rebirths : vieux profil -> 0, valeur sauvegardée gardée"] = function()
		expect(Data.template().rebirths):toBe(0)
		expect(Data.reconcile({ coins = 5, strengthLevel = 60 } :: any).rebirths):toBe(0)
		local p = Data.reconcile({ rebirths = 3, strengthLevel = 60 } :: any)
		expect(p.rebirths):toBe(3)
		expect(p.strengthLevel):toBe(60) -- l'ancienne avance reste valide
	end,
}
