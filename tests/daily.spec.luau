--!strict
local expect = require("./expect")
local Daily = require("../src/shared/Logic/Daily")

local DAY = 86400

return {
	["premier retrait = jour 1"] = function()
		local state = { streak = 0 }
		local s = Daily.status(state, 5 * DAY + 10)
		expect(s.canClaim):toBe(true)
		expect(s.day):toBe(1)
		local new, reward = Daily.claim(state, 5 * DAY + 10, 10)
		expect(new.streak):toBe(1)
		expect(new.lastClaimDay):toBe(5)
		expect(reward.coins):toBe(600)
	end,
	["lendemain = jour 2"] = function()
		local state = { streak = 1, lastClaimDay = 5 }
		expect(Daily.status(state, 6 * DAY).day):toBe(2)
		local new, reward = Daily.claim(state, 6 * DAY, 10)
		expect(new.streak):toBe(2)
		expect(reward.coins):toBe(1200)
	end,
	["deux jours d'absence = jour 1"] = function()
		local state = { streak = 3, lastClaimDay = 5 }
		expect(Daily.status(state, 7 * DAY).day):toBe(1)
	end,
	["deux retraits le même jour refusés"] = function()
		local state = { streak = 1, lastClaimDay = 5 }
		expect(Daily.status(state, 5 * DAY + 100).canClaim):toBe(false)
		local new, reward = Daily.claim(state, 5 * DAY + 100, 10)
		expect(reward):toBe(nil)
		expect(new.streak):toBe(1)
		expect(new.lastClaimDay):toBe(5)
	end,
	["minimum 50 pièces"] = function()
		local _, reward = Daily.claim({ streak = 0 }, DAY, 0)
		expect(reward.coins):toBe(50)
	end,
	["jour 7 = graine légendaire puis jour 1"] = function()
		local state = { streak = 6, lastClaimDay = 5 }
		expect(Daily.status(state, 6 * DAY).day):toBe(7)
		local new, reward = Daily.claim(state, 6 * DAY, 10)
		expect(reward.seedRarity):toBe("legendary")
		expect(reward.coins):toBe(nil)
		expect(Daily.status(new, 7 * DAY).day):toBe(1)
	end,
}
