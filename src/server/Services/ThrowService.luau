--!strict
-- Lancer de graine : valide la charge et le délai, calcule la distance, tire la plante et l'ajoute au sac.
-- Le remote Harvest n'est pas branché : la récolte est purement visuelle côté client, la plante est ajoutée au sac dès le lancer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Throw = require(Shared.Logic.Throw)
local Economy = require(Shared.Logic.Economy)
local Validate = require(Shared.Logic.Validate)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Entitlements = require(script.Parent.Entitlements)
local RetentionService = require(script.Parent.RetentionService)

local ThrowService = {}

local lastThrow: { [Player]: number } = {}
local rng = Random.new()

local function nextNumber(): number
	return rng:NextNumber()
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

	local profile = DataService.get(player)
	if not profile then
		return
	end
	lastThrow[player] = now

	local ok, reason = Validate.canHarvest(profile)
	if not ok then
		Remotes.Toast:FireClient(player, { kind = "error", reason = reason })
		return
	end

	local boosts = Entitlements.get(player)
	local strength = Throw.strengthAt(profile.strengthLevel)
	if boosts.strength2x then
		strength *= 2
	end
	local distance = Throw.distance(strength, charge)

	local luck = Economy.luck({
		vip = boosts.vip,
		superLuck = boosts.superLuck,
		luckBoostUntil = profile.luckBoostUntil,
	}, os.time())
	local plantId = Throw.rollPlant(distance, luck, nextNumber)

	DataService.update(player, function(data)
		table.insert(data.bag, plantId)
		data.stats.throws += 1
		data.stats.harvests += 1 -- la plante va au sac dès le lancer : c'est aussi la récolte
		data.maxDistance = math.max(data.maxDistance, distance)
		RetentionService.track(player, "throw", 1)
		RetentionService.track(player, "harvest", 1)
	end)

	Remotes.Toast:FireClient(player, { kind = "landed", distance = distance, plantId = plantId })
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
