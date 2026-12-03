--!strict
local expect = require("./expect")
local Rewards = require("../src/shared/Logic/Rewards")
local Config = require("../src/shared/Logic/Config")

return {
	["shouldFly : le revenu passif (une seconde) n'anime jamais"] = function()
		expect(Rewards.shouldFly(10, 100, 10)):toBe(false) -- 10 % mais 1 s de revenu
		expect(Rewards.shouldFly(50, 100, 10)):toBe(false) -- 5 s de revenu
		expect(Rewards.shouldFly(0, 100, 10)):toBe(false)
		expect(Rewards.shouldFly(-5, 100, 10)):toBe(false)
	end,
	["shouldFly : >= 5 % des pièces ou >= 10 s de revenu"] = function()
		expect(Rewards.shouldFly(500, 10000, 10)):toBe(true) -- 5 %
		expect(Rewards.shouldFly(499, 10000, 0)):toBe(false) -- juste sous les 5 %
		expect(Rewards.shouldFly(100, 1e9, 10)):toBe(true) -- 10 s de revenu
		expect(Rewards.shouldFly(99, 1e9, 10)):toBe(false)
		expect(Rewards.shouldFly(30, 0, 0)):toBe(true) -- sans revenu, 5 % de 0
	end,
	["isHuge : moitié des pièces ou 5 min de revenu"] = function()
		expect(Rewards.isHuge(5000, 10000, 10)):toBe(true)
		expect(Rewards.isHuge(1000, 10000, 10)):toBe(false)
		expect(Rewards.isHuge(3000, 1e9, 10)):toBe(true)
		expect(Rewards.isHuge(10, 100, 10)):toBe(false)
	end,
	["iconCount : 8 à 14"] = function()
		expect(Rewards.iconCount(0)):toBe(8)
		expect(Rewards.iconCount(5)):toBe(8)
		expect(Rewards.iconCount(1000)):toBe(11)
		expect(Rewards.iconCount(1e30)):toBe(14)
	end,
	["révélation : Épique+ et jamais en lancer auto"] = function()
		local rank = function(id: string)
			return Rewards.rarityRank(id, Config.Rarities)
		end
		expect(rank("common")):toBe(1)
		expect(rank("nope")):toBe(0)
		expect(Rewards.wantsReveal(rank("rare"), false)):toBe(false)
		expect(Rewards.wantsReveal(rank("epic"), false)):toBe(true)
		expect(Rewards.wantsReveal(rank("mythic"), false)):toBe(true)
		expect(Rewards.wantsReveal(rank("mythic"), true)):toBe(false)
	end,
}
