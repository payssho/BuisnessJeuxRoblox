--!strict
local expect = require("./expect")
local Season = require("../src/shared/Logic/Season")
local Config = require("../src/shared/Logic/Config")

local START = Config.Season.START
local LENGTH = Config.Season.LENGTH

local function reached(tier: number): Season.SeasonState
	local s = Season.fresh(START)
	s.xp = Season.xpForTier(tier)
	return s
end

return {
	["currentId : saison 1 au départ, change toutes les LENGTH secondes, jamais < 1"] = function()
		expect(Season.currentId(START)):toBe(1)
		expect(Season.currentId(START + LENGTH - 1)):toBe(1)
		expect(Season.currentId(START + LENGTH)):toBe(2)
		expect(Season.currentId(START + 5 * LENGTH + 10)):toBe(6)
		expect(Season.currentId(START - 1)):toBe(1)
		expect(Season.currentId(0)):toBe(1)
		expect(Season.currentId(0 / 0)):toBe(1)
	end,
	["paliers : 1 à 40 XP, 2 à 90 XP, plafond 20"] = function()
		expect(Season.xpForTier(0)):toBe(0)
		expect(Season.xpForTier(1)):toBe(40)
		expect(Season.xpForTier(2)):toBe(90)
		expect(Season.xpForTier(3)):toBe(150)
		expect(Season.tierOf(0)):toBe(0)
		expect(Season.tierOf(39)):toBe(0)
		expect(Season.tierOf(40)):toBe(1)
		expect(Season.tierOf(89)):toBe(1)
		expect(Season.tierOf(90)):toBe(2)
		expect(Season.tierOf(Season.xpForTier(20))):toBe(20)
		expect(Season.tierOf(1e9)):toBe(20)
		expect(Season.tierOf(0 / 0)):toBe(0)
		expect(Season.xpForTier(25)):toBe(Season.xpForTier(20))
	end,
	["addXp plafonne au palier 20, ignore négatif et NaN"] = function()
		local s = Season.fresh(START)
		Season.addXp(s, 5)
		expect(s.xp):toBe(5)
		Season.addXp(s, -3)
		Season.addXp(s, 0 / 0)
		expect(s.xp):toBe(5)
		Season.addXp(s, 1e9)
		expect(s.xp):toBe(Season.xpForTier(20))
	end,
	["skipTiers : +5 paliers, plafonné"] = function()
		local s = Season.fresh(START)
		Season.addXp(s, 45) -- palier 1
		Season.skipTiers(s, 5)
		expect(Season.tierOf(s.xp)):toBe(6)
		Season.skipTiers(s, 50)
		expect(Season.tierOf(s.xp)):toBe(20)
		expect(s.xp):toBe(Season.xpForTier(20))
	end,
	["skipTiers renvoie les paliers réellement gagnés"] = function()
		local s = Season.fresh(START)
		expect(Season.skipTiers(s, 5)):toBe(5)
		expect(Season.tierOf(s.xp)):toBe(5)
		s.xp = Season.xpForTier(18)
		expect(Season.skipTiers(s, 5)):toBe(2)
		expect(Season.skipTiers(s, 5)):toBe(0)
		expect(Season.tierOf(s.xp)):toBe(20)
	end,
	["reconcile : nouvelle saison remet XP et réclamations à zéro"] = function()
		local s = reached(3)
		Season.markClaimed(s, 1, "free")
		Season.markClaimed(s, 2, "premium")
		local same = Season.reconcile(s, START + 10)
		expect(same.xp):toBe(150)
		expect(Season.isClaimed(same, 1, "free")):toBe(true)
		local next = Season.reconcile(s, START + LENGTH)
		expect(next.id):toBe(2)
		expect(next.xp):toBe(0)
		expect(Season.isClaimed(next, 1, "free")):toBe(false)
		expect(Season.isClaimed(next, 2, "premium")):toBe(false)
		-- L'ancien état n'est pas modifié (le client voit une vue réconciliée sans toucher au profil).
		expect(s.xp):toBe(150)
	end,
	["reconcile : profil ancien (id 0, absent, abîmé)"] = function()
		expect(Season.reconcile({ id = 0, xp = 0, free = {}, premium = {} }, START).id):toBe(1)
		expect(Season.reconcile(nil, START).xp):toBe(0)
		expect(Season.reconcile("x", START).id):toBe(1)
		local broken: any = { id = 1, xp = "beaucoup", free = 3 }
		local fixed = Season.reconcile(broken, START)
		expect(fixed.xp):toBe(0)
		expect(type(fixed.free)):toBe("table")
		expect(type(fixed.premium)):toBe("table")
	end,
	["canClaim : palier non atteint"] = function()
		local ok, reason = Season.canClaim(reached(2), 3, "free", true)
		expect(ok):toBe(false)
		expect(reason):toBe("not_reached")
		expect((Season.canClaim(reached(3), 3, "free", false))):toBe(true)
	end,
	["canClaim : déjà pris, par piste"] = function()
		local s = reached(5)
		expect((Season.canClaim(s, 2, "free", true))):toBe(true)
		Season.markClaimed(s, 2, "free")
		local ok, reason = Season.canClaim(s, 2, "free", true)
		expect(ok):toBe(false)
		expect(reason):toBe("claimed")
		expect((Season.canClaim(s, 2, "premium", true))):toBe(true)
	end,
	["canClaim : premium sans pass"] = function()
		local ok, reason = Season.canClaim(reached(5), 1, "premium", false)
		expect(ok):toBe(false)
		expect(reason):toBe("no_premium")
		expect((Season.canClaim(reached(5), 1, "premium", true))):toBe(true)
	end,
	["canClaim : palier hors 1..20, non entier, NaN, mauvais type, mauvaise piste"] = function()
		local s = reached(20)
		for _, tier in { 0, 21, -1, 1.5, 0 / 0, math.huge, "3", false } do
			local ok, reason = Season.canClaim(s, tier :: any, "free", true)
			expect(ok):toBe(false)
			expect(reason):toBe("bad_tier")
		end
		local ok, reason = Season.canClaim(s, 1, "gold" :: any, true)
		expect(ok):toBe(false)
		expect(reason):toBe("bad_track")
		expect((Season.canClaim(s, 20, "free", false))):toBe(true)
	end,
	["réclamer deux fois : la 2e est refusée"] = function()
		local s = reached(4)
		expect((Season.canClaim(s, 4, "free", true))):toBe(true)
		Season.markClaimed(s, 4, "free")
		expect((Season.canClaim(s, 4, "free", true))):toBe(false)
	end,
	["une réclamation de l'ancienne saison ne débloque rien dans la nouvelle"] = function()
		local s = reached(6)
		Season.markClaimed(s, 6, "free")
		local later = Season.reconcile(s, START + LENGTH + 5)
		local ok, reason = Season.canClaim(later, 6, "free", true)
		expect(ok):toBe(false)
		expect(reason):toBe("not_reached")
	end,
	["reward : palier 20 premium = graine mythique"] = function()
		local r = Season.reward(20, "premium")
		expect(r ~= nil):toBe(true)
		expect((r :: Season.Reward).kind):toBe("seed")
		expect((r :: Season.Reward).rarity):toBe("mythic")
	end,
	["reward : chaque palier a une récompense valide sur les deux pistes"] = function()
		local sawTitle, sawGolden, sawLuck = false, false, false
		for tier = 1, 20 do
			for _, track in { "free", "premium" } do
				local r = Season.reward(tier, track)
				expect(r ~= nil):toBe(true)
				local reward = r :: Season.Reward
				if reward.kind == "coins" then
					expect((reward.seconds :: number) > 0 and (reward.floor :: number) > 0):toBe(true)
				elseif reward.kind == "seed" then
					local ok = false
					for _, rarity in Config.Rarities do
						ok = ok or rarity.id == reward.rarity
					end
					expect(ok):toBe(true)
				end
				sawTitle = sawTitle or reward.kind == "title"
				sawGolden = sawGolden or reward.kind == "golden"
				sawLuck = sawLuck or reward.kind == "luck"
			end
		end
		expect(sawTitle and sawGolden and sawLuck):toBe(true)
		expect(Season.reward(0, "free")):toBe(nil)
		expect(Season.reward(21, "free")):toBe(nil)
		expect(Season.reward(1, "x")):toBe(nil)
	end,
	["reward renvoie une copie"] = function()
		local a = Season.reward(1, "free") :: Season.Reward
		a.floor = 999999
		expect((Season.reward(1, "free") :: Season.Reward).floor ~= 999999):toBe(true)
	end,
	["titre : actif seulement une fois la récompense premium du titre réclamée cette saison"] = function()
		local s = reached(20)
		expect(Season.hasTitle(s, START)):toBe(false)
		Season.markClaimed(s, Config.Season.TITLE_TIER, "premium")
		expect(Season.hasTitle(s, START)):toBe(true)
		expect(Season.hasTitle(s, START + LENGTH)):toBe(false)
		expect(Season.hasTitle(nil, START)):toBe(false)
	end,
	["XP de plantation : plafonné par jour, remis à zéro le lendemain"] = function()
		local s = Season.fresh(START)
		local px = { day = -1, xp = 0 }
		local cap = Config.Season.PLANT_XP_DAILY_CAP
		local total = 0
		for _ = 1, cap do
			total += Season.addPlantXp(s, px, 10, 3, cap)
		end
		expect(total):toBe(cap)
		expect(s.xp):toBe(cap)
		expect(Season.addPlantXp(s, px, 10, 3, cap)):toBe(0)
		expect(s.xp):toBe(cap)
		expect(Season.addPlantXp(s, px, 11, 3, cap)):toBe(3)
		expect(s.xp):toBe(cap + 3)
	end,
	["XP de plantation : le dernier incrément est rogné au plafond"] = function()
		local s = Season.fresh(START)
		local px = { day = 5, xp = 299 }
		expect(Season.addPlantXp(s, px, 5, 3, 300)):toBe(1)
		expect(px.xp):toBe(300)
	end,
}
