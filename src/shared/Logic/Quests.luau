--!strict
-- Quêtes quotidiennes. Aucune API Roblox ici.

export type Quest = {
	kind: string, -- "throw" | "harvest" | "plantRare" | "earn"
	target: number,
	progress: number,
	reward: number,
	claimed: boolean,
}

local KINDS = { "throw", "harvest", "plantRare", "earn" }
local MIN_COINS = 50

local Quests = {}

function Quests.generate(dayIndex: number, incomePerSec: number, rng: () -> number): { Quest }
	local pool = table.clone(KINDS)
	local reward = math.max(MIN_COINS, incomePerSec * 120)
	local quests: { Quest } = {}
	for _ = 1, 3 do
		local index = math.min(#pool, math.floor(rng() * #pool) + 1)
		local kind = table.remove(pool, index) :: string
		local target
		if kind == "throw" then
			target = 20
		elseif kind == "harvest" then
			target = 10
		elseif kind == "plantRare" then
			target = 1
		else
			target = math.max(MIN_COINS, incomePerSec * 300)
		end
		table.insert(quests, { kind = kind, target = target, progress = 0, reward = reward, claimed = false })
	end
	return quests
end

function Quests.progress(quests: { Quest }, kind: string, amount: number): { Quest }
	local out: { Quest } = {}
	for _, quest in quests do
		local copy = table.clone(quest)
		if copy.kind == kind then
			copy.progress = math.min(copy.target, copy.progress + amount)
		end
		table.insert(out, copy)
	end
	return out
end

return Quests
