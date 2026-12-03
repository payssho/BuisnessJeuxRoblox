--!strict
-- Améliorations : niveau de force et cases de jardin, payées en pièces.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Economy = require(Shared.Logic.Economy)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local AnalyticsService = require(script.Parent.AnalyticsService)

local SLOTS_PER_PURCHASE = 2

local UpgradeService = {}

local function toastError(player: Player, reason: string)
	Remotes.Toast:FireClient(player, { kind = "error", reason = reason })
end

local function onBuyStrength(player: Player)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local cost = Economy.strengthCost(profile.strengthLevel)
	if profile.coins < cost then
		toastError(player, "not_enough_coins")
		return
	end
	DataService.update(player, function(data)
		data.coins -= cost
		data.strengthLevel += 1
	end)
	AnalyticsService.logEconomy(player, "Sink", cost, profile.coins, AnalyticsService.Transaction.Shop, "Strength")
	AnalyticsService.logFunnel(player, 5)
end

local function onBuySlot(player: Player)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local n = profile.slots + 1
	if n > Config.MAX_SLOTS then
		toastError(player, "max_slots")
		return
	end
	local cost = Economy.slotCost(n)
	if profile.coins < cost then
		toastError(player, "not_enough_coins")
		return
	end
	DataService.update(player, function(data)
		data.coins -= cost
		data.slots = math.min(data.slots + SLOTS_PER_PURCHASE, Config.MAX_SLOTS)
	end)
	AnalyticsService.logEconomy(player, "Sink", cost, profile.coins, AnalyticsService.Transaction.Shop, "Slot")
	AnalyticsService.logFunnel(player, 5)
end

local started = false

function UpgradeService.start()
	if started then
		return
	end
	started = true

	Remotes.BuyStrength.OnServerEvent:Connect(onBuyStrength)
	Remotes.BuySlot.OnServerEvent:Connect(onBuySlot)
end

return UpgradeService
