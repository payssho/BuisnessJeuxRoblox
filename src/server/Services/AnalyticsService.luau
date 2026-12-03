--!strict
-- Analytics Roblox (Creator Dashboard → Analytics) : entonnoir d'accueil et flux de pièces.
-- Chaque appel à l'API est protégé par pcall : une panne d'analytics ne casse jamais le jeu.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RobloxAnalytics = game:GetService("AnalyticsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Onboarding = require(Shared.Logic.Onboarding)
local DataService = require(script.Parent.DataService)

local CURRENCY = "Coins"
local INCOME_FLUSH_EVERY = 60 -- secondes : le revenu du jardin est cumulé puis envoyé en un seul événement

local AnalyticsService = {}

-- Noms des types de transaction (Enum.AnalyticsEconomyTransactionType).
AnalyticsService.Transaction = {
	Gameplay = Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
	IAP = Enum.AnalyticsEconomyTransactionType.IAP.Name,
	Shop = Enum.AnalyticsEconomyTransactionType.Shop.Name,
}

local function warnOnce(label: string, err: any)
	warn(`[AnalyticsService] {label} : {err}`)
end

local function sendFunnel(player: Player, step: number)
	local ok, err = pcall(function()
		RobloxAnalytics:LogOnboardingFunnelStepEvent(player, step, Onboarding.STEPS[step])
	end)
	if not ok then
		warnOnce("entonnoir", err)
	end
end

-- Étape k de l'entonnoir (2 à 5), enregistrée une seule fois et seulement pour un nouveau joueur
-- (profile.onboarding.step == k-1). L'étape 1 est posée à la connexion (voir start).
function AnalyticsService.logFunnel(player: Player, step: number)
	local data = DataService.get(player)
	if data and Onboarding.advance(data, step) then
		sendFunnel(player, step)
	end
end

-- flowType "Source" ou "Sink" ; transactionType : un nom de AnalyticsService.Transaction.
function AnalyticsService.logEconomy(
	player: Player,
	flowType: string,
	amount: number,
	endingBalance: number,
	transactionType: string,
	itemSku: string?
)
	if amount <= 0 then
		return
	end
	local flow = if flowType == "Sink"
		then Enum.AnalyticsEconomyFlowType.Sink
		else Enum.AnalyticsEconomyFlowType.Source
	local ok, err = pcall(function()
		RobloxAnalytics:LogEconomyEvent(player, flow, CURRENCY, amount, endingBalance, transactionType, itemSku)
	end)
	if not ok then
		warnOnce("économie", err)
	end
end

-- Revenu du jardin : cumulé par joueur, envoyé au plus une fois par minute (itemSku "Income").
local income: { [Player]: { amount: number, balance: number, since: number } } = {}

local function flushIncome(player: Player)
	local entry = income[player]
	if entry and entry.amount > 0 then
		AnalyticsService.logEconomy(player, "Source", entry.amount, entry.balance, AnalyticsService.Transaction.Gameplay, "Income")
		entry.amount = 0
	end
end

function AnalyticsService.addIncome(player: Player, amount: number, endingBalance: number)
	local now = os.clock()
	local entry = income[player]
	if entry == nil then
		entry = { amount = 0, balance = endingBalance, since = now }
		income[player] = entry
	end
	entry.amount += amount
	entry.balance = endingBalance
	if now - entry.since >= INCOME_FLUSH_EVERY then
		entry.since = now
		flushIncome(player)
	end
end

local started = false

-- À appeler avant DataService.start (l'écoute de onLoaded doit être branchée avant les premiers profils).
function AnalyticsService.start()
	if started then
		return
	end
	started = true

	DataService.onLoaded.Event:Connect(function(player: Player)
		-- Le profil du BindableEvent est une copie : on modifie le vrai (sauvegardé avec le reste).
		local data = DataService.get(player)
		if data and Onboarding.arrive(data) then
			sendFunnel(player, 1)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		flushIncome(player)
		income[player] = nil
	end)
end

return AnalyticsService
