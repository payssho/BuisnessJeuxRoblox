--!strict
-- Remotes réseau : le serveur crée ReplicatedStorage.Remotes, le client attend chaque RemoteEvent.
-- Client → serveur : Throw, Harvest, Plant, Sell, Uproot, BuyStrength, BuySlot, ClaimDaily, ClaimQuest, ClaimSeason, SpinWheel, Rebirth, RedeemCode, ToggleAuto, StudioBuy (Studio seulement).
-- Serveur → client : State (instantané filtré du profil), Toast (message court).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"
local NAMES = {
	"Throw",
	"Harvest",
	"Plant",
	"Sell",
	"Uproot",
	"BuyStrength",
	"BuySlot",
	"ClaimDaily",
	"ClaimQuest",
	"ClaimSeason",
	"SpinWheel",
	"Rebirth",
	"RedeemCode",
	"ToggleAuto",
	"StudioBuy",
	"State",
	"Toast",
}

local Remotes: { [string]: RemoteEvent } = {}

if RunService:IsServer() then
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, name in NAMES do
		local remote = folder:FindFirstChild(name)
		if not (remote and remote:IsA("RemoteEvent")) then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		Remotes[name] = remote :: RemoteEvent
	end
else
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	for _, name in NAMES do
		Remotes[name] = folder:WaitForChild(name) :: RemoteEvent
	end
end

return Remotes
