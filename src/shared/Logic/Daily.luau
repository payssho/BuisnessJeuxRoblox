--!strict
-- Récompense quotidienne (jour UTC = floor(now / 86400)). Aucune API Roblox ici.

export type DailyState = { streak: number, lastClaimDay: number? }
export type DailyReward = { coins: number?, seedRarity: string? }

local DAY = 86400
local SECONDS_BY_DAY = { 60, 120, 180, 300, 450, 600 }
local MIN_COINS = 50

local Daily = {}

-- Exposés pour l'aperçu des 7 cartes côté interface.
Daily.SECONDS_BY_DAY = SECONDS_BY_DAY
Daily.MIN_COINS = MIN_COINS

local function utcDay(now: number): number
	return math.floor(now / DAY)
end

-- Jour de la série (1 à 7) qui serait retiré maintenant.
local function nextDay(state: DailyState, today: number): number
	local last = state.lastClaimDay
	if last ~= nil and last == today - 1 then
		local day = state.streak + 1
		if day > 7 then
			return 1
		end
		return day
	end
	return 1
end

function Daily.status(state: DailyState, now: number): { canClaim: boolean, day: number }
	local today = utcDay(now)
	return { canClaim = state.lastClaimDay ~= today, day = nextDay(state, today) }
end

function Daily.claim(state: DailyState, now: number, incomePerSec: number): (DailyState, DailyReward?)
	local today = utcDay(now)
	if state.lastClaimDay == today then
		return state, nil
	end
	local day = nextDay(state, today)
	local newState: DailyState = { streak = day, lastClaimDay = today }
	if day == 7 then
		return newState, { seedRarity = "legendary" }
	end
	return newState, { coins = math.max(MIN_COINS, incomePerSec * SECONDS_BY_DAY[day]) }
end

return Daily
