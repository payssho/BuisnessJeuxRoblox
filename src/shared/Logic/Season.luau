--!strict
-- Pass Saison : paliers, XP, réclamations, récompenses. Aucune API Roblox ici.
-- Les réclamations sont stockées avec des clés TEXTE ("1".."20") : un DataStore refuse les clés numériques éparses.

local Config = require("./Config")

export type Claims = { [string]: boolean }
export type SeasonState = { id: number, xp: number, free: Claims, premium: Claims }
export type Reward = {
	kind: string, -- "coins" | "seed" | "luck" | "golden" | "title"
	seconds: number?,
	floor: number?,
	rarity: string?,
}

local S = Config.Season
local TIERS: number = S.TIERS

local Season = {}

Season.TIERS = TIERS

local function isNumber(x: any): boolean
	return type(x) == "number" and x == x
end

-- Numéro de saison à l'instant now (≥ 1, même avant START).
function Season.currentId(now: number): number
	if not isNumber(now) or now == math.huge or now == -math.huge then
		return 1
	end
	return math.max(1, math.floor((now - S.START) / S.LENGTH) + 1)
end

-- Instant de fin (exclu) de la saison id.
function Season.endsAt(id: number): number
	return S.START + id * S.LENGTH
end

-- XP cumulé nécessaire pour atteindre le palier (0 pour le palier 0 ; plafonné à TIERS).
function Season.xpForTier(tier: number): number
	local t = math.clamp(math.floor(tier), 0, TIERS)
	return S.FIRST_TIER_XP * t + S.STEP_XP * t * (t - 1) / 2
end

-- Palier atteint avec cet XP : 0 à TIERS.
function Season.tierOf(xp: number): number
	if not isNumber(xp) then
		return 0
	end
	local tier = 0
	while tier < TIERS and xp >= Season.xpForTier(tier + 1) do
		tier += 1
	end
	return tier
end

function Season.fresh(now: number): SeasonState
	return { id = Season.currentId(now), xp = 0, free = {}, premium = {} }
end

local function cleanClaims(value: any): Claims
	local out: Claims = {}
	if type(value) == "table" then
		for k, v in value do
			if type(k) == "string" and v == true then
				out[k] = true
			end
		end
	end
	return out
end

-- Remet à zéro (XP et réclamations) si la saison a changé ou si l'état est absent/abîmé.
-- Même id : renvoie l'état d'origine (champs manquants complétés). Ne modifie jamais un autre état que celui rendu.
function Season.reconcile(season: any, now: number): SeasonState
	local id = Season.currentId(now)
	if type(season) ~= "table" or season.id ~= id then
		return Season.fresh(now)
	end
	if not isNumber(season.xp) or season.xp < 0 then
		season.xp = 0
	end
	season.xp = math.min(season.xp, Season.xpForTier(TIERS))
	if type(season.free) ~= "table" then
		season.free = {}
	end
	if type(season.premium) ~= "table" then
		season.premium = {}
	end
	return season :: SeasonState
end

-- Ajoute de l'XP (plafonné au palier maximal). Renvoie l'état.
function Season.addXp(season: SeasonState, amount: number): SeasonState
	if isNumber(amount) and amount > 0 then
		season.xp = math.min(season.xp + amount, Season.xpForTier(TIERS))
	end
	return season
end

-- XP de plantation, plafonné par jour : plantXp = { day, xp } est remis à zéro au changement de jour.
-- Renvoie l'XP réellement ajouté.
function Season.addPlantXp(season: SeasonState, plantXp: { day: number, xp: number }, day: number, amount: number, cap: number): number
	if plantXp.day ~= day then
		plantXp.day = day
		plantXp.xp = 0
	end
	local granted = math.max(0, math.min(amount, cap - plantXp.xp))
	if granted > 0 then
		plantXp.xp += granted
		Season.addXp(season, granted)
	end
	return granted
end

-- Avance de `count` paliers (au moins l'XP du palier visé, plafonné à TIERS).
-- Renvoie le nombre de paliers réellement gagnés (0 à count).
function Season.skipTiers(season: SeasonState, count: number): number
	local before = Season.tierOf(season.xp)
	local target = math.min(TIERS, before + count)
	season.xp = math.max(season.xp, Season.xpForTier(target))
	return Season.tierOf(season.xp) - before
end

local function trackOf(season: SeasonState, track: string): Claims?
	if track == "free" then
		return season.free
	elseif track == "premium" then
		return season.premium
	end
	return nil
end

function Season.isClaimed(season: SeasonState, tier: number, track: string): boolean
	local claims = trackOf(season, track)
	return claims ~= nil and claims[tostring(tier)] == true
end

-- (true) ou (false, raison) : "bad_tier" | "bad_track" | "not_reached" | "claimed" | "no_premium".
function Season.canClaim(season: SeasonState, tier: any, track: any, hasPremium: boolean): (boolean, string?)
	if type(tier) ~= "number" or tier ~= tier or tier % 1 ~= 0 or tier < 1 or tier > TIERS then
		return false, "bad_tier"
	end
	if track ~= "free" and track ~= "premium" then
		return false, "bad_track"
	end
	if track == "premium" and not hasPremium then
		return false, "no_premium"
	end
	if Season.tierOf(season.xp) < tier then
		return false, "not_reached"
	end
	if Season.isClaimed(season, tier, track) then
		return false, "claimed"
	end
	return true, nil
end

-- Marque le palier réclamé (à appeler après canClaim, dans le même update).
function Season.markClaimed(season: SeasonState, tier: number, track: string)
	local claims = trackOf(season, track)
	if claims then
		claims[tostring(tier)] = true
	end
end

-- Récompense d'un palier (copie) ; nil si palier ou piste invalides.
function Season.reward(tier: number, track: string): Reward?
	if type(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > TIERS then
		return nil
	end
	local list = if track == "free" then S.Free elseif track == "premium" then S.Premium else nil
	local reward = if list then list[tier] else nil
	if reward == nil then
		return nil
	end
	return table.clone(reward) :: Reward
end

-- Le titre « Jardinier de saison » est actif quand sa récompense premium est réclamée cette saison.
function Season.hasTitle(season: any, now: number): boolean
	if type(season) ~= "table" or season.id ~= Season.currentId(now) or type(season.premium) ~= "table" then
		return false
	end
	local reward = Season.reward(S.TITLE_TIER, "premium")
	return reward ~= nil and reward.kind == "title" and season.premium[tostring(S.TITLE_TIER)] == true
end

return Season
