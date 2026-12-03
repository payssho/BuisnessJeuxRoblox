--!strict
-- Revenu hors-ligne. Aucune API Roblox ici.

local Config = require("./Config")

local Offline = {}

function Offline.earnings(incomePerSec: number, lastSeen: number, now: number): number
	local elapsed = now - lastSeen
	if elapsed <= 0 then
		return 0
	end
	return incomePerSec * Config.OFFLINE_RATE * math.min(elapsed, Config.OFFLINE_CAP)
end

return Offline
