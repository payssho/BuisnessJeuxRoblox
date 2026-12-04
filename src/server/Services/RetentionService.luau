--!strict
-- Rétention : revenu hors-ligne à la connexion, récompense quotidienne, quêtes du jour, codes promo,
-- bonus sociaux (ami présent sur le serveur, membre du groupe).
-- Toutes les dates passent par Clock.now() (décalable dans Studio avec Config.DEBUG_TIME_OFFSET).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Data = require(Shared.Logic.Data)
local Economy = require(Shared.Logic.Economy)
local Offline = require(Shared.Logic.Offline)
local Daily = require(Shared.Logic.Daily)
local Quests = require(Shared.Logic.Quests)
local Codes = require(Shared.Logic.Codes)
local Throw = require(Shared.Logic.Throw)
local Validate = require(Shared.Logic.Validate)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Entitlements = require(script.Parent.Entitlements)
local Clock = require(script.Parent.Clock)
local SeasonService = require(script.Parent.SeasonService)
local AnalyticsService = require(script.Parent.AnalyticsService)

type Profile = Data.Profile

local ROLLOVER_CHECK = 60 -- secondes entre deux vérifications du changement de jour
local CODE_COOLDOWN = 2 -- secondes entre deux essais de code
local CODE_MAX_LENGTH = 20
local DAILY_BAG_FULL_SECONDS = 600 -- plante légendaire refusée (sac plein) : 600 s de son revenu

local RetentionService = {}

local rng = Random.new()
local lastCode: { [Player]: number } = {}
local lastDay: { [Player]: number } = {}
local friendCache: { [string]: boolean } = {}

local function nextNumber(): number
	return rng:NextNumber()
end

local function toastError(player: Player, reason: string)
	Remotes.Toast:FireClient(player, { kind = "error", reason = reason })
end

local function incomeOf(player: Player, data: Profile, now: number): number
	return Economy.incomePerSecond(data.garden, now, Entitlements.incomeBoosts(player, data.coinsBoostUntil, now, data.rebirths))
end

-- Régénère les quêtes si le jour a changé. Modifie data sans envoyer l'état. Renvoie true si régénérées.
local function refreshQuests(player: Player, data: Profile): boolean
	local day = Clock.day()
	if data.questDay == day and type(data.quests) == "table" and #data.quests > 0 then
		return false
	end
	data.quests = Quests.generate(day, incomeOf(player, data, Clock.now()), nextNumber) :: any
	data.questDay = day
	return true
end

-- Progression d'une quête. Modifie le profil sans envoyer l'état : à appeler depuis le callback
-- d'un DataService.update de l'appelant, ou là où l'état est poussé ensuite (boucle de revenu).
function RetentionService.track(player: Player, kind: string, amount: number)
	if amount <= 0 then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end
	refreshQuests(player, data)
	data.quests = Quests.progress(data.quests :: any, kind, amount) :: any
end

-- Rareté rare ou mieux (pour la quête « plantRare »).
local rareRank: { [string]: number } = {}
for i, rarity in Config.Rarities do
	rareRank[rarity.id] = i
end
function RetentionService.isRareOrBetter(plantId: string): boolean
	local def = Config.Plants[plantId]
	return def ~= nil and (rareRank[def.rarity] or 0) >= (rareRank.rare or math.huge)
end

----------------------------------------------------------------------------------------------------
-- Bonus sociaux

local function pairKey(a: number, b: number): string
	if a < b then
		return `{a}:{b}`
	end
	return `{b}:{a}`
end

local function areFriends(a: Player, b: Player): boolean
	local key = pairKey(a.UserId, b.UserId)
	local cached = friendCache[key]
	if cached ~= nil then
		return cached
	end
	local ok, result = pcall(function()
		return a:IsFriendsWith(b.UserId)
	end)
	local value = ok and result == true
	if ok then
		friendCache[key] = value -- une erreur réseau n'est pas mise en cache
	end
	return value
end

-- Recalcule le bonus ami de chaque joueur. leaving : joueur en train de partir (encore dans GetPlayers).
local function recomputeFriends(leaving: Player?)
	local players = {}
	for _, p in Players:GetPlayers() do
		if p ~= leaving then
			table.insert(players, p)
		end
	end
	for _, p in players do
		if p.Parent ~= Players then
			continue -- parti pendant un appel IsFriendsWith
		end
		local hasFriend = false
		for _, other in players do
			if other ~= p and areFriends(p, other) then
				hasFriend = true
				break
			end
		end
		if p.Parent == Players and Entitlements.get(p).friend ~= hasFriend then
			Entitlements.set(p, "friend", hasFriend)
			DataService.pushState(p) -- revenu affiché mis à jour
		end
	end
end

local function checkGroup(player: Player)
	if Config.GROUP_ID == 0 then
		return
	end
	local ok, result = pcall(function()
		return player:IsInGroup(Config.GROUP_ID)
	end)
	Entitlements.set(player, "group", ok and result == true)
end

----------------------------------------------------------------------------------------------------
-- Connexion : hors-ligne et quêtes

local function onLoaded(player: Player)
	-- Le profil passé par le BindableEvent est une copie : on relit le vrai via DataService.
	checkGroup(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local now = Clock.now()
	local lastSeen = data.lastSeen
	local coins = 0
	if lastSeen > 0 then
		coins = math.floor(Offline.earnings(incomeOf(player, data, now), lastSeen, now))
	end
	local seconds = now - lastSeen
	if coins > 0 then
		-- Repli : joint au prochain état (envoyé par l'update ci-dessous) au cas où le Toast serait perdu.
		DataService.setPendingWelcome(player, coins, seconds)
	end
	DataService.update(player, function(profile)
		refreshQuests(player, profile)
		if coins > 0 then
			profile.coins += coins
		end
		-- Déjà crédité : si le serveur plante avant la sauvegarde de départ, pas de double crédit.
		profile.lastSeen = os.time()
	end)
	lastDay[player] = Clock.day()
	if coins > 0 then
		-- Le client le reçoit via ToastBus (branché en premier) ; dédoublonné avec pendingWelcome.
		Remotes.Toast:FireClient(player, { kind = "welcomeBack", coins = coins, seconds = seconds })
		AnalyticsService.logEconomy(player, "Source", coins, data.coins, AnalyticsService.Transaction.Gameplay, "Offline")
	end
end

-- Changement de jour pour les joueurs en ligne : nouvelles quêtes et quotidien de nouveau disponible.
local function checkRollover()
	local day = Clock.day()
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data and lastDay[player] ~= day then
			lastDay[player] = day
			DataService.update(player, function(profile)
				refreshQuests(player, profile)
			end)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Remotes

local function onClaimDaily(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local now = Clock.now()
	local newState, reward = Daily.claim(data.daily, now, incomeOf(player, data, now))
	if reward == nil then
		toastError(player, "daily_claimed")
		return
	end
	local granted: Daily.DailyReward = reward
	local toast: { [string]: any } = { kind = "daily", day = newState.streak }
	local bagFull = false
	DataService.update(player, function(profile)
		profile.daily = newState
		if granted.coins then
			local coins = math.floor(granted.coins)
			profile.coins += coins
			toast.coins = coins
		elseif granted.seedRarity then
			local plantId = Throw.biomeAt(profile.maxDistance) .. "_" .. granted.seedRarity
			if #profile.bag >= Validate.BAG_MAX then
				bagFull = true
				local plant = { id = plantId, mutations = {}, plantedAt = 0, readyAt = 0 }
				local coins = math.floor(Economy.plantIncome(plant) * DAILY_BAG_FULL_SECONDS)
				profile.coins += coins
				toast.coins = coins
			else
				table.insert(profile.bag, plantId)
				toast.plantId = plantId
			end
		end
	end)
	Remotes.Toast:FireClient(player, toast)
	if toast.coins then
		AnalyticsService.logEconomy(player, "Source", toast.coins, data.coins, AnalyticsService.Transaction.Gameplay, "Daily")
	end
	if bagFull then
		toastError(player, "bag_full_daily")
	end
end

local function onClaimQuest(player: Player, rawIndex: any)
	local data = DataService.get(player)
	if not data then
		return
	end
	if refreshQuests(player, data) then
		-- Nouveau jour : les quêtes d'hier ont disparu.
		DataService.pushState(player)
		toastError(player, "quest_not_ready")
		return
	end
	local quests = data.quests :: { Quests.Quest }
	if type(rawIndex) ~= "number" or rawIndex ~= math.floor(rawIndex) or rawIndex < 1 or rawIndex > #quests then
		return
	end
	local quest = quests[rawIndex]
	if quest.claimed then
		toastError(player, "quest_claimed")
		return
	end
	if quest.progress < quest.target then
		toastError(player, "quest_not_ready")
		return
	end
	local reward = 0
	DataService.update(player, function(profile)
		local q = (profile.quests :: { Quests.Quest })[rawIndex]
		q.claimed = true
		reward = math.floor(q.reward)
		profile.coins += reward
		SeasonService.addXp(player, Config.Season.XP_QUEST)
	end)
	AnalyticsService.logEconomy(player, "Source", reward, data.coins, AnalyticsService.Transaction.Gameplay, "Quest")
end

local STUDIO_CODE = "TESTRICHE"
local STUDIO_CODE_REWARD = 1000000

local function onRedeemCode(player: Player, rawCode: any)
	if type(rawCode) ~= "string" then
		return
	end
	local clock = os.clock()
	local last = lastCode[player]
	if last ~= nil and clock - last < CODE_COOLDOWN then
		Remotes.Toast:FireClient(player, { kind = "code", ok = false, reason = "cooldown" })
		return
	end
	lastCode[player] = clock
	local data = DataService.get(player)
	if not data then
		return
	end
	if #rawCode > CODE_MAX_LENGTH then
		Remotes.Toast:FireClient(player, { kind = "code", ok = false, reason = "unknown" })
		return
	end
	-- Code de test réservé à Studio (répétable) : hors Studio, il se comporte comme un code inconnu.
	if RunService:IsStudio() and Codes.normalize(rawCode) == STUDIO_CODE then
		DataService.update(player, function(profile)
			profile.coins += STUDIO_CODE_REWARD
		end)
		Remotes.Toast:FireClient(player, { kind = "code", ok = true, reward = STUDIO_CODE_REWARD })
		return
	end
	local ok, reward, reason = Codes.redeem(data.codes, rawCode, Clock.now())
	if not ok or reward == nil then
		Remotes.Toast:FireClient(player, { kind = "code", ok = false, reason = reason or "unknown" })
		return
	end
	local key = Codes.normalize(rawCode)
	local amount: number = reward
	DataService.update(player, function(profile)
		profile.codes[key] = true
		profile.coins += amount
	end)
	Remotes.Toast:FireClient(player, { kind = "code", ok = true, reward = amount })
	AnalyticsService.logEconomy(player, "Source", amount, data.coins, AnalyticsService.Transaction.Gameplay, "Code")
end

----------------------------------------------------------------------------------------------------

local started = false

function RetentionService.start()
	if started then
		return
	end
	started = true

	DataService.onLoaded.Event:Connect(function(player: Player)
		local ok, err = pcall(onLoaded, player)
		if not ok then
			warn(`[RetentionService] connexion de {player.Name} : {err}`)
		end
	end)

	Remotes.ClaimDaily.OnServerEvent:Connect(onClaimDaily)
	Remotes.ClaimQuest.OnServerEvent:Connect(onClaimQuest)
	Remotes.RedeemCode.OnServerEvent:Connect(onRedeemCode)

	Players.PlayerAdded:Connect(function()
		recomputeFriends(nil)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastCode[player] = nil
		lastDay[player] = nil
		recomputeFriends(player)
		Entitlements.clear(player)
		-- Oublie les paires du joueur parti.
		local id = player.UserId
		for key in friendCache do
			local a, b = string.match(key, "^(-?%d+):(-?%d+)$")
			if tonumber(a) == id or tonumber(b) == id then
				friendCache[key] = nil
			end
		end
	end)
	if #Players:GetPlayers() > 0 then
		task.spawn(recomputeFriends, nil)
	end

	task.spawn(function()
		while true do
			task.wait(ROLLOVER_CHECK)
			local ok, err = pcall(checkRollover)
			if not ok then
				warn(`[RetentionService] changement de jour : {err}`)
			end
		end
	end)
end

return RetentionService
