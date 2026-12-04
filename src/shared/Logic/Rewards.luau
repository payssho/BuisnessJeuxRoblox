--!strict
-- Règles des récompenses visuelles (aucune API Roblox) : quand animer, combien d'icônes.

local Rewards = {}

Rewards.MIN_ICONS = 8
Rewards.MAX_ICONS = 14
Rewards.FLY_FRACTION = 0.05 -- gain >= 5 % des pièces d'avant
Rewards.FLY_INCOME_SECONDS = 10 -- ou >= 10 s de revenu
Rewards.PASSIVE_INCOME_SECONDS = 6 -- <= 6 s de revenu : c'est le revenu passif qui tombe, jamais animé
Rewards.HUGE_FRACTION = 0.5 -- « +N » géant : gain >= 50 % des pièces d'avant ou >= 5 min de revenu
Rewards.HUGE_INCOME_SECONDS = 300
Rewards.EPIC_RANK = 3 -- Épique et au-dessus

-- Un gain de pièces mérite-t-il des pièces qui volent ? coinsBefore = pièces avant le gain.
function Rewards.shouldFly(amount: number, coinsBefore: number, incomePerSecond: number): boolean
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false
	end
	local income = math.max(0, incomePerSecond)
	if income > 0 and amount <= income * Rewards.PASSIVE_INCOME_SECONDS then
		return false
	end
	if amount >= math.max(0, coinsBefore) * Rewards.FLY_FRACTION then
		return true
	end
	return income > 0 and amount >= income * Rewards.FLY_INCOME_SECONDS
end

function Rewards.isHuge(amount: number, coinsBefore: number, incomePerSecond: number): boolean
	if not Rewards.shouldFly(amount, coinsBefore, incomePerSecond) then
		return false
	end
	return amount >= math.max(0, coinsBefore) * Rewards.HUGE_FRACTION
		or (incomePerSecond > 0 and amount >= incomePerSecond * Rewards.HUGE_INCOME_SECONDS)
end

-- Nombre d'icônes : 8 pour un petit gain, jusqu'à 14 (un de plus par puissance de 10).
function Rewards.iconCount(amount: number): number
	local magnitude = if amount >= 1 then math.floor(math.log10(amount)) else 0
	return math.clamp(Rewards.MIN_ICONS + magnitude, Rewards.MIN_ICONS, Rewards.MAX_ICONS)
end

-- Rang de rareté : common 1 … mythic 5 (0 si inconnue). `rarities` = Config.Rarities.
function Rewards.rarityRank(rarity: string?, rarities: { { id: string } }): number
	for i, r in rarities do
		if r.id == rarity then
			return i
		end
	end
	return 0
end

-- Révélation plein écran : Épique+ et lancer manuel seulement.
function Rewards.wantsReveal(rank: number, auto: boolean): boolean
	return rank >= Rewards.EPIC_RANK and not auto
end

return Rewards
