--!strict
local expect = require("./expect")
local Quests = require("../src/shared/Logic/Quests")

return {
	["3 quêtes de types différents"] = function()
		local seq = { 0.0, 0.5, 0.9, 0.3, 0.7 }
		local i = 0
		local function rng()
			i = (i % #seq) + 1
			return seq[i]
		end
		local quests = Quests.generate(1, 10, rng)
		expect(#quests):toBe(3)
		local seen = {}
		for _, q in quests do
			expect(seen[q.kind]):toBe(nil)
			seen[q.kind] = true
			expect(q.progress):toBe(0)
			expect(q.claimed):toBe(false)
		end
	end,
	["valeurs : cibles et récompense"] = function()
		local quests = Quests.generate(1, 10, function()
			return 0
		end)
		local by = {}
		for _, q in quests do
			by[q.kind] = q
		end
		for _, q in quests do
			expect(q.reward):toBe(1200)
		end
		if by.throw then expect(by.throw.target):toBe(20) end
		if by.harvest then expect(by.harvest.target):toBe(10) end
		if by.plantRare then expect(by.plantRare.target):toBe(1) end
		if by.earn then expect(by.earn.target):toBe(3000) end
	end,
	["minimum 50"] = function()
		local quests = Quests.generate(1, 0, function()
			return 0
		end)
		for _, q in quests do
			expect(q.reward):toBe(50)
			if q.kind == "earn" then expect(q.target):toBe(50) end
		end
	end,
	["progress plafonne et ne mute pas"] = function()
		local quests = {
			{ kind = "throw", target = 20, progress = 15, reward = 100, claimed = false },
			{ kind = "harvest", target = 10, progress = 0, reward = 100, claimed = false },
		}
		local out = Quests.progress(quests, "throw", 100)
		expect(out[1].progress):toBe(20)
		expect(out[2].progress):toBe(0)
		expect(quests[1].progress):toBe(15)
	end,
}
