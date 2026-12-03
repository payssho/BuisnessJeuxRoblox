--!strict
-- Validation côté serveur des actions envoyées par le client. Aucune API Roblox ici.

local Config = require("./Config")

export type Profile = { bag: { any }, garden: { any }, slots: number }

local Validate = {}

Validate.BAG_MAX = 20

-- Charge de lancer : nombre fini dans [0, 1], sinon nil (NaN et inf refusés).
function Validate.charge(x: any): number?
	if type(x) ~= "number" then
		return nil
	end
	if x ~= x or x < 0 or x > 1 then
		return nil
	end
	return x
end

-- Index entier dans [1, n] (NaN, fractions et non-nombres refusés).
function Validate.index(i: any, n: number): boolean
	return type(i) == "number" and i == i and i % 1 == 0 and i >= 1 and i <= n
end

function Validate.cooldown(lastThrow: number, now: number): boolean
	return now - lastThrow >= Config.THROW_COOLDOWN
end

-- Cases utilisables : profile.slots + bonus du pass (non sauvegardé), plafonné à MAX_TOTAL_SLOTS.
function Validate.effectiveSlots(slots: number, slotBonus: number?): number
	return math.min(slots + (slotBonus or 0), Config.MAX_TOTAL_SLOTS)
end

function Validate.canPlant(profile: Profile, bagIndex: any, slotBonus: number?): (boolean, string?)
	if
		type(bagIndex) ~= "number"
		or bagIndex ~= bagIndex
		or bagIndex % 1 ~= 0
		or bagIndex < 1
		or bagIndex > #profile.bag
	then
		return false, "no_item"
	end
	if #profile.garden >= Validate.effectiveSlots(profile.slots, slotBonus) then
		return false, "garden_full"
	end
	return true, nil
end

function Validate.canHarvest(profile: Profile): (boolean, string?)
	if #profile.bag >= Validate.BAG_MAX then
		return false, "bag_full"
	end
	return true, nil
end

return Validate
