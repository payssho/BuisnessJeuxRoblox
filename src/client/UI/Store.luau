--!strict
-- Dernier état reçu du serveur (Remotes.State) et abonnements de l'interface.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

export type PlantState = { id: string, mutations: { string }, plantedAt: number, readyAt: number }
export type State = {
	coins: number,
	strengthLevel: number,
	slots: number,
	bag: { string },
	garden: { PlantState },
	maxDistance: number,
	incomePerSecond: number,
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
		current = payload :: State
		for _, fn in listeners do
			task.spawn(fn, payload)
		end
	end)
end

return Store
