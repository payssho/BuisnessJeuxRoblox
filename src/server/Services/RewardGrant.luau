--!strict
-- Application d'une récompense au profil, partagée par le Pass Saison et la roue de la chance.
-- Reward = { kind, seconds?, floor?, rarity? } : coins (max(floor, revenu/s x seconds)), seed (graine du meilleur biome
-- atteint ; sac plein = sa valeur de vente en pièces), luck (chance x2), boost3x (pièces x3), golden (prochaine plante Dorée).
-- Modifie `data` sans envoyer d'état : à appeler dans un DataService.update. Renvoie le résumé affiché au joueur.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Data = require(Shared.Logic.Data)
local Economy = require(Shared.Logic.Economy)
local Throw = require(Shared.Logic.Throw)
local Validate = require(Shared.Logic.Validate)

type Profile = Data.Profile
type Summary = { [string]: any }
export type Reward = { kind: string, seconds: number?, floor: number?, rarity: string? }

local RewardGrant = {}

-- Pièces d'une récompense « coins » : au moins floor, sinon revenu/s x secondes.
function RewardGrant.coinsFor(reward: Reward, income: number): number
	return math.floor(Economy.packCoins(reward.floor or 0, reward.seconds or 0, income))
end

-- Renvoie nil si le type de récompense est inconnu (l'appelant décide : titre de saison, etc.).
function RewardGrant.apply(data: Profile, reward: Reward, income: number, now: number): Summary?
	if reward.kind == "coins" then
		local coins = RewardGrant.coinsFor(reward, income)
		data.coins += coins
		return { coins = coins }
	elseif reward.kind == "seed" then
		local plantId = Throw.biomeAt(data.maxDistance) .. "_" .. (reward.rarity or "rare")
		if #data.bag >= Validate.BAG_MAX then
			-- Sac plein : la valeur de vente de la graine en pièces, signalé dans le toast.
			local coins = Economy.sellValue(plantId)
			data.coins += coins
			return { coins = coins, bagFull = true, plantId = plantId }
		end
		table.insert(data.bag, plantId)
		return { plantId = plantId }
	elseif reward.kind == "luck" then
		local seconds = reward.seconds or Config.Season.LUCK_SECONDS
		data.luckBoostUntil = math.max(now, data.luckBoostUntil) + seconds
		return { luckSeconds = seconds }
	elseif reward.kind == "boost3x" then
		local seconds = reward.seconds or Config.Monetization.BOOST3X_SECONDS
		data.coinsBoostUntil = math.max(now, data.coinsBoostUntil) + seconds
		return { coinsBoostSeconds = seconds }
	elseif reward.kind == "golden" then
		data.nextGolden = true
		return { golden = true }
	end
	return nil
end

return RewardGrant
