--!strict
-- Lancer de graine : valide la charge et le délai, calcule la distance, tire la plante et l'ajoute au sac.
-- Le remote Harvest n'est pas branché : la récolte est purement visuelle côté client, la plante est ajoutée au sac dès le lancer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Throw = require(Shared.Logic.Throw)
local Wheel = require(Shared.Logic.Wheel)
local Rebirth = require(Shared.Logic.Rebirth)
local Economy = require(Shared.Logic.Economy)
local Validate = require(Shared.Logic.Validate)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Entitlements = require(script.Parent.Entitlements)
local RetentionService = require(script.Parent.RetentionService)
local SeasonService = require(script.Parent.SeasonService)
local Config = require(Shared.Logic.Config)
local AnalyticsService = require(script.Parent.AnalyticsService)

local ThrowService = {}

local lastThrow: { [Player]: number } = {}
local rng = Random.new()

local function nextNumber(): number
	return rng:NextNumber()
end

-- Lancer complet (charge déjà validée) : tire la plante, l'ajoute au sac, envoie le Toast "landed".
-- Partagé par le remote Throw et le lancer auto (ShopService). Renvoie false + raison si refusé
-- ("no_profile", "bag_full") ; le Toast d'erreur est laissé à l'appelant.
-- opts.auto : lancer automatique, signalé au client (auto = true) pour qu'il ne prenne pas la caméra.
function ThrowService.performThrow(player: Player, charge: number, opts: { auto: boolean? }?): (boolean, string?)
	local profile = DataService.get(player)
	if not profile then
		return false, "no_profile"
	end

	local ok, reason = Validate.canHarvest(profile)
	if not ok then
		return false, reason
	end

	local boosts = Entitlements.get(player)
	local strength = Throw.strengthAt(profile.strengthLevel)
	if boosts.strength2x then
		strength *= 2
	end
	strength *= Rebirth.strengthMult(profile.rebirths)
	local distance = Throw.distance(strength, charge)

	local luck = Economy.luck({
		vip = boosts.vip,
		superLuck = boosts.superLuck,
		luckBoostUntil = profile.luckBoostUntil,
		paidLuckUntil = profile.paidLuckUntil,
	}, os.time(), Entitlements.paidRandomRestricted(player))
	local plantId = Throw.rollPlant(distance, luck, nextNumber)

	local newBiome: string? = nil
	DataService.update(player, function(data)
		table.insert(data.bag, plantId)
		data.stats.throws += 1
		data.stats.harvests += 1 -- la plante va au sac dès le lancer : c'est aussi la récolte
		data.maxDistance = math.max(data.maxDistance, distance)
		RetentionService.track(player, "throw", 1)
		RetentionService.track(player, "harvest", 1)
		SeasonService.addXp(player, Config.Season.XP_THROW)
		-- Nouveau biome atteint pour la première fois : un tour de roue offert par biome (le plus lointain est annoncé).
		local fresh = Wheel.newBiomes(data.wheel.biomesSeen, data.maxDistance)
		if #fresh > 0 then
			Wheel.markSeen(data.wheel, fresh)
			data.wheel.bonusSpins += #fresh
			newBiome = fresh[#fresh]
		end
	end)

	-- La plante va au sac dès le lancer : premier lancer et première récolte arrivent ensemble.
	AnalyticsService.logFunnel(player, 2)
	AnalyticsService.logFunnel(player, 3)

	local auto = opts ~= nil and opts.auto == true
	Remotes.Toast:FireClient(player, { kind = "landed", distance = distance, plantId = plantId, auto = auto })
	if newBiome ~= nil then
		Remotes.Toast:FireClient(player, { kind = "new_biome", biome = newBiome })
	end
	return true, nil
end

local function onThrow(player: Player, rawCharge: any)
	local charge = Validate.charge(rawCharge)
	if charge == nil then
		return
	end

	local now = os.clock()
	local last = lastThrow[player]
	if last ~= nil and not Validate.cooldown(last, now) then
		return
	end
	if not DataService.get(player) then
		return
	end
	lastThrow[player] = now

	local ok, reason = ThrowService.performThrow(player, charge)
	if not ok and reason ~= "no_profile" then
		Remotes.Toast:FireClient(player, { kind = "error", reason = reason })
	end
end

local started = false

function ThrowService.start()
	if started then
		return
	end
	started = true

	Remotes.Throw.OnServerEvent:Connect(onThrow)
	Players.PlayerRemoving:Connect(function(player)
		lastThrow[player] = nil
	end)
end

return ThrowService
