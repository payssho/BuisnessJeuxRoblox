--!strict
-- Construit la carte en Parts au démarrage du serveur, dans Workspace.World (idempotent) :
-- place centrale + spawn, couloir de lancer vers +Z avec les 3 premiers biomes (0 à 560 m),
-- arches de biome, bornes de distance, décor low-poly, 6 parcelles de 24 emplacements,
-- portails-vitrines des biomes lointains.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)
local World = require(Shared.Logic.World)

local WorldBuilder = {}

local SEED = 20261203
local GROUND_HALF_WIDTH = 150
local LANE_HALF_WIDTH = 20
local HUB_DEPTH = 125 -- la place s'étend de Z = -HUB_DEPTH à 0
local HUB_HALF_WIDTH = 80
local SPAWN_POSITION = Vector3.new(0, 0.5, -4)
local DECOR_MIN_X = 27 -- le décor reste hors du couloir de lancer

WorldBuilder.SPAWN_POSITION = SPAWN_POSITION

local biomeById: { [string]: Config.Biome } = {}
for _, biome in Config.Biomes do
	biomeById[biome.id] = biome
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function shade(color: Color3, factor: number): Color3
	if factor >= 1 then
		return color:Lerp(Color3.new(1, 1, 1), factor - 1)
	end
	return color:Lerp(Color3.new(0, 0, 0), 1 - factor)
end

type PartProps = {
	name: string?,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	transparency: number?,
	solid: boolean?, -- false : ni collision ni requêtes (raycast des graines)
}

local function makePart(parent: Instance, props: PartProps): Part
	local part = Instance.new("Part")
	part.Name = props.name or "Part"
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.shape then
		part.Shape = props.shape
	end
	part.Size = props.size
	part.CFrame = props.cframe
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.Transparency = props.transparency or 0
	if props.solid == false then
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
	part.Parent = parent
	return part
end

-- Texte sur la face avant (LookVector) d'une Part.
local function addSurfaceText(part: BasePart, text: string, textColor: Color3, name: string?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = name or "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	gui.MaxDistance = 2000
	gui.Parent = part

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = textColor
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = gui

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.PaddingTop = UDim.new(0.08, 0)
	padding.PaddingBottom = UDim.new(0.08, 0)
	padding.Parent = label
	return label
end

-- Panneau tourné vers `facing` (direction horizontale).
local function makeSign(
	parent: Instance,
	position: Vector3,
	facing: Vector3,
	size: Vector3,
	text: string,
	background: Color3,
	solid: boolean?
): Part
	local board = makePart(parent, {
		name = "Sign",
		size = size,
		cframe = CFrame.lookAt(position, position + facing),
		color = background,
		solid = solid,
	})
	addSurfaceText(board, text, Color3.new(1, 1, 1))
	return board
end

local function cylinderUp(position: Vector3, height: number, diameter: number): (Vector3, CFrame)
	-- L'axe d'un cylindre est X : on le couche sur Y.
	return Vector3.new(height, diameter, diameter), CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
end

------------------------------------------------------------------ décor

local function tree(parent: Instance, base: Vector3, rng: Random, canopyColor: Color3, fruit: Color3?)
	local height = rng:NextNumber(5, 8)
	local size, cf = cylinderUp(base + Vector3.new(0, height / 2, 0), height, rng:NextNumber(1, 1.5))
	makePart(parent, {
		name = "Trunk",
		size = size,
		cframe = cf,
		color = Color3.fromRGB(110, 75, 45),
		material = Enum.Material.Wood,
		shape = Enum.PartType.Cylinder,
	})
	local d = rng:NextNumber(6, 9)
	makePart(parent, {
		name = "Canopy",
		size = Vector3.new(d, d, d),
		cframe = CFrame.new(base + Vector3.new(0, height + d * 0.3, 0)),
		color = shade(canopyColor, rng:NextNumber(0.85, 1.1)),
		material = Enum.Material.Grass,
		shape = Enum.PartType.Ball,
	})
	if fruit then
		makePart(parent, {
			name = "Fruit",
			size = Vector3.new(1.2, 1.2, 1.2),
			cframe = CFrame.new(base + Vector3.new(d * 0.42, height + d * 0.15, 0)),
			color = fruit,
			shape = Enum.PartType.Ball,
			solid = false,
		})
	end
end

local function rock(parent: Instance, base: Vector3, rng: Random, color: Color3)
	local s = rng:NextNumber(2, 5)
	makePart(parent, {
		name = "Rock",
		size = Vector3.new(s * rng:NextNumber(1, 1.6), s * 0.7, s),
		cframe = CFrame.new(base + Vector3.new(0, s * 0.25, 0))
			* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi), rng:NextNumber(-0.3, 0.3)),
		color = shade(color, rng:NextNumber(0.85, 1.1)),
		material = Enum.Material.Slate,
	})
end

local function cactus(parent: Instance, base: Vector3, rng: Random)
	local green = Color3.fromRGB(70, 140, 70)
	local h = rng:NextNumber(5, 9)
	makePart(parent, {
		name = "Cactus",
		size = Vector3.new(1.6, h, 1.6),
		cframe = CFrame.new(base + Vector3.new(0, h / 2, 0)),
		color = green,
		material = Enum.Material.Grass,
	})
	for _, side in { -1, 1 } do
		if rng:NextNumber() < 0.75 then
			local armH = rng:NextNumber(2, 3.5)
			makePart(parent, {
				name = "Arm",
				size = Vector3.new(1.1, armH, 1.1),
				cframe = CFrame.new(base + Vector3.new(side * 1.6, h * rng:NextNumber(0.45, 0.7) + armH / 2, 0)),
				color = green,
				material = Enum.Material.Grass,
			})
		end
	end
end

-- Position aléatoire hors couloir dans une bande de Z.
local function sidePosition(rng: Random, zFrom: number, zTo: number): Vector3
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	return Vector3.new(side * rng:NextNumber(DECOR_MIN_X, GROUND_HALF_WIDTH - 5), 0, rng:NextNumber(zFrom + 3, zTo - 3))
end

local function decoratePrairie(parent: Instance, rng: Random, zFrom: number, zTo: number)
	local flowerColors = {
		Color3.fromRGB(255, 240, 90),
		Color3.fromRGB(255, 120, 150),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(170, 120, 255),
	}
	for _ = 1, 24 do
		local p = sidePosition(rng, zFrom, zTo)
		local d = rng:NextNumber(2.5, 4.5)
		makePart(parent, {
			name = "Bush",
			size = Vector3.new(d, d * 0.8, d),
			cframe = CFrame.new(p + Vector3.new(0, d * 0.25, 0)),
			color = shade(Color3.fromRGB(80, 150, 60), rng:NextNumber(0.85, 1.1)),
			material = Enum.Material.Grass,
			shape = Enum.PartType.Ball,
		})
	end
	for _ = 1, 40 do
		local p = sidePosition(rng, zFrom, zTo)
		makePart(parent, {
			name = "Flower",
			size = Vector3.new(1, 1, 1),
			cframe = CFrame.new(p + Vector3.new(0, 0.4, 0)),
			color = flowerColors[rng:NextInteger(1, #flowerColors)],
			shape = Enum.PartType.Ball,
			solid = false,
		})
	end
	for _ = 1, 6 do
		tree(parent, sidePosition(rng, zFrom, zTo), rng, Color3.fromRGB(85, 160, 65), nil)
	end
	for _ = 1, 8 do
		rock(parent, sidePosition(rng, zFrom, zTo), rng, Color3.fromRGB(140, 140, 135))
	end
end

local function decorateVerger(parent: Instance, rng: Random, zFrom: number, zTo: number)
	local fruits = { Color3.fromRGB(220, 50, 45), Color3.fromRGB(255, 170, 40), Color3.fromRGB(240, 220, 70) }
	-- Rangées de vergers régulières, légèrement décalées.
	for z = zFrom + 15, zTo - 10, 25 do
		for _, x in { 35, 62, 90, 120 } do
			for _, side in { -1, 1 } do
				local jitter = Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2))
				local fruit = if rng:NextNumber() < 0.5 then fruits[rng:NextInteger(1, #fruits)] else nil
				tree(parent, Vector3.new(side * x, 0, z) + jitter, rng, Color3.fromRGB(60, 135, 55), fruit)
			end
		end
	end
	for _ = 1, 10 do
		rock(parent, sidePosition(rng, zFrom, zTo), rng, Color3.fromRGB(130, 125, 115))
	end
end

local function decorateDesert(parent: Instance, rng: Random, zFrom: number, zTo: number)
	for _ = 1, 12 do
		cactus(parent, sidePosition(rng, zFrom, zTo), rng)
	end
	for _ = 1, 6 do
		rock(parent, sidePosition(rng, zFrom, zTo), rng, Color3.fromRGB(200, 150, 100))
	end
	-- Dunes à l'horizon.
	local sand = rgb(World.BiomeColors.desert)
	for i = 1, 5 do
		local d = rng:NextNumber(40, 70)
		makePart(parent, {
			name = "Dune",
			size = Vector3.new(d * 1.8, d, d),
			cframe = CFrame.new((i - 3) * 60 + rng:NextNumber(-10, 10), -d * 0.3, zTo + d * 0.35),
			color = shade(sand, rng:NextNumber(0.9, 1.05)),
			material = Enum.Material.Sand,
			shape = Enum.PartType.Ball,
		})
	end
end

local DECORATORS: { [string]: (Instance, Random, number, number) -> () } = {
	prairie = decoratePrairie,
	verger = decorateVerger,
	desert = decorateDesert,
}

------------------------------------------------------------------ couloir et biomes

local function buildBiomeStrip(parent: Instance, strip: { id: string, from: number, to: number }, rng: Random)
	local biome = biomeById[strip.id]
	local folder = Instance.new("Folder")
	folder.Name = biome.name
	folder.Parent = parent

	local color = rgb(World.BiomeColors[strip.id])
	local material = if strip.id == "desert" then Enum.Material.Sand else Enum.Material.Grass
	local length = strip.to - strip.from
	local zMid = (strip.from + strip.to) / 2
	local sideWidth = GROUND_HALF_WIDTH - LANE_HALF_WIDTH

	makePart(folder, {
		name = "Lane",
		size = Vector3.new(LANE_HALF_WIDTH * 2, 2, length),
		cframe = CFrame.new(0, -1, zMid),
		color = shade(color, 1.12),
		material = material,
	})
	for _, side in { -1, 1 } do
		makePart(folder, {
			name = "Ground",
			size = Vector3.new(sideWidth, 2, length),
			cframe = CFrame.new(side * (LANE_HALF_WIDTH + sideWidth / 2), -1, zMid),
			color = color,
			material = material,
		})
	end

	-- Arche d'entrée du biome, panneau tourné vers le spawn.
	local archZ = strip.from + 10 -- un peu en retrait pour être visible depuis le spawn
	local pillarColor = shade(color, 0.6)
	for _, side in { -1, 1 } do
		makePart(folder, {
			name = "Pillar",
			size = Vector3.new(3, 26, 3),
			cframe = CFrame.new(side * 33, 13, archZ),
			color = pillarColor,
			material = Enum.Material.Wood,
		})
		makePart(folder, {
			name = "PillarLight",
			size = Vector3.new(3.4, 1, 3.4),
			cframe = CFrame.new(side * 33, 26.5, archZ),
			color = shade(color, 1.4),
			material = Enum.Material.Neon,
		})
	end
	makeSign(
		folder,
		Vector3.new(0, 24, archZ),
		Vector3.new(0, 0, -1),
		Vector3.new(64, 9, 1),
		World.signText(biome),
		shade(color, 0.45),
		false
	)

	local decorate = DECORATORS[strip.id]
	if decorate then
		local decor = Instance.new("Folder")
		decor.Name = "Decor"
		decor.Parent = folder
		decorate(decor, rng, strip.from, strip.to)
	end
end

local function buildLane(parent: Instance, rng: Random)
	local lane = Instance.new("Folder")
	lane.Name = "ThrowLane"
	lane.Parent = parent

	local lastZ = World.BUILT_BIOMES[#World.BUILT_BIOMES].to
	for _, strip in World.BUILT_BIOMES do
		buildBiomeStrip(lane, strip, rng)
	end

	-- Liserés lumineux des bords du couloir.
	for _, side in { -1, 1 } do
		makePart(lane, {
			name = "Edge",
			size = Vector3.new(0.5, 0.2, lastZ),
			cframe = CFrame.new(side * LANE_HALF_WIDTH, 0.1, lastZ / 2),
			color = Color3.fromRGB(255, 250, 220),
			material = Enum.Material.Neon,
			solid = false,
		})
	end

	-- Bornes de distance tous les 50 m (les arches marquent déjà 100 et 500).
	local markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = lane
	for z = 50, lastZ - 10, 50 do
		if z == 100 or z == 500 then
			continue
		end
		for _, side in { -1, 1 } do
			local x = side * (LANE_HALF_WIDTH + 3)
			makePart(markers, {
				name = "Post",
				size = Vector3.new(0.8, 4, 0.8),
				cframe = CFrame.new(x, 2, z),
				color = Color3.fromRGB(245, 245, 235),
				material = Enum.Material.Wood,
			})
			makeSign(
				markers,
				Vector3.new(x, 5, z),
				Vector3.new(0, 0, -1),
				Vector3.new(6, 2.4, 0.4),
				World.distanceLabel(z),
				Color3.fromRGB(40, 60, 40),
				false
			)
		end
	end
end

------------------------------------------------------------------ place centrale

local function buildHub(parent: Instance, rng: Random)
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = parent

	makePart(hub, {
		name = "Plaza",
		size = Vector3.new(HUB_HALF_WIDTH * 2, 2, HUB_DEPTH),
		cframe = CFrame.new(0, -1, -HUB_DEPTH / 2),
		color = Color3.fromRGB(205, 198, 180),
		material = Enum.Material.Cobblestone,
	})
	-- Allée centrale vers le couloir.
	makePart(hub, {
		name = "Path",
		size = Vector3.new(16, 0.2, HUB_DEPTH - 20),
		cframe = CFrame.new(0, 0.1, -(HUB_DEPTH - 20) / 2),
		color = Color3.fromRGB(225, 215, 190),
		material = Enum.Material.Concrete,
	})

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(8, 1, 8)
	-- Le personnage apparaît face au LookVector du spawn : on le tourne vers +Z (le couloir).
	spawn.CFrame = CFrame.new(SPAWN_POSITION) * CFrame.Angles(0, math.pi, 0)
	spawn.Color = Color3.fromRGB(255, 215, 90)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = hub

	-- Lampadaires aux coins de l'allée.
	for _, x in { -8.5, 8.5 } do
		for _, z in { -28, -56, -90 } do
			makePart(hub, {
				name = "LampPost",
				size = Vector3.new(0.8, 9, 0.8),
				cframe = CFrame.new(x, 4.5, z),
				color = Color3.fromRGB(60, 60, 65),
				material = Enum.Material.Metal,
			})
			makePart(hub, {
				name = "Lamp",
				size = Vector3.new(1.8, 1.8, 1.8),
				cframe = CFrame.new(x, 9.5, z),
				color = Color3.fromRGB(255, 230, 160),
				material = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				solid = false,
			})
		end
	end

	-- Quelques arbres sur les bords de la place.
	for _, x in { -72, 72 } do
		for z = -110, -10, 25 do
			tree(hub, Vector3.new(x + rng:NextNumber(-2, 2), 0, z), rng, Color3.fromRGB(85, 160, 65), nil)
		end
	end
end

------------------------------------------------------------------ parcelles

local function buildPlot(parent: Instance, index: number): Model
	local center = World.plotCenter(index)
	local side = if center.x < 0 then -1 else 1
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model:SetAttribute("PlotIndex", index)

	local base = makePart(model, {
		name = "Base",
		size = Vector3.new(World.PLOT_SIZE_X, 1, World.PLOT_SIZE_Z),
		cframe = CFrame.new(center.x, 0.5, center.z),
		color = Color3.fromRGB(120, 85, 55),
		material = Enum.Material.Ground,
	})
	model.PrimaryPart = base

	-- Bordure en bois.
	local hx, hz = World.PLOT_SIZE_X / 2, World.PLOT_SIZE_Z / 2
	local wood = Color3.fromRGB(150, 105, 65)
	for _, s in { -1, 1 } do
		makePart(model, {
			name = "Border",
			size = Vector3.new(World.PLOT_SIZE_X + 1, 1.6, 1),
			cframe = CFrame.new(center.x, 0.8, center.z + s * hz),
			color = wood,
			material = Enum.Material.WoodPlanks,
		})
		makePart(model, {
			name = "Border",
			size = Vector3.new(1, 1.6, World.PLOT_SIZE_Z - 1),
			cframe = CFrame.new(center.x + s * hx, 0.8, center.z),
			color = wood,
			material = Enum.Material.WoodPlanks,
		})
	end

	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = model
	for slot = 1, Config.MAX_TOTAL_SLOTS do
		local o = World.padOffset(slot)
		local pad = makePart(pads, {
			name = "Pad" .. slot,
			size = Vector3.new(World.PAD_SIZE, 0.4, World.PAD_SIZE),
			cframe = CFrame.new(center.x + o.x, 1.2, center.z + o.z),
			color = Color3.fromRGB(85, 58, 38),
			material = Enum.Material.Ground,
		})
		pad:SetAttribute("Slot", slot)
	end

	local plants = Instance.new("Folder")
	plants.Name = "Plants"
	plants.Parent = model

	-- Panneau du propriétaire, côté allée centrale, tourné vers elle.
	local signX = center.x - side * (hx + 1.5)
	local facing = Vector3.new(-side, 0, 0)
	makePart(model, {
		name = "SignPost",
		size = Vector3.new(0.8, 6, 0.8),
		cframe = CFrame.new(signX, 3, center.z),
		color = wood,
		material = Enum.Material.Wood,
	})
	local sign = makeSign(
		model,
		Vector3.new(signX, 6.5, center.z),
		facing,
		Vector3.new(11, 3, 0.5),
		World.ownerSignText(nil),
		Color3.fromRGB(70, 50, 35)
	)
	sign.Name = "OwnerSign"

	local anchor = makePart(model, {
		name = "CoinAnchor",
		size = Vector3.new(1, 1, 1),
		cframe = CFrame.new(signX, 9.5, center.z),
		color = Color3.new(1, 1, 1),
		transparency = 1,
		solid = false,
	})
	anchor.CastShadow = false

	model.Parent = parent
	return model
end

------------------------------------------------------------------ portails-vitrines

local function buildShowcases(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Showcases"
	folder.Parent = parent

	local list = World.showcaseBiomes()
	local z = -HUB_DEPTH + 14
	local spacing = 24
	for i, biome in list do
		local x = (i - (#list + 1) / 2) * spacing
		local color = rgb(World.BiomeColors[biome.id])
		local frame = shade(color, 0.55)
		local portal = Instance.new("Model")
		portal.Name = "Portal_" .. biome.id
		for _, s in { -1, 1 } do
			makePart(portal, {
				name = "Pillar",
				size = Vector3.new(2, 18, 2),
				cframe = CFrame.new(x + s * 8, 9, z),
				color = frame,
				material = Enum.Material.Slate,
			})
		end
		makePart(portal, {
			name = "Lintel",
			size = Vector3.new(18, 2, 2.4),
			cframe = CFrame.new(x, 19, z),
			color = frame,
			material = Enum.Material.Slate,
		})
		local veil = makePart(portal, {
			name = "Veil",
			size = Vector3.new(14, 17, 0.3),
			cframe = CFrame.lookAt(Vector3.new(x, 9, z), Vector3.new(x, 9, z + 1)),
			color = color,
			material = Enum.Material.Neon,
			transparency = 0.35,
			solid = false,
		})
		addSurfaceText(veil, `Lancer à\n{World.distanceLabel(biome.minDistance)}`, Color3.new(1, 1, 1))
		makeSign(
			portal,
			Vector3.new(x, 22.5, z),
			Vector3.new(0, 0, 1),
			Vector3.new(18, 4.5, 0.6),
			biome.name,
			shade(color, 0.4)
		)
		portal:SetAttribute("Biome", biome.id)
		portal:SetAttribute("MinDistance", biome.minDistance)
		portal.Parent = folder
	end

	makeSign(
		folder,
		Vector3.new(0, 30, z),
		Vector3.new(0, 0, 1),
		Vector3.new(50, 5, 0.6),
		"Biomes lointains : lance plus loin !",
		Color3.fromRGB(45, 45, 70),
		false
	)
end

------------------------------------------------------------------ API

-- Supprime la plaque et le spawn par défaut du gabarit Baseplate (sinon deux spawns, sol superposé).
local function removeTemplateDefaults()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local existing = Workspace:FindFirstChild(name)
		if existing and existing:IsA("BasePart") then
			warn(`[WorldBuilder] {name} du gabarit retiré (la carte est générée par WorldBuilder)`)
			existing:Destroy()
		end
	end
end

function WorldBuilder.build(): Folder
	local old = Workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	removeTemplateDefaults()

	local rng = Random.new(SEED)
	local world = Instance.new("Folder")
	world.Name = "World"

	buildHub(world, rng)
	buildLane(world, rng)

	local plots = Instance.new("Folder")
	plots.Name = "Plots"
	plots.Parent = world
	for i = 1, World.PLOT_COUNT do
		buildPlot(plots, i)
	end

	buildShowcases(world)

	world.Parent = Workspace

	local count = 0
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
		end
	end
	print(`[WorldBuilder] carte générée : {count} parts`)
	return world
end

-- Parcelles dans l'ordre de PlotIndex (après build).
function WorldBuilder.getPlots(): { Model }
	local out: { Model } = {}
	local world = Workspace:FindFirstChild("World")
	local folder = world and world:FindFirstChild("Plots")
	if not folder then
		return out
	end
	for _, child in folder:GetChildren() do
		if child:IsA("Model") then
			table.insert(out, child)
		end
	end
	table.sort(out, function(a, b)
		return (a:GetAttribute("PlotIndex") :: number) < (b:GetAttribute("PlotIndex") :: number)
	end)
	return out
end

return WorldBuilder
