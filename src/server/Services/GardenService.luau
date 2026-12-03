--!strict
-- Jardin : plantation depuis le sac, limite de plantes par serveur, revenu crédité chaque seconde.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Economy = require(Shared.Logic.Economy)
local Validate = require(Shared.Logic.Validate)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Entitlements = require(script.Parent.Entitlements)
local RetentionService = require(script.Parent.RetentionService)
local AnalyticsService = require(script.Parent.AnalyticsService)

local INCOME_TICK = 1 -- secondes
local STATE_PUSH_EVERY = 5 -- secondes entre deux envois d'état dus au revenu

local GardenService = {}

local maturityByRarity: { [string]: number } = {}
for _, rarity in Config.Rarities do
	maturityByRarity[rarity.id] = rarity.maturity
end

-- Fractions de pièces pas encore créditées (le revenu n'est pas forcément entier).
local pendingIncome: { [Player]: number } = {}
local lastPush: { [Player]: number } = {}

local function maturityOf(plantId: string): number
	local def = Config.Plants[plantId]
	if def == nil then
		return 0
	end
	return maturityByRarity[def.rarity] or 0
end

-- Nombre de plantes en terre sur tout le serveur (profils chargés).
function GardenService.serverPlantCount(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			count += #data.garden
		end
	end
	return count
end

local function onPlant(player: Player, bagIndex: any)
	local profile = DataService.get(player)
	if not profile then
		return
	end

	local ok, reason = Validate.canPlant(profile, bagIndex, Entitlements.slotBonus(player))
	if not ok then
		Remotes.Toast:FireClient(player, { kind = "error", reason = reason })
		return
	end
	if GardenService.serverPlantCount() >= Config.MAX_PLANTS_PER_SERVER then
		Remotes.Toast:FireClient(player, { kind = "error", reason = "server_full" })
		return
	end

	local planted = false
	DataService.update(player, function(data)
		local plantId = table.remove(data.bag, bagIndex)
		if plantId == nil then
			return
		end
		planted = true
		local now = os.time()
		table.insert(data.garden, {
			id = plantId,
			mutations = {},
			plantedAt = now,
			readyAt = now + maturityOf(plantId),
		})
		if RetentionService.isRareOrBetter(plantId) then
			RetentionService.track(player, "plantRare", 1)
		end
	end)
	if planted then
		AnalyticsService.logFunnel(player, 4)
	end
end

local function creditPlayer(player: Player, elapsed: number, now: number, clock: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	local boosts = Entitlements.get(player)
	local income = Economy.incomePerSecond(data.garden, now, {
		coins2x = boosts.coins2x,
		friend = boosts.friend,
		group = boosts.group,
	}) * elapsed
	local total = (pendingIncome[player] or 0) + income
	local whole = math.floor(total)
	pendingIncome[player] = total - whole
	if whole > 0 then
		data.coins += whole
		RetentionService.track(player, "earn", whole)
		AnalyticsService.addIncome(player, whole, data.coins)
		local last = lastPush[player]
		if last == nil or clock - last >= STATE_PUSH_EVERY then
			lastPush[player] = clock
			DataService.pushState(player)
		end
	end
end

-- elapsed : temps réellement écoulé depuis le tick précédent (retour de task.wait).
local function creditIncome(elapsed: number)
	local now = os.time()
	local clock = os.clock()
	for _, player in Players:GetPlayers() do
		-- Un profil défectueux ne doit pas bloquer le revenu des autres joueurs.
		local ok, err = pcall(creditPlayer, player, elapsed, now, clock)
		if not ok then
			warn(`[GardenService] revenu de {player.Name} : {err}`)
		end
	end
end

local started = false

function GardenService.start()
	if started then
		return
	end
	started = true

	Remotes.Plant.OnServerEvent:Connect(onPlant)
	Players.PlayerRemoving:Connect(function(player)
		pendingIncome[player] = nil
		lastPush[player] = nil
	end)

	task.spawn(function()
		while true do
			local elapsed = task.wait(INCOME_TICK)
			creditIncome(elapsed)
		end
	end)
end

return GardenService
