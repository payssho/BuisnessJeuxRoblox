--!strict
-- Renaissance : remet à zéro la progression contre un bonus permanent (Logic/Rebirth).
-- Le coût est re-vérifié dans le même DataService.update que la remise à zéro : un double clic ne renaît qu'une fois.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rebirth = require(Shared.Logic.Rebirth)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local SeasonService = require(script.Parent.SeasonService)

local RebirthService = {}

local lastRebirth: { [Player]: number } = {}

local function onRebirth(player: Player)
	local now = os.clock()
	local last = lastRebirth[player]
	if last ~= nil and now - last < Rebirth.COOLDOWN then
		return
	end
	if not DataService.get(player) then
		return
	end
	local newCount = 0
	local applied = DataService.update(player, function(data)
		-- Pas de yield entre la vérification et la remise à zéro.
		if not Rebirth.canRebirth(data.coins, data.rebirths) then
			return
		end
		Rebirth.apply(data)
		SeasonService.addXp(player, Rebirth.SEASON_XP)
		newCount = data.rebirths
	end)
	if not applied then
		return
	end
	if newCount == 0 then
		Remotes.Toast:FireClient(player, { kind = "error", reason = "rebirth_not_ready" })
		return
	end
	lastRebirth[player] = now -- seulement après une renaissance réussie
	Remotes.Toast:FireClient(player, { kind = "rebirth", n = newCount })
end

local started = false

function RebirthService.start()
	if started then
		return
	end
	started = true

	Remotes.Rebirth.OnServerEvent:Connect(onRebirth)
	Players.PlayerRemoving:Connect(function(player)
		lastRebirth[player] = nil
	end)
end

return RebirthService
