--!strict
-- Dernier état reçu du serveur (Remotes.State) et abonnements de l'interface.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Logic.Config)

export type PlantState = { id: string, mutations: { string }, plantedAt: number, readyAt: number }
export type State = {
	coins: number,
	strengthLevel: number,
	slots: number,
	bag: { string },
	garden: { PlantState },
	maxDistance: number,
	incomePerSecond: number,
	rebirths: number, -- Renaissances faites (0 par défaut)
	slotBonus: number, -- cases du pass « +6 cases » (0 sans le pass)
	passes: { [string]: boolean }, -- passes possédés (dont seasonPass)
	season: { id: number, xp: number, free: { [string]: boolean }, premium: { [string]: boolean } }, -- saison en cours (réconciliée par le serveur)
	[string]: any,
}

local Store = {}

local current: State? = nil
local listeners: { (State) -> () } = {}
local started = false

function Store.get(): State?
	return current
end

-- fn est appelée à chaque nouvel état, et tout de suite si un état est déjà connu.
-- Cases utilisables : achetées + bonus du pass, plafonnées comme côté serveur.
function Store.totalSlots(state: State): number
	return math.min(state.slots + state.slotBonus, Config.MAX_TOTAL_SLOTS)
end

function Store.subscribe(fn: (State) -> ())
	table.insert(listeners, fn)
	if current then
		task.spawn(fn, current)
	end
end

local function isValid(payload: any): boolean
	return typeof(payload) == "table"
		and type(payload.coins) == "number"
		and type(payload.slots) == "number"
		and type(payload.strengthLevel) == "number"
		and type(payload.bag) == "table"
		and type(payload.garden) == "table"
end

function Store.start()
	if started then
		return
	end
	started = true
	Remotes.State.OnClientEvent:Connect(function(payload: any)
		if not isValid(payload) then
			return
		end
		if type(payload.incomePerSecond) ~= "number" then
			payload.incomePerSecond = 0
		end
		if type(payload.maxDistance) ~= "number" then
			payload.maxDistance = 0
		end
		if type(payload.slotBonus) ~= "number" then
			payload.slotBonus = 0
		end
		if type(payload.rebirths) ~= "number" then
			payload.rebirths = 0
		end
		if type(payload.wheelSpins) ~= "number" then
			payload.wheelSpins = 0
		end
		if type(payload.paidRandomRestricted) ~= "boolean" then
			payload.paidRandomRestricted = true -- prudence : le serveur l'envoie toujours
		end
		if typeof(payload.passes) ~= "table" then
			payload.passes = {}
		end
		if typeof(payload.season) ~= "table" or type(payload.season.xp) ~= "number" then
			payload.season = { id = 0, xp = 0, free = {}, premium = {} }
		end
		if typeof(payload.season.free) ~= "table" then
			payload.season.free = {}
		end
		if typeof(payload.season.premium) ~= "table" then
			payload.season.premium = {}
		end
		current = payload :: State
		for _, fn in listeners do
			task.spawn(fn, payload)
		end
	end)
end

return Store
