--!strict
-- Animation des plantes (client uniquement) : balancement doux autour du pivot (±4°), tête qui « respire »
-- (±4 % de la taille de la tête, sans ScaleTo) et orbes qui tournent. Les plantes de parcelle sont construites par le serveur : le client
-- les déplace localement avec PivotTo, ce qui ne se réplique jamais. Seules les plantes à moins de
-- 120 studs de la caméra sont animées, à 30 Hz au plus. Les plantes hors de portée reprennent leur pose de base.
-- La pousse des Effects n'a pas le tag LGPlant (Effects le retire) : elle n'est donc jamais animée ici.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlantModels = require(Shared.Visuals.PlantModels)

local PlantAnimator = {}

local MAX_DISTANCE = 120
local STEP = 1 / 30
local SWAY_ANGLE = math.rad(4)
local BREATH = 0.04
local ORB_SPEED = 1.6
local WAIT_STEP = 0.25
local WAIT_TRIES = 40

type Orb = { part: BasePart, radius: number, phase: number }
type Entry = {
	model: Model,
	head: BasePart,
	base: CFrame, -- pivot d'origine, posé par le serveur
	headSize: Vector3, -- taille d'origine de la tête (la respiration ne touche que la tête)
	phase: number, -- décale chaque plante pour qu'elles ne bougent pas toutes en même temps
	orbs: { Orb },
	moved: boolean,
}

local entries: { [Model]: Entry } = {}
local started = false
local accumulator = 0

local function collectOrbs(model: Model): { Orb }
	local orbs: { Orb } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and string.sub(child.Name, 1, 3) == "Orb" then
			local radius = child:GetAttribute("OrbitR")
			local phase = child:GetAttribute("Phase")
			if type(radius) == "number" and type(phase) == "number" then
				table.insert(orbs, { part = child, radius = radius, phase = phase })
			end
		end
	end
	return orbs
end

-- Le tag arrive parfois avant les parts : on attend la tête (PrimaryPart) avant de mémoriser la pose de base.
local function register(model: Instance)
	if not model:IsA("Model") or entries[model] then
		return
	end
	task.spawn(function()
		local tries = 0
		while model.Parent and model.PrimaryPart == nil and tries < WAIT_TRIES do
			tries += 1
			task.wait(WAIT_STEP)
		end
		local head = model.PrimaryPart
		if not model.Parent or head == nil or entries[model] then
			return
		end
		entries[model] = {
			model = model,
			head = head,
			base = model:GetPivot(),
			headSize = head.Size,
			phase = math.random() * math.pi * 2,
			orbs = collectOrbs(model),
			moved = false,
		}
	end)
end

local function unregister(model: Instance)
	if model:IsA("Model") then
		entries[model] = nil
	end
end

local function restore(entry: Entry)
	entry.model:PivotTo(entry.base)
	entry.head.Size = entry.headSize
	entry.moved = false
end

local function animate(entry: Entry, t: number)
	local model = entry.model
	local p = entry.phase
	local swayZ = math.sin(t * 1.1 + p) * SWAY_ANGLE
	local swayX = math.sin(t * 0.8 + p * 1.7) * SWAY_ANGLE * 0.6
	local breath = 1 + math.sin(t * 2 + p) * BREATH

	model:PivotTo(entry.base * CFrame.Angles(swayX, 0, swayZ))
	entry.head.Size = entry.headSize * breath
	entry.moved = true

	-- Orbes : orbite autour de la tête (déjà bougée par le balancement), rayon suivant la respiration.
	local center = entry.head.Position
	for _, orb in entry.orbs do
		local angle = orb.phase + t * ORB_SPEED
		local r = orb.radius * breath
		orb.part.CFrame = CFrame.new(center + Vector3.new(math.cos(angle) * r, math.sin(t * 2 + orb.phase) * 0.15, math.sin(angle) * r))
	end
end

local function step()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local camPos = camera.CFrame.Position
	local t = os.clock()
	for model, entry in entries do
		if not model.Parent then
			entries[model] = nil
		elseif (entry.base.Position - camPos).Magnitude <= MAX_DISTANCE then
			animate(entry, t)
		elseif entry.moved then
			restore(entry)
		end
	end
end

function PlantAnimator.start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(PlantModels.TAG):Connect(register)
	CollectionService:GetInstanceRemovedSignal(PlantModels.TAG):Connect(unregister)
	for _, model in CollectionService:GetTagged(PlantModels.TAG) do
		register(model)
	end
	RunService.RenderStepped:Connect(function(dt: number)
		accumulator += dt
		if accumulator < STEP then
			return
		end
		accumulator %= STEP
		step()
	end)
end

return PlantAnimator
