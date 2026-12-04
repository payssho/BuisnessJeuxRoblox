--!strict
-- Jardin : plantation depuis le sac (jardin plein → remplace la plante la plus faible si la nouvelle rapporte plus),
-- vente depuis le sac (Sell), retrait du jardin (Uproot), limite de plantes par serveur, revenu crédité chaque seconde.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local Economy = require(Shared.Logic.Economy)
local Planting = require(Shared.Logic.Planting)
local Rebirth = require(Shared.Logic.Rebirth)
local Validate = require(Shared.Logic.Validate)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Entitlements = require(script.Parent.Entitlements)
local RetentionService = require(script.Parent.RetentionService)
local SeasonService = require(script.Parent.SeasonService)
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
local rng = Random.new()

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

-- Plantes retirées du jardin vers le sac pendant la session : les replanter ne relance pas
-- le tirage Géante (sinon Retirer → Planter en boucle serait un reroll gratuit).
local noRoll: { [Player]: { [string]: number } } = {}

-- Renvoie (Géante ?, replantée ?) : une plante retirée puis replantée ne redonne ni tirage ni XP de plantation.
local function rollGiant(player: Player, plantId: string): (boolean, boolean)
	local counts = noRoll[player]
	local n = counts and counts[plantId] or 0
	if n > 0 then
		counts[plantId] = if n > 1 then n - 1 else nil
		return false, true
	end
	return rng:NextNumber() < Config.GIANT_CHANCE, false
end

-- data : profil en cours de modification (dans un DataService.update). Si la prochaine plante doit être Dorée
-- (récompense du pass), la mutation est ajoutée et le drapeau retiré dans ce même update.
local function newPlant(player: Player, plantId: string, now: number, data: { goldenPending: number }): (Economy.PlantState, boolean)
	local giant, replanted = rollGiant(player, plantId)
	local mutations = if giant then { "giant" } else {}
	if data.goldenPending > 0 then
		table.insert(mutations, Config.Season.GOLDEN_MUTATION)
		data.goldenPending -= 1
	end
	return {
		id = plantId,
		mutations = mutations,
		plantedAt = now,
		readyAt = now + maturityOf(plantId),
	}, replanted
end

-- Jardin plein : la plante du sac remplace la plus faible du jardin si elle rapporte strictement plus ;
-- la plus faible reprend sa place dans le sac (ses mutations sont perdues).
local function replacePlant(player: Player, bagIndex: number)
	local replaced: string? = nil
	DataService.update(player, function(data)
		local plantId = data.bag[bagIndex]
		if plantId == nil then
			return
		end
		local weakest = Planting.replacementIndex(data.garden, plantId)
		if weakest == nil then
			return
		end
		replaced = data.garden[weakest].id
		data.bag[bagIndex] = replaced :: string
		local plant, replanted = newPlant(player, plantId, os.time(), data)
		data.garden[weakest] = plant
		if not replanted then
			SeasonService.addPlantXp(player)
		end
		if RetentionService.isRareOrBetter(plantId) then
			RetentionService.track(player, "plantRare", 1)
		end
	end)
	if replaced then
		Remotes.Toast:FireClient(player, { kind = "replaced", plantId = replaced })
	else
		Remotes.Toast:FireClient(player, { kind = "error", reason = "garden_full" })
	end
end

local function onPlant(player: Player, bagIndex: any)
	local profile = DataService.get(player)
	if not profile then
		return
	end

	local ok, reason = Validate.canPlant(profile, bagIndex, Entitlements.slotBonus(player))
	if not ok then
		if reason == "garden_full" then
			-- canPlant a déjà validé l'index ; le nombre de plantes du serveur ne change pas.
			replacePlant(player, bagIndex)
		else
			Remotes.Toast:FireClient(player, { kind = "error", reason = reason })
		end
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
		local plant, replanted = newPlant(player, plantId, os.time(), data)
		table.insert(data.garden, plant)
		if not replanted then
			SeasonService.addPlantXp(player)
		end
		if RetentionService.isRareOrBetter(plantId) then
			RetentionService.track(player, "plantRare", 1)
		end
	end)
	if planted then
		AnalyticsService.logFunnel(player, 4)
	end
end

-- Vend la plante bagIndex du sac : Economy.sellValue pièces.
local function onSell(player: Player, bagIndex: any)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	if not Validate.index(bagIndex, #profile.bag) then
		Remotes.Toast:FireClient(player, { kind = "error", reason = "no_item" })
		return
	end
	local coins = 0
	local balance = 0
	DataService.update(player, function(data)
		local plantId = table.remove(data.bag, bagIndex)
		if plantId == nil then
			return
		end
		coins = Economy.sellValue(plantId, Rebirth.incomeMult(data.rebirths))
		data.coins += coins
		balance = data.coins
	end)
	if coins > 0 then
		AnalyticsService.logEconomy(player, "Source", coins, balance, AnalyticsService.Transaction.Gameplay, "Sell")
		Remotes.Toast:FireClient(player, { kind = "sold", coins = coins })
	end
end

-- Retire la plante gardenIndex du jardin : retour au sac s'il reste de la place (mutations perdues),
-- sinon vendue à Economy.uprootValue (mutations comprises).
local function onUproot(player: Player, gardenIndex: any)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	if not Validate.index(gardenIndex, #profile.garden) then
		Remotes.Toast:FireClient(player, { kind = "error", reason = "no_item" })
		return
	end
	local toBag: string? = nil
	local coins = 0
	local balance = 0
	DataService.update(player, function(data)
		local plant = table.remove(data.garden, gardenIndex)
		if plant == nil then
			return
		end
		if #data.bag < Validate.BAG_MAX then
			table.insert(data.bag, plant.id)
			toBag = plant.id
			local counts = noRoll[player] or {}
			counts[plant.id] = (counts[plant.id] or 0) + 1
			noRoll[player] = counts
		else
			coins = Economy.uprootValue(plant, Rebirth.incomeMult(data.rebirths))
			data.coins += coins
			balance = data.coins
		end
	end)
	if toBag then
		Remotes.Toast:FireClient(player, { kind = "uprooted", plantId = toBag })
	elseif coins > 0 then
		AnalyticsService.logEconomy(player, "Source", coins, balance, AnalyticsService.Transaction.Gameplay, "Sell")
		Remotes.Toast:FireClient(player, { kind = "sold", coins = coins })
	end
end

local function creditPlayer(player: Player, elapsed: number, now: number, clock: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	local income = Economy.incomePerSecond(data.garden, now, Entitlements.incomeBoosts(player, data.coinsBoostUntil, now, data.rebirths))
		* elapsed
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
	Remotes.Sell.OnServerEvent:Connect(onSell)
	Remotes.Uproot.OnServerEvent:Connect(onUproot)
	Players.PlayerRemoving:Connect(function(player)
		pendingIncome[player] = nil
		lastPush[player] = nil
		noRoll[player] = nil
	end)

	task.spawn(function()
		while true do
			local elapsed = task.wait(INCOME_TICK)
			creditIncome(elapsed)
		end
	end)
end

return GardenService
