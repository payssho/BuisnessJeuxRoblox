--!strict
-- Pass Saison : XP (lancer, plantation, quête réclamée), réclamation des paliers, saut de paliers (produit seasonSkip).
-- Les règles (paliers, droits, récompenses) sont dans Logic/Season ; ici on applique côté serveur.
-- Une réclamation est validée ET appliquée dans UN SEUL DataService.update (aucun yield entre la validation et
-- la marque) : un double clic ou un remote rejoué ne donne qu'une récompense, et un changement de saison en
-- cours de session remet tout à zéro avant la validation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Data = require(Shared.Logic.Data)
local Economy = require(Shared.Logic.Economy)
local Season = require(Shared.Logic.Season)
local Throw = require(Shared.Logic.Throw)
local Validate = require(Shared.Logic.Validate)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Entitlements = require(script.Parent.Entitlements)
local Clock = require(script.Parent.Clock)
local AnalyticsService = require(script.Parent.AnalyticsService)

type Profile = Data.Profile
type Summary = { [string]: any }

local CLAIM_COOLDOWN = 0.2

local SeasonService = {}

local lastClaim: { [Player]: number } = {}

-- Met la saison du profil à jour (remise à zéro si une nouvelle saison a commencé). Sans envoi d'état.
local function currentSeason(data: Profile): Season.SeasonState
	local season = Season.reconcile(data.season, Clock.now())
	data.season = season
	return season
end

-- XP de saison. Modifie le profil sans envoyer l'état : à appeler depuis le callback d'un DataService.update
-- de l'appelant (comme RetentionService.track).
function SeasonService.addXp(player: Player, amount: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	Season.addXp(currentSeason(data), amount)
end

-- seasonSkip : +SKIP_TIERS paliers. À appeler dans un update (ou un grant de ShopService).
-- Paliers réellement gagnés (plafond 20) ; chaque palier manquant est payé en pièces (Config.Season.SKIP_FALLBACK).
function SeasonService.skip(data: Profile, income: number): Summary
	local season = currentSeason(data)
	local gained = Season.skipTiers(season, Config.Season.SKIP_TIERS)
	local missing = Config.Season.SKIP_TIERS - gained
	local summary: Summary = { tiers = gained, tier = Season.tierOf(season.xp) }
	if missing > 0 then
		local fb = Config.Season.SKIP_FALLBACK
		local coins = missing * math.floor(Economy.packCoins(fb.floor, fb.seconds, income))
		data.coins += coins
		summary.coins = coins
	end
	return summary
end

-- Pièces d'une récompense « coins » : au moins floor, sinon revenu/s × secondes.
local function coinsFor(reward: Season.Reward, income: number): number
	return math.floor(Economy.packCoins(reward.floor or 0, reward.seconds or 0, income))
end

-- Applique la récompense au profil et décrit ce qui a été donné (toast).
local function apply(data: Profile, reward: Season.Reward, income: number, now: number): Summary
	if reward.kind == "coins" then
		local coins = coinsFor(reward, income)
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
		data.luckBoostUntil = math.max(now, data.luckBoostUntil) + (reward.seconds or Config.Season.LUCK_SECONDS)
		return { luckSeconds = reward.seconds or Config.Season.LUCK_SECONDS }
	elseif reward.kind == "golden" then
		data.nextGolden = true
		return { golden = true }
	end
	-- "title" : rien à créditer, le titre s'affiche sur la parcelle (Season.hasTitle).
	return { title = Config.Season.TITLE }
end

local function onClaim(player: Player, rawTier: any, rawTrack: any)
	if type(rawTier) ~= "number" or type(rawTrack) ~= "string" then
		return
	end
	local clock = os.clock()
	local last = lastClaim[player]
	if last ~= nil and clock - last < CLAIM_COOLDOWN then
		return
	end
	lastClaim[player] = clock

	local hasPremium = Entitlements.get(player).seasonPass
	local failure: string? = nil
	local summary: Summary? = nil
	local balance = 0
	local applied = DataService.update(player, function(data)
		local now = os.time()
		local season = currentSeason(data)
		local ok, reason = Season.canClaim(season, rawTier, rawTrack, hasPremium)
		if not ok then
			failure = reason or "bad_tier"
			return
		end
		local reward = Season.reward(rawTier, rawTrack)
		if reward == nil then
			failure = "bad_tier"
			return
		end
		local boosts = Entitlements.incomeBoosts(player, data.coinsBoostUntil, os.time())
		local income = Economy.incomePerSecond(data.garden, os.time(), boosts)
		-- Tout est calculé avant la marque : une erreur dans apply ne marque pas le palier.
		local given = apply(data, reward, income, now)
		Season.markClaimed(season, rawTier, rawTrack)
		given.reward = reward
		summary = given
		balance = data.coins
	end)
	if not applied then
		return
	end
	if failure or summary == nil then
		Remotes.Toast:FireClient(player, { kind = "error", reason = "season_" .. (failure or "bad_tier") })
		return
	end
	local payload: Summary = summary
	payload.kind = "season"
	payload.tier = rawTier
	payload.track = rawTrack
	Remotes.Toast:FireClient(player, payload)
	if type(payload.coins) == "number" and payload.coins > 0 then
		AnalyticsService.logEconomy(player, "Source", payload.coins, balance, AnalyticsService.Transaction.Gameplay, "Season")
	end
end

-- Titre de saison actif ? (pour le panneau de la parcelle)
function SeasonService.hasTitle(data: Profile): boolean
	return Season.hasTitle(data.season, Clock.now())
end

local started = false

function SeasonService.start()
	if started then
		return
	end
	started = true
	Remotes.ClaimSeason.OnServerEvent:Connect(onClaim)
	Players.PlayerRemoving:Connect(function(player)
		lastClaim[player] = nil
	end)
end

return SeasonService
