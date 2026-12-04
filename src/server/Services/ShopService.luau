--!strict
-- Boutique Robux : developer products (ProcessReceipt), gamepasses (UserOwnsGamePassAsync à l'arrivée,
-- PromptGamePassPurchaseFinished) et lancer auto. Aucun achat ne bloque la progression.
--
-- ProcessReceipt : PurchaseGranted seulement après un DataService.update réussi, l'effet et
-- Receipts.mark étant appliqués dans le MÊME update (un reçu rejoué n'est jamais crédité deux fois) ;
-- toute erreur → NotProcessedYet (Roblox rejouera le reçu plus tard) et un warn avec joueur + produit.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Data = require(Shared.Logic.Data)
local Economy = require(Shared.Logic.Economy)
local Receipts = require(Shared.Logic.Receipts)
local Throw = require(Shared.Logic.Throw)
local Validate = require(Shared.Logic.Validate)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Entitlements = require(script.Parent.Entitlements)
local ThrowService = require(script.Parent.ThrowService)
local SeasonService = require(script.Parent.SeasonService)
local RewardGrant = require(script.Parent.RewardGrant)
local WeatherService = require(script.Parent.WeatherService)
local AnalyticsService = require(script.Parent.AnalyticsService)

type Profile = Data.Profile
-- Résumé envoyé au client dans le Toast "purchase".
type Summary = { [string]: any }

local M = Config.Monetization
local OWNERSHIP_RETRY_DELAY = 2
-- Objets aléatoires payants : affichent leurs probabilités et sont refusés si PolicyService les restreint pour le joueur.
-- luck15 et superLuck modifient les probabilités de rareté : mêmes règles. vip et starter (avantages mixtes) restent vendus,
-- mais leur part « chance » est ignorée pour un joueur restreint (voir Economy.luck et GRANTS.starter).
local PAID_RANDOM = { wheelSpin = true, mysterySeed = true, mysteryTriple = true, luck15 = true, superLuck = true }
local TOGGLE_COOLDOWN = 0.3

local ShopService = {}

local rng = Random.new()
local function nextNumber(): number
	return rng:NextNumber()
end

-- id Roblox → clé (seulement les ids déjà créés, ≠ 0).
local productKeyById: { [number]: string } = {}
for key, id in M.Products do
	if id ~= 0 then
		productKeyById[id] = key
	end
end
local passKeyById: { [number]: string } = {}
for key, id in M.Passes do
	if id ~= 0 then
		passKeyById[id] = key
	end
end

local function incomeOf(player: Player, data: Profile, now: number): number
	return Economy.incomePerSecond(data.garden, now, Entitlements.incomeBoosts(player, data.coinsBoostUntil, now, data.rebirths))
end

local function luckOf(player: Player, data: Profile, now: number): number
	local boosts = Entitlements.get(player)
	return Economy.luck({
		vip = boosts.vip,
		superLuck = boosts.superLuck,
		luckBoostUntil = data.luckBoostUntil,
		paidLuckUntil = data.paidLuckUntil,
	}, now, Entitlements.paidRandomRestricted(player))
end

-- Valeur en pièces d'une graine qui ne rentre pas dans le sac : revenu/s de la plante × N secondes.
local function seedFallbackCoins(plantId: string): number
	return RewardGrant.seedFallbackCoins(plantId)
end

-- Chaque effet calcule tout AVANT de modifier le profil : une erreur ne laisse pas d'achat à moitié crédité.
local GRANTS: { [string]: (player: Player, data: Profile, now: number) -> Summary } = {}

function GRANTS.starter(player, data, now)
	local coins = Economy.packCoins(M.STARTER_COINS_FLOOR, M.STARTER_COINS_SECONDS, incomeOf(player, data, now))
	if data.starterPackBought then
		-- Déjà acheté (achat rejoué ou acheté sur un autre serveur) : l'équivalent en pièces, rien n'est perdu.
		data.coins += coins
		return { coins = coins, alreadyBought = true }
	end
	local seed = Throw.biomeAt(data.maxDistance) .. "_epic"
	local bagFull = #data.bag >= Validate.BAG_MAX
	local extra = if bagFull then seedFallbackCoins(seed) else 0
	-- Joueur restreint : pas de part « chance » dans le pack (les pièces et la graine restent).
	local luckSeconds = if Entitlements.paidRandomRestricted(player) then 0 else M.STARTER_LUCK_SECONDS
	local luckUntil = math.max(now, data.paidLuckUntil) + luckSeconds

	data.coins += coins + extra
	if not bagFull then
		table.insert(data.bag, seed)
	end
	if luckSeconds > 0 then
		data.paidLuckUntil = luckUntil
	end
	data.starterPackBought = true
	return {
		coins = coins + extra,
		plantId = if bagFull then nil else seed,
		luckSeconds = if luckSeconds > 0 then luckSeconds else nil,
	}
end

function GRANTS.luck15(_player, data, now)
	data.paidLuckUntil = math.max(now, data.paidLuckUntil) + M.LUCK_BOOST_SECONDS
	return { luckSeconds = data.paidLuckUntil - now }
end

function GRANTS.instantGrow(_player, data, now)
	local count = 0
	for _, plant in data.garden do
		if plant.readyAt > now then
			plant.readyAt = now
			count += 1
		end
	end
	return { plants = count }
end

function GRANTS.forceWeather(_player, _data, _now)
	-- L'orage est lancé après l'enregistrement du reçu (voir afterGrant) : il touche tous les jardins.
	return { weather = "storm" }
end

local function coinPack(key: string)
	local pack = M.CoinPacks[key]
	GRANTS[key] = function(player, data, now)
		local coins = Economy.packCoins(pack.floor, pack.seconds, incomeOf(player, data, now))
		data.coins += coins
		return { coins = coins }
	end
end
coinPack("coins25")
coinPack("coins99")
coinPack("coins299")
coinPack("coins999")

-- Un tirage de graine mystère (chance x2) : dans le sac s'il reste de la place, sinon pièces. Même tirage pour x1 et x3.
local function rollMystery(player: Player, data: Profile, now: number): (string, number)
	local luck = luckOf(player, data, now) * M.MYSTERY_LUCK_MULT
	local plantId = Throw.rollPlant(data.maxDistance, luck, nextNumber)
	if #data.bag >= Validate.BAG_MAX then
		local coins = seedFallbackCoins(plantId)
		data.coins += coins
		return plantId, coins
	end
	table.insert(data.bag, plantId)
	return plantId, 0
end

function GRANTS.mysterySeed(player, data, now)
	local plantId, coins = rollMystery(player, data, now)
	if coins > 0 then
		return { coins = coins, rolled = plantId }
	end
	return { plantId = plantId }
end

-- 3 graines mystère : { plantIds = graines au sac, coins = pièces des graines qui ne rentraient pas }.
function GRANTS.mysteryTriple(player, data, now)
	local plantIds = {}
	local coins = 0
	for _ = 1, 3 do
		local plantId, fallback = rollMystery(player, data, now)
		if fallback > 0 then
			coins += fallback
		else
			table.insert(plantIds, plantId)
		end
	end
	return { plantIds = plantIds, coins = if coins > 0 then coins else nil }
end

-- Pièces x3 pendant 10 min (cumulable : la durée s'ajoute), se multiplie avec le pass x2.
function GRANTS.boost3x(_player, data, now)
	data.coinsBoostUntil = math.max(now, data.coinsBoostUntil) + M.BOOST3X_SECONDS
	return { coinsBoostSeconds = data.coinsBoostUntil - now }
end

-- Un tour de roue en plus (réserve de tours, voir WheelService).
function GRANTS.wheelSpin(_player, data, _now)
	data.wheel.bonusSpins += 1
	return { spins = data.wheel.bonusSpins }
end

-- +5 paliers de saison.
function GRANTS.seasonSkip(player, data, now)
	return SeasonService.skip(data, incomeOf(player, data, now))
end

-- Effets hors profil, après l'enregistrement du reçu. Un échec est signalé, jamais silencieux.
local function afterGrant(player: Player, key: string)
	if key == "forceWeather" then
		local ok, result = pcall(WeatherService.force, "storm", player)
		if not ok or result ~= true then
			warn(`[ShopService] météo forcée NON appliquée pour {player.Name} ({player.UserId}) : {result}`)
		end
	end
end

local function processReceipt(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = DataService.get(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseId = tostring(receiptInfo.PurchaseId)
	if Receipts.alreadyGranted(profile, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local key = productKeyById[receiptInfo.ProductId]
	local grant = if key then GRANTS[key] else nil
	if key == nil or grant == nil then
		warn(`[ShopService] produit inconnu {receiptInfo.ProductId} pour {player.Name} ({player.UserId}) : reçu laissé en attente`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if PAID_RANDOM[key] and Entitlements.paidRandomRestricted(player) then
		-- Un achat Robux déjà payé ne se perd jamais : accordé normalement, mais signalé (le client ne propose plus ces achats).
		warn(`[ShopService] {key} acheté par {player.Name} ({player.UserId}) alors que les objets aléatoires payants sont restreints : accordé quand même`)
	end

	local summary: Summary? = nil
	local ok, err = pcall(function()
		local applied = DataService.update(player, function(data)
			summary = grant(player, data, os.time())
			Receipts.mark(data, purchaseId)
		end)
		if not applied then
			error("profil non chargé")
		end
	end)
	if not ok then
		warn(`[ShopService] achat {key} ({purchaseId}) NON accordé pour {player.Name} ({player.UserId}) : {err}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	DataService.save(player)
	afterGrant(player, key)
	if summary and type(summary.coins) == "number" then
		AnalyticsService.logEconomy(player, "Source", summary.coins, profile.coins, AnalyticsService.Transaction.IAP, key)
	end
	local payload: Summary = summary or {}
	payload.kind = "purchase"
	payload.key = key
	Remotes.Toast:FireClient(player, payload)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Ne lève jamais : une erreur inattendue = NotProcessedYet, rejoué plus tard par Roblox.
local function safeProcessReceipt(receiptInfo: { [string]: any }): Enum.ProductPurchaseDecision
	local ok, result = pcall(processReceipt, receiptInfo)
	if ok then
		return result
	end
	warn(`[ShopService] ProcessReceipt (joueur {receiptInfo.PlayerId}, produit {receiptInfo.ProductId}) : {result}`)
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

-- Passes --------------------------------------------------------------------------------------------

local function grantPass(player: Player, key: string)
	if player.Parent ~= Players then
		return
	end
	local wasOwned = Entitlements.get(player).autoThrow
	Entitlements.set(player, key, true)
	if key == "autoThrow" and not wasOwned then
		Entitlements.set(player, "autoOn", true) -- activé par défaut, désactivable avec le bouton Auto
	end
end

local function ownsPass(player: Player, passId: number): boolean?
	for attempt = 1, 2 do
		local ok, result = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
		if ok then
			return result == true
		end
		if attempt == 1 then
			task.wait(OWNERSHIP_RETRY_DELAY)
		else
			warn(`[ShopService] UserOwnsGamePassAsync({passId}) pour {player.Name} ({player.UserId}) : {result}`)
		end
	end
	return nil
end

local function checkPasses(player: Player)
	local changed = false
	for key, id in M.Passes do
		if id ~= 0 and player.Parent == Players then
			if ownsPass(player, id) == true then
				grantPass(player, key)
				changed = true
			end
		end
	end
	if changed and player.Parent == Players then
		DataService.pushState(player)
	end
end

local function onPassPurchaseFinished(player: Player, passId: number, purchased: boolean)
	if not purchased then
		return
	end
	local key = passKeyById[passId]
	if key == nil then
		warn(`[ShopService] pass inconnu {passId} acheté par {player.Name} ({player.UserId})`)
		return
	end
	grantPass(player, key)
	DataService.pushState(player)
	Remotes.Toast:FireClient(player, { kind = "purchase", key = key, pass = true })
end

-- Test dans Studio ----------------------------------------------------------------------------------
-- Tant qu'un pass / produit n'a pas d'id Roblox (0), Studio ne peut pas ouvrir de vraie invite d'achat.
-- Dans Studio uniquement, on accorde directement l'effet pour pouvoir tester la boutique.
-- RunService:IsStudio() est faux sur les vrais serveurs : ce remote n'y fait rien.

local lastStudioBuy: { [Player]: number } = {}

local function onStudioBuy(player: Player, key: any)
	if not RunService:IsStudio() or type(key) ~= "string" then
		return
	end
	local now = os.clock()
	if lastStudioBuy[player] and now - lastStudioBuy[player] < TOGGLE_COOLDOWN then
		return
	end
	lastStudioBuy[player] = now

	if M.Passes[key] ~= nil then
		if PAID_RANDOM[key] and Entitlements.paidRandomRestricted(player) then
			Remotes.Toast:FireClient(player, { kind = "error", reason = "paid_random_restricted" })
			return
		end
		grantPass(player, key)
		DataService.pushState(player)
		Remotes.Toast:FireClient(player, { kind = "purchase", key = key, pass = true })
		return
	end
	local grant = if M.Products[key] ~= nil then GRANTS[key] else nil
	if grant == nil then
		return
	end
	if PAID_RANDOM[key] and Entitlements.paidRandomRestricted(player) then
		Remotes.Toast:FireClient(player, { kind = "error", reason = "paid_random_restricted" })
		return
	end
	local summary: Summary? = nil
	local applied = DataService.update(player, function(data)
		summary = grant(player, data, os.time())
	end)
	if not applied then
		return
	end
	afterGrant(player, key)
	local payload: Summary = summary or {}
	payload.kind = "purchase"
	payload.key = key
	Remotes.Toast:FireClient(player, payload)
end

-- Lancer auto ---------------------------------------------------------------------------------------

local lastToggle: { [Player]: number } = {}
local warnedFull: { [Player]: boolean } = {}

local function onToggleAuto(player: Player, wanted: any)
	if not Entitlements.get(player).autoThrow then
		return
	end
	local now = os.clock()
	if lastToggle[player] and now - lastToggle[player] < TOGGLE_COOLDOWN then
		return
	end
	lastToggle[player] = now
	local on = if type(wanted) == "boolean" then wanted else not Entitlements.flag(player, "autoOn")
	Entitlements.set(player, "autoOn", on)
	warnedFull[player] = nil
	DataService.pushState(player)
end

local function autoThrowTick()
	for _, player in Players:GetPlayers() do
		if Entitlements.get(player).autoThrow and Entitlements.flag(player, "autoOn") then
			local ok, thrown, reason = pcall(ThrowService.performThrow, player, Config.AUTO_THROW_CHARGE, { auto = true })
			if not ok then
				warn(`[ShopService] lancer auto de {player.Name} : {thrown}`)
			elseif thrown then
				warnedFull[player] = nil
			elseif reason == "bag_full" and not warnedFull[player] then
				-- Une seule alerte tant que le sac reste plein.
				warnedFull[player] = true
				Remotes.Toast:FireClient(player, { kind = "error", reason = "bag_full_auto" })
			end
		end
	end
end

-- Politique du joueur (PolicyService) ------------------------------------------------------------------
-- ArePaidRandomItemsRestricted vrai = ni vente ni invite pour wheelSpin / mysterySeed / mysteryTriple / luck15 / superLuck (vip et starter : sans leur part chance).
-- Appel en échec : restreint en ligne (prudence), libre dans Studio (où le service peut manquer).

local function loadPolicy(player: Player)
	local restricted = not RunService:IsStudio()
	for attempt = 1, 2 do
		local ok, result = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if ok and type(result) == "table" then
			restricted = (result :: any).ArePaidRandomItemsRestricted == true
			break
		end
		if attempt == 1 then
			task.wait(OWNERSHIP_RETRY_DELAY)
		else
			warn(`[ShopService] GetPolicyInfoForPlayerAsync pour {player.Name} ({player.UserId}) : {result} (restreint = {restricted})`)
		end
	end
	if player.Parent ~= Players then
		return
	end
	Entitlements.setPaidRandomRestricted(player, restricted)
	DataService.pushState(player)
end

local started = false

function ShopService.start()
	if started then
		return
	end
	started = true

	MarketplaceService.ProcessReceipt = safeProcessReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPassPurchaseFinished)
	Remotes.ToggleAuto.OnServerEvent:Connect(onToggleAuto)
	Remotes.StudioBuy.OnServerEvent:Connect(onStudioBuy)

	DataService.onLoaded.Event:Connect(function(player: Player)
		task.spawn(checkPasses, player)
		task.spawn(loadPolicy, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastToggle[player] = nil
		warnedFull[player] = nil
		lastStudioBuy[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(Config.AUTO_THROW_PERIOD)
			autoThrowTick()
		end
	end)
end

return ShopService
