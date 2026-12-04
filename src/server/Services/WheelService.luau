--!strict
-- Roue de la chance : le serveur consomme un tour (gratuit du jour d'abord, puis en réserve), tire la case et accorde
-- la récompense dans UN SEUL DataService.update ; le client n'anime que le résultat (Toast "wheel").
-- Les tours gratuits ne sont pas des objets payants : ils restent utilisables même si les objets aléatoires payants
-- sont restreints (seul l'achat d'un tour en plus est refusé, voir ShopService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Economy = require(Shared.Logic.Economy)
local Wheel = require(Shared.Logic.Wheel)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Entitlements = require(script.Parent.Entitlements)
local RewardGrant = require(script.Parent.RewardGrant)
local Clock = require(script.Parent.Clock)
local AnalyticsService = require(script.Parent.AnalyticsService)

type Summary = { [string]: any }

local WheelService = {}

local lastSpin: { [Player]: number } = {}
local rng = Random.new()

local function nextNumber(): number
	return rng:NextNumber()
end

local function onSpin(player: Player)
	local clock = os.clock()
	local last = lastSpin[player]
	if last ~= nil and clock - last < Config.Wheel.COOLDOWN then
		-- Le client libère son bouton sur cette erreur (sinon il resterait sur « La roue tourne… »).
		Remotes.Toast:FireClient(player, { kind = "error", reason = "wheel_no_spin" })
		return
	end
	if not DataService.get(player) then
		return
	end
	lastSpin[player] = clock

	local index = 0
	local summary: Summary? = nil
	local balance = 0
	local applied = DataService.update(player, function(data)
		-- Tour consommé, case tirée et récompense accordée sans aucun yield entre les trois.
		if Wheel.spinsAvailable(data.wheel, Clock.day()) <= 0 then
			return
		end
		local picked = Wheel.pick(nextNumber)
		local segment = Wheel.SEGMENTS[picked]
		local now = os.time()
		local boosts = Entitlements.incomeBoosts(player, data.coinsBoostUntil, now, data.rebirths)
		local income = Economy.incomePerSecond(data.garden, now, boosts)
		-- Tout est calculé avant la marque : une erreur dans apply ne consomme pas le tour.
		local given = RewardGrant.apply(data, segment, income, now)
		if given == nil then
			return
		end
		Wheel.consume(data.wheel, Clock.day())
		index = picked
		summary = given
		balance = data.coins
	end)
	if not applied then
		return
	end
	if index == 0 or summary == nil then
		Remotes.Toast:FireClient(player, { kind = "error", reason = "wheel_no_spin" })
		return
	end
	local reward: Summary = summary
	Remotes.Toast:FireClient(player, { kind = "wheel", index = index, segment = Wheel.SEGMENTS[index].id, reward = reward })
	if type(reward.coins) == "number" and reward.coins > 0 then
		AnalyticsService.logEconomy(player, "Source", reward.coins, balance, AnalyticsService.Transaction.Gameplay, "Wheel")
	end
end

local started = false

function WheelService.start()
	if started then
		return
	end
	started = true
	Remotes.SpinWheel.OnServerEvent:Connect(onSpin)
	Players.PlayerRemoving:Connect(function(player)
		lastSpin[player] = nil
	end)
end

return WheelService
