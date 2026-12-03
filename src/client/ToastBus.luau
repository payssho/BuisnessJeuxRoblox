--!strict
-- Distributeur unique de Remotes.Toast côté client.
-- Un RemoteEvent ne livre ses messages mis en file (arrivés avant tout abonnement) qu'au PREMIER
-- gestionnaire branché : ToastBus se branche donc seul, en tout premier dans init.client.luau, puis
-- redistribue à chaque abonné. Les derniers messages « welcomeBack » et « daily » sont gardés et
-- rejoués à un abonné arrivé après coup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local ToastBus = {}

local REPLAY_KINDS = { welcomeBack = true, daily = true }

type Listener = (payload: { [string]: any }) -> ()

local listeners: { [string]: { Listener } } = {}
local lastByKind: { [string]: { [string]: any } } = {}
local started = false

local function dispatch(kind: string, payload: { [string]: any })
	for _, key in { kind, "*" } do
		local list = listeners[key]
		if list then
			for _, fn in list do
				task.spawn(fn, payload)
			end
		end
	end
end

-- kind : valeur de payload.kind ("error", "landed", "daily"…) ou "*" pour tout recevoir.
function ToastBus.subscribe(kind: string, fn: Listener)
	local list = listeners[kind]
	if list == nil then
		list = {}
		listeners[kind] = list
	end
	table.insert(list, fn)
	-- Rejeu pour un abonné tardif.
	if kind == "*" then
		for _, payload in lastByKind do
			task.spawn(fn, payload)
		end
	else
		local last = lastByKind[kind]
		if last then
			task.spawn(fn, last)
		end
	end
end

function ToastBus.start()
	if started then
		return
	end
	started = true
	Remotes.Toast.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" or type(payload.kind) ~= "string" then
			return
		end
		if REPLAY_KINDS[payload.kind] then
			lastByKind[payload.kind] = payload
		end
		dispatch(payload.kind, payload)
	end)
end

return ToastBus
