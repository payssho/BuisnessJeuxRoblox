--!strict
-- Sauvegarde des profils joueurs (ProfileStore, session locking) et envoi de l'état au client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Data = require(Shared.Logic.Data)
local Economy = require(Shared.Logic.Economy)
local Daily = require(Shared.Logic.Daily)
local Season = require(Shared.Logic.Season)
local Wheel = require(Shared.Logic.Wheel)
local Config = require(Shared.Logic.Config)
local Remotes = require(Shared.Remotes)
local ProfileStore = require(script.Parent.Parent.Vendor.ProfileStore)
local Entitlements = require(script.Parent.Entitlements)
local Clock = require(script.Parent.Clock)

type Profile = Data.Profile

local STORE_NAME = "LanceGraines_v1"
local KICK_MESSAGE = "Could not load your save. Please rejoin in a moment."

-- Champs envoyés au client : jamais receipts ni codes.
local SNAPSHOT_KEYS = {
	"coins",
	"strengthLevel",
	"slots",
	"bag",
	"garden",
	"maxDistance",
	"daily",
	"quests",
	"questDay",
	"stats",
	"rebirths",
}

local DataService = {}
DataService.onLoaded = Instance.new("BindableEvent") -- (player, profile.Data)
DataService.changed = Instance.new("BindableEvent") -- (player) après chaque DataService.update

local store = ProfileStore.New(STORE_NAME, Data.template())
local profiles: { [Player]: any } = {}
-- Message « Bon retour » à joindre une seule fois au prochain état envoyé (repli du Toast welcomeBack).
local pendingWelcome: { [Player]: { coins: number, seconds: number } } = {}

local function keyFor(player: Player): string
	return "Player_" .. player.UserId
end

local function snapshot(player: Player, data: Profile): { [string]: any }
	local out = {}
	for _, key in SNAPSHOT_KEYS do
		out[key] = (data :: any)[key]
	end
	-- Revenu courant (plantes mûres, boosts compris) : calculé ici pour que le HUD n'ait pas à connaître les passes.
	local now = os.time()
	out.incomePerSecond = Economy.incomePerSecond(data.garden, now, Entitlements.incomeBoosts(player, data.coinsBoostUntil, now, data.rebirths))
	-- Quotidien disponible ? (même horloge que RetentionService, décalable dans Studio)
	out.dailyStatus = Daily.status(data.daily, Clock.now())
	-- Boutique : passes possédés, cases du pass (profile.slots reste la valeur sauvegardée), lancer auto,
	-- offre du pack de départ (jamais acheté et moins de STARTER_OFFER_DAYS jours depuis la première connexion).
	out.passes = Entitlements.passes(player)
	out.slotBonus = Entitlements.slotBonus(player)
	out.autoThrowOn = Entitlements.flag(player, "autoOn")
	out.luckBoostUntil = data.luckBoostUntil
	out.paidLuckUntil = data.paidLuckUntil
	-- Pass Saison : vue réconcilie avec la saison en cours (sans toucher au profil), boost x3 et Dorée en attente.
	out.season = Season.reconcile(table.clone(data.season), Clock.now())
	out.coinsBoostUntil = data.coinsBoostUntil
	out.goldenPending = data.goldenPending
	-- Roue : tours en réserve, et tours utilisables maintenant (gratuit du jour compris) pour la flèche rouge.
	out.wheel = data.wheel
	out.wheelSpins = Wheel.spinsAvailable(data.wheel, Clock.day())
	out.wheelFree = Wheel.freeAvailable(data.wheel, Clock.day())
	-- Roue payante, graines mystère : masquées côté client si la politique du joueur les restreint.
	out.paidRandomRestricted = Entitlements.paidRandomRestricted(player)
	out.serverTime = os.time()
	out.starterOffer = data.starterPackBought ~= true
		and (data.firstJoin == 0 or Clock.now() - data.firstJoin < Config.STARTER_OFFER_DAYS * 86400)
	return out
end

local function sendState(player: Player, data: Profile)
	local out = snapshot(player, data)
	local welcome = pendingWelcome[player]
	if welcome then
		pendingWelcome[player] = nil
		out.pendingWelcome = welcome
	end
	Remotes.State:FireClient(player, out)
end

-- Joint { coins, seconds } au prochain état envoyé, une seule fois.
function DataService.setPendingWelcome(player: Player, coins: number, seconds: number)
	pendingWelcome[player] = { coins = coins, seconds = seconds }
end

function DataService.get(player: Player): Profile?
	local profile = profiles[player]
	if profile and profile:IsActive() then
		return profile.Data
	end
	return nil
end

-- Applique fn au profil puis renvoie l'état filtré au joueur. Sans effet si le profil n'est pas chargé.
-- Renvoie true si fn a été appliquée (les erreurs de fn remontent à l'appelant).
function DataService.update(player: Player, fn: (Profile) -> ()): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	fn(data)
	sendState(player, data)
	DataService.changed:Fire(player)
	return true
end

-- Demande une sauvegarde immédiate (en tâche de fond), ex. juste après un achat Robux.
function DataService.save(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

-- Renvoie l'état filtré au joueur sans rien modifier (ex. après des crédits de revenu groupés).
function DataService.pushState(player: Player)
	local data = DataService.get(player)
	if data then
		sendState(player, data)
	end
end

local function releaseProfile(player: Player)
	pendingWelcome[player] = nil
	local profile = profiles[player]
	if not profile then
		return
	end
	profiles[player] = nil
	if profile:IsActive() then
		profile.Data.lastSeen = os.time()
		profile:EndSession()
	end
end

local function loadProfile(player: Player)
	local profile = store:StartSessionAsync(keyFor(player), {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		-- Session impossible (DataStore en panne, session bloquée, ou joueur parti pendant le chargement).
		if player.Parent == Players then
			player:Kick(KICK_MESSAGE)
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile.Data = Data.reconcile(profile.Data)
	if profile.Data.firstJoin == 0 then
		profile.Data.firstJoin = os.time()
	end

	-- Horodate aussi chaque sauvegarde automatique : après un plantage du serveur, le temps passé en
	-- ligne n'est pas repayé comme revenu hors-ligne à la connexion suivante.
	profile.OnSave:Connect(function()
		if type(profile.Data) == "table" then
			profile.Data.lastSeen = os.time()
		end
	end)

	-- Horodate juste avant la dernière sauvegarde (départ, fermeture du serveur, session reprise ailleurs).
	profile.OnLastSave:Connect(function()
		if type(profile.Data) == "table" then
			profile.Data.lastSeen = os.time()
		end
	end)

	profile.OnSessionEnd:Connect(function()
		-- Fin voulue (départ, fermeture) : releaseProfile a déjà retiré l'entrée.
		if profiles[player] ~= profile then
			return
		end
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick(KICK_MESSAGE)
		end
	end)

	if player.Parent ~= Players then
		-- Parti pendant le chargement.
		profile:EndSession()
		return
	end

	profiles[player] = profile
	DataService.onLoaded:Fire(player, profile.Data)
	sendState(player, profile.Data)
end

-- Outil de test Studio uniquement : player:SetAttribute("DebugAddCoins", 100) depuis la barre de commande (vue Serveur).
local function watchDebugCoins(player: Player)
	player:GetAttributeChangedSignal("DebugAddCoins"):Connect(function()
		local amount = player:GetAttribute("DebugAddCoins")
		if type(amount) ~= "number" or amount == 0 then
			return
		end
		player:SetAttribute("DebugAddCoins", nil)
		DataService.update(player, function(data)
			data.coins += amount
		end)
		local data = DataService.get(player)
		if data then
			print(`[DataService] {player.Name} : {data.coins} pièces`)
		end
	end)
end

local started = false
local loading: { [Player]: boolean } = {}

function DataService.start()
	if started then
		return
	end
	started = true

	local function onPlayerAdded(player: Player)
		-- Un joueur peut apparaître à la fois dans GetPlayers() et PlayerAdded : une seule session.
		if loading[player] or profiles[player] then
			return
		end
		loading[player] = true
		if RunService:IsStudio() then
			watchDebugCoins(player)
		end
		local ok, err = pcall(loadProfile, player)
		loading[player] = nil
		if not ok then
			warn(`[DataService] chargement de {player.Name} : {err}`)
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(releaseProfile)

	-- Joueurs arrivés avant le lancement du script.
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	-- Fermeture du serveur : horodate et libère les profils restants ; ProfileStore attend la fin des sauvegardes.
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			releaseProfile(player)
		end
	end)
end

return DataService
