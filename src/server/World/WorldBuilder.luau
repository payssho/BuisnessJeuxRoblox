--!strict
-- Construit la carte en Parts au démarrage du serveur, dans Workspace.World (idempotent) :
-- place centrale + spawn, couloir de lancer vers +Z avec les 8 biomes (bandes de World.BUILT_BIOMES,
-- 1 220 studs), arches de biome, panneaux de distance réels, décor procédural par biome,
-- 6 parcelles de 30 emplacements. Budget : moins de 1 500 parts au total.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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
local DECOR_EDGE = LANE_HALF_WIDTH + 1 -- bord intérieur minimal de tout objet de décor (|x| - demi-étendue)
local MARKER_CLEAR = 28 -- bord intérieur des grosses formes (dunes, mares) : à l'écart des panneaux de distance (x = ±23)
-- Distances réelles (m) des panneaux le long du couloir.
local MARKER_DISTANCES = { 50, 200, 300, 400, 1000, 5000, 20000, 100000, 500000, 2000000, 5000000 }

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
	local size = props.size
	local flattened = props.shape == Enum.PartType.Ball
		and (math.abs(size.X - size.Y) > 0.001 or math.abs(size.X - size.Z) > 0.001)
	if props.shape and not flattened then
		part.Shape = props.shape
	end
	part.Size = size
	part.CFrame = props.cframe
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.Transparency = props.transparency or 0
	if props.solid == false then
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
	end
	if flattened then
		-- Roblox force les Ball à une taille uniforme : un bloc + SpecialMesh sphère honore la Size (sphère aplatie).
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Parent = parent
	return part
end

-- Demi-étendue en X d'un rectangle w × l tourné de angle (rad) autour de Y.
local function yawHalfX(w: number, l: number, angle: number): number
	return (math.abs(math.cos(angle)) * w + math.abs(math.sin(angle)) * l) / 2
end

-- Écarte x du couloir : garde le côté, impose |x| - half >= edge.
local function outsideX(x: number, half: number, edge: number?): number
	local side = if x < 0 then -1 else 1
	return side * math.max(math.abs(x), half + (edge or DECOR_EDGE))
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

local function rock(parent: Instance, base: Vector3, rng: Random, color: Color3, material: Enum.Material?, scale: number?)
	local s = rng:NextNumber(2, 5) * (scale or 1)
	makePart(parent, {
		name = "Rock",
		size = Vector3.new(s * rng:NextNumber(1, 1.6), s * 0.7, s),
		cframe = CFrame.new(base + Vector3.new(0, s * 0.25, 0))
			* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi), rng:NextNumber(-0.3, 0.3)),
		color = shade(color, rng:NextNumber(0.85, 1.1)),
		material = material or Enum.Material.Slate,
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

-- Sapin : tronc + 3 étages de feuillage de plus en plus étroits.
local function fir(parent: Instance, base: Vector3, rng: Random)
	local scale = rng:NextNumber(0.9, 1.5)
	makePart(parent, {
		name = "Trunk",
		size = Vector3.new(1.2 * scale, 3 * scale, 1.2 * scale),
		cframe = CFrame.new(base + Vector3.new(0, 1.5 * scale, 0)),
		color = Color3.fromRGB(95, 70, 50),
		material = Enum.Material.Wood,
	})
	local yaw = rng:NextNumber(0, math.pi)
	local green = shade(Color3.fromRGB(40, 95, 65), rng:NextNumber(0.85, 1.1))
	for i = 1, 3 do
		local w = (8 - i * 2) * scale
		makePart(parent, {
			name = "Needles",
			size = Vector3.new(w, 2.6 * scale, w),
			cframe = CFrame.new(base + Vector3.new(0, (3 + (i - 1) * 2.2 + 1.3) * scale, 0)) * CFrame.Angles(0, yaw + i, 0),
			color = green,
			material = Enum.Material.Grass,
		})
	end
end

-- Position aléatoire hors couloir dans une bande de Z (l'arche est à from + 10, on s'en écarte).
local function sidePosition(rng: Random, zFrom: number, zTo: number): Vector3
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	return Vector3.new(side * rng:NextNumber(DECOR_MIN_X, GROUND_HALF_WIDTH - 5), 0, rng:NextNumber(zFrom + 14, zTo - 3))
end

local function scatter(count: number, rng: Random, zFrom: number, zTo: number, fn: (Vector3) -> ())
	for _ = 1, count do
		fn(sidePosition(rng, zFrom, zTo))
	end
end

local function decoratePrairie(parent: Instance, rng: Random, zFrom: number, zTo: number)
	local flowerColors = {
		Color3.fromRGB(255, 240, 90),
		Color3.fromRGB(255, 120, 150),
		Color3.fromRGB(255, 255, 255),
		Color3.fromRGB(170, 120, 255),
	}
	scatter(24, rng, zFrom, zTo, function(p)
		local d = rng:NextNumber(2.5, 4.5)
		makePart(parent, {
			name = "Bush",
			size = Vector3.new(d, d * 0.8, d),
			cframe = CFrame.new(p + Vector3.new(0, d * 0.25, 0)),
			color = shade(Color3.fromRGB(80, 150, 60), rng:NextNumber(0.85, 1.1)),
			material = Enum.Material.Grass,
			shape = Enum.PartType.Ball,
		})
	end)
	scatter(40, rng, zFrom, zTo, function(p)
		makePart(parent, {
			name = "Flower",
			size = Vector3.new(1, 1, 1),
			cframe = CFrame.new(p + Vector3.new(0, 0.4, 0)),
			color = flowerColors[rng:NextInteger(1, #flowerColors)],
			shape = Enum.PartType.Ball,
			solid = false,
		})
	end)
	scatter(30, rng, zFrom, zTo, function(p) -- touffes d'herbe haute
		makePart(parent, {
			name = "Grass",
			size = Vector3.new(0.5, rng:NextNumber(1.5, 2.5), 0.5),
			cframe = CFrame.new(p + Vector3.new(0, 0.9, 0)),
			color = shade(Color3.fromRGB(110, 185, 70), rng:NextNumber(0.85, 1.15)),
			material = Enum.Material.Grass,
			solid = false,
		})
	end)
	scatter(6, rng, zFrom, zTo, function(p)
		tree(parent, p, rng, Color3.fromRGB(85, 160, 65), nil)
	end)
	scatter(8, rng, zFrom, zTo, function(p)
		rock(parent, p, rng, Color3.fromRGB(140, 140, 135))
	end)
end

local function decorateVerger(parent: Instance, rng: Random, zFrom: number, zTo: number)
	local fruits = { Color3.fromRGB(220, 50, 45), Color3.fromRGB(255, 170, 40), Color3.fromRGB(240, 220, 70) }
	-- Rangées de vergers régulières, légèrement décalées.
	for z = zFrom + 22, zTo - 8, 24 do
		for _, x in { 35, 62, 90, 120 } do
			for _, side in { -1, 1 } do
				local jitter = Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2))
				local fruit = if rng:NextNumber() < 0.5 then fruits[rng:NextInteger(1, #fruits)] else nil
				tree(parent, Vector3.new(side * x, 0, z) + jitter, rng, Color3.fromRGB(60, 135, 55), fruit)
			end
		end
	end
	scatter(8, rng, zFrom, zTo, function(p)
		rock(parent, p, rng, Color3.fromRGB(130, 125, 115))
	end)
end

local function decorateDesert(parent: Instance, rng: Random, zFrom: number, zTo: number)
	scatter(36, rng, zFrom, zTo, function(p)
		cactus(parent, p, rng)
	end)
	scatter(8, rng, zFrom, zTo, function(p)
		rock(parent, p, rng, Color3.fromRGB(200, 150, 100), Enum.Material.Sandstone)
	end)
	-- Dunes basses de chaque côté (restent dans la bande).
	local sand = rgb(World.BiomeColors.desert)
	scatter(16, rng, zFrom, zTo, function(p)
		local d = rng:NextNumber(14, 30)
		local angle = rng:NextNumber(0, math.pi)
		local x = outsideX(p.X, yawHalfX(d * 1.8, d, angle), MARKER_CLEAR)
		makePart(parent, {
			name = "Dune",
			size = Vector3.new(d * 1.8, d * 0.6, d),
			cframe = CFrame.new(x, -d * 0.18, p.Z) * CFrame.Angles(0, angle, 0),
			color = shade(sand, rng:NextNumber(0.9, 1.05)),
			material = Enum.Material.Sand,
			shape = Enum.PartType.Ball,
		})
	end)
end

local function decorateMarais(parent: Instance, rng: Random, zFrom: number, zTo: number)
	-- Eau : le matériau Water est réservé au terrain, on pose des parts bleues translucides.
	local waterColor = Color3.fromRGB(60, 120, 140)
	local pools: { Vector3 } = {}
	scatter(12, rng, zFrom, zTo, function(p)
		local w, l = rng:NextNumber(14, 30), rng:NextNumber(14, 30)
		local angle = rng:NextNumber(0, math.pi)
		-- Roseaux (±10) et nénuphar restent groupés avec la mare : on écarte le groupe entier.
		local x = outsideX(p.X, math.max(yawHalfX(w, l, angle), 11), MARKER_CLEAR)
		local center = Vector3.new(x, p.Y, p.Z)
		table.insert(pools, center)
		makePart(parent, {
			name = "Water",
			size = Vector3.new(w, 0.3, l),
			cframe = CFrame.new(center.X, 0.1, center.Z) * CFrame.Angles(0, angle, 0),
			color = waterColor,
			material = Enum.Material.SmoothPlastic,
			transparency = 0.4,
			solid = false,
		})
	end)
	-- Roseaux et nénuphars autour des mares.
	for _, pool in pools do
		for _ = 1, 5 do
			local h = rng:NextNumber(3.5, 6)
			makePart(parent, {
				name = "Reed",
				size = Vector3.new(0.4, h, 0.4),
				cframe = CFrame.new(pool + Vector3.new(rng:NextNumber(-10, 10), h / 2, rng:NextNumber(-10, 10))),
				color = Color3.fromRGB(110, 140, 70),
				material = Enum.Material.Grass,
				solid = false,
			})
		end
		makePart(parent, {
			name = "LilyPad",
			size = Vector3.new(0.3, 2.2, 2.2),
			cframe = CFrame.new(pool + Vector3.new(rng:NextNumber(-6, 6), 0.35, rng:NextNumber(-6, 6))) * CFrame.Angles(0, 0, math.rad(90)),
			color = Color3.fromRGB(70, 150, 80),
			shape = Enum.PartType.Cylinder,
			solid = false,
		})
	end
	-- Arbres morts et souches.
	scatter(14, rng, zFrom, zTo, function(p)
		local h = rng:NextNumber(5, 9)
		makePart(parent, {
			name = "DeadTree",
			size = Vector3.new(1.2, h, 1.2),
			cframe = CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, rng:NextNumber(-0.15, 0.15)),
			color = Color3.fromRGB(70, 60, 50),
			material = Enum.Material.Wood,
		})
		makePart(parent, {
			name = "Branch",
			size = Vector3.new(0.7, h * 0.4, 0.7),
			cframe = CFrame.new(p + Vector3.new(1.2, h * 0.7, 0)) * CFrame.Angles(0, 0, -0.8),
			color = Color3.fromRGB(70, 60, 50),
			material = Enum.Material.Wood,
			solid = false,
		})
	end)
	scatter(16, rng, zFrom, zTo, function(p) -- touffes de mousse
		local d = rng:NextNumber(2, 4)
		makePart(parent, {
			name = "Moss",
			size = Vector3.new(d, d * 0.6, d),
			cframe = CFrame.new(p + Vector3.new(0, d * 0.2, 0)),
			color = Color3.fromRGB(70, 110, 55),
			material = Enum.Material.Grass,
			shape = Enum.PartType.Ball,
			solid = false,
		})
	end)
end

local function decorateMontagne(parent: Instance, rng: Random, zFrom: number, zTo: number)
	scatter(26, rng, zFrom, zTo, function(p)
		fir(parent, p, rng)
	end)
	scatter(26, rng, zFrom, zTo, function(p)
		rock(parent, p, rng, Color3.fromRGB(125, 120, 118), Enum.Material.Slate)
	end)
	-- Pics rocheux au fond de chaque côté.
	scatter(10, rng, zFrom, zTo, function(p)
		local h = rng:NextNumber(18, 34)
		local w = rng:NextNumber(10, 18)
		makePart(parent, {
			name = "Peak",
			size = Vector3.new(w, h, w * 0.8),
			cframe = CFrame.new(Vector3.new(p.X + (if p.X < 0 then -25 else 25), h * 0.4, p.Z))
				* CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, math.pi), rng:NextNumber(-0.12, 0.12)),
			color = shade(Color3.fromRGB(115, 110, 108), rng:NextNumber(0.85, 1.1)),
			material = Enum.Material.Slate,
		})
	end)
end

local function decorateGlacier(parent: Instance, rng: Random, zFrom: number, zTo: number)
	-- Pics de glace : blocs fins inclinés, translucides.
	scatter(70, rng, zFrom, zTo, function(p)
		local h = rng:NextNumber(5, 16)
		local w = rng:NextNumber(1.5, 3.5)
		makePart(parent, {
			name = "IceSpike",
			size = Vector3.new(w, h, w),
			cframe = CFrame.new(p + Vector3.new(0, h * 0.45, 0))
				* CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, math.pi), rng:NextNumber(-0.2, 0.2)),
			color = shade(Color3.fromRGB(170, 220, 245), rng:NextNumber(0.9, 1.15)),
			material = if rng:NextNumber() < 0.5 then Enum.Material.Ice else Enum.Material.Glacier,
			transparency = rng:NextNumber(0.05, 0.3),
		})
	end)
	scatter(24, rng, zFrom, zTo, function(p) -- congères
		local d = rng:NextNumber(4, 9)
		makePart(parent, {
			name = "SnowDrift",
			size = Vector3.new(d * 1.4, d * 0.5, d),
			cframe = CFrame.new(p.X, d * 0.05, p.Z),
			color = Color3.fromRGB(240, 246, 252),
			material = Enum.Material.Snow,
			shape = Enum.PartType.Ball,
		})
	end)
	scatter(8, rng, zFrom, zTo, function(p) -- gros blocs de glace au fond
		local h = rng:NextNumber(16, 28)
		local w = rng:NextNumber(8, 14)
		makePart(parent, {
			name = "IceBlock",
			size = Vector3.new(w, h, w),
			cframe = CFrame.new(p.X + (if p.X < 0 then -22 else 22), h * 0.4, p.Z)
				* CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber(0, math.pi), rng:NextNumber(-0.15, 0.15)),
			color = Color3.fromRGB(150, 205, 235),
			material = Enum.Material.Glacier,
			transparency = 0.15,
		})
	end)
end

local function decorateVolcan(parent: Instance, rng: Random, zFrom: number, zTo: number)
	local lava = Color3.fromRGB(255, 110, 30)
	scatter(36, rng, zFrom, zTo, function(p)
		rock(parent, p, rng, Color3.fromRGB(45, 40, 42), Enum.Material.Basalt, rng:NextNumber(0.8, 1.6))
	end)
	-- Rivières de lave (Neon orange), à plat, parallèles au couloir.
	for i = 1, 12 do
		local side = if i % 2 == 0 then -1 else 1
		local length = rng:NextNumber(30, 60)
		local width = rng:NextNumber(3, 6)
		local angle = rng:NextNumber(-0.3, 0.3)
		local x = outsideX(side * rng:NextNumber(DECOR_MIN_X + 3, 110), yawHalfX(width, length, angle))
		makePart(parent, {
			name = "LavaRiver",
			size = Vector3.new(width, 0.3, length),
			cframe = CFrame.new(x, 0.15, rng:NextNumber(zFrom + 14 + length / 2, zTo - length / 2))
				* CFrame.Angles(0, angle, 0),
			color = lava,
			material = Enum.Material.Neon,
			solid = false,
		})
	end
	-- Deux volcans : cône en gradins et lueur au sommet.
	for _, side in { -1, 1 } do
		local base = Vector3.new(side * 115, 0, zFrom + 90)
		for i = 1, 3 do
			local w = (4 - i) * 14
			makePart(parent, {
				name = "VolcanoTier",
				size = Vector3.new(w, 10, w),
				cframe = CFrame.new(base + Vector3.new(0, (i - 1) * 10 + 5, 0)) * CFrame.Angles(0, i * 0.4, 0),
				color = Color3.fromRGB(50, 42, 42),
				material = Enum.Material.Basalt,
			})
		end
		makePart(parent, {
			name = "Crater",
			size = Vector3.new(11, 1, 11),
			cframe = CFrame.new(base + Vector3.new(0, 30.3, 0)),
			color = lava,
			material = Enum.Material.Neon,
			solid = false,
		})
	end
	scatter(24, rng, zFrom, zTo, function(p) -- braises en suspension
		makePart(parent, {
			name = "Ember",
			size = Vector3.new(0.6, 0.6, 0.6),
			cframe = CFrame.new(p + Vector3.new(0, rng:NextNumber(3, 14), 0)),
			color = Color3.fromRGB(255, 150, 40),
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			solid = false,
		})
	end)
end

local function decorateCiel(parent: Instance, rng: Random, zFrom: number, zTo: number)
	local white = Color3.fromRGB(250, 252, 255)
	-- Îlots de nuages flottants : 3 boules aplaties par îlot, hors du couloir.
	scatter(26, rng, zFrom, zTo, function(p)
		local y = rng:NextNumber(8, 40)
		local diameters = { rng:NextNumber(7, 14), rng:NextNumber(7, 14), rng:NextNumber(7, 14) }
		-- L'îlot (3 boules) bouge en bloc : étendue max en X depuis p, puis écart du couloir.
		local reach = 0
		for k, d in diameters do
			reach = math.max(reach, math.abs((k - 2) * d * 0.6) + d * 0.75)
		end
		local origin = Vector3.new(outsideX(p.X, reach), p.Y, p.Z)
		for k, d in diameters do
			makePart(parent, {
				name = "CloudIsland",
				size = Vector3.new(d * 1.5, d * 0.55, d),
				cframe = CFrame.new(origin + Vector3.new((k - 2) * d * 0.6, y + rng:NextNumber(-1, 1), rng:NextNumber(-3, 3))),
				color = shade(white, rng:NextNumber(0.94, 1)),
				material = Enum.Material.SmoothPlastic,
				shape = Enum.PartType.Ball,
				transparency = 0.05,
				solid = false,
			})
		end
	end)
	scatter(30, rng, zFrom, zTo, function(p) -- petits cumulus posés sur le sol nuage
		local d = rng:NextNumber(3, 7)
		makePart(parent, {
			name = "Puff",
			size = Vector3.new(d, d * 0.7, d),
			cframe = CFrame.new(p + Vector3.new(0, d * 0.2, 0)),
			color = white,
			material = Enum.Material.SmoothPlastic,
			shape = Enum.PartType.Ball,
			solid = false,
		})
	end)
	scatter(8, rng, zFrom, zTo, function(p) -- étoiles filantes dorées
		makePart(parent, {
			name = "Sparkle",
			size = Vector3.new(0.8, 0.8, 0.8),
			cframe = CFrame.new(p + Vector3.new(0, rng:NextNumber(20, 55), 0)),
			color = Color3.fromRGB(255, 235, 150),
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			solid = false,
		})
	end)
end

-- Garde-fou (le décor est déjà placé hors couloir par outsideX ; filet de sécurité, avertit seulement en Studio) : aucun décor ne déborde dans le couloir de lancer (|x| < LANE_HALF_WIDTH). L'étendue en X
-- de chaque part (taille et rotation) est calculée ; une part qui dépasse est repoussée vers l'extérieur.
-- Renvoie la plus grande intrusion constatée (studs) avant correction.
local function keepOutOfLane(decor: Instance): number
	local worst = 0
	for _, d in decor:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d :: BasePart
			local x, _, _, r00, r01, r02 = part.CFrame:GetComponents()
			local half = (math.abs(r00) * part.Size.X + math.abs(r01) * part.Size.Y + math.abs(r02) * part.Size.Z) / 2
			local intrusion = LANE_HALF_WIDTH - (math.abs(x) - half)
			if intrusion > 0 then
				worst = math.max(worst, intrusion)
				part.CFrame = part.CFrame + Vector3.new((if x < 0 then -1 else 1) * intrusion, 0, 0)
			end
		end
	end
	return worst
end

local DECORATORS: { [string]: (Instance, Random, number, number) -> () } = {
	prairie = decoratePrairie,
	verger = decorateVerger,
	desert = decorateDesert,
	marais = decorateMarais,
	montagne = decorateMontagne,
	glacier = decorateGlacier,
	volcan = decorateVolcan,
	ciel = decorateCiel,
}

-- Sol de chaque biome : matériau et couleur du couloir et des côtés.
local GROUND: { [string]: { laneMaterial: Enum.Material, material: Enum.Material, lane: Color3, side: Color3 } } = {
	prairie = {
		laneMaterial = Enum.Material.Grass,
		material = Enum.Material.Grass,
		lane = Color3.fromRGB(125, 195, 95),
		side = Color3.fromRGB(112, 178, 84),
	},
	verger = {
		laneMaterial = Enum.Material.Grass,
		material = Enum.Material.Grass,
		lane = Color3.fromRGB(83, 155, 70),
		side = Color3.fromRGB(74, 138, 62),
	},
	desert = {
		laneMaterial = Enum.Material.Sand,
		material = Enum.Material.Sand,
		lane = Color3.fromRGB(240, 212, 145),
		side = Color3.fromRGB(226, 196, 128),
	},
	marais = {
		laneMaterial = Enum.Material.Grass,
		material = Enum.Material.Mud,
		lane = Color3.fromRGB(85, 120, 80),
		side = Color3.fromRGB(70, 95, 65),
	},
	montagne = {
		laneMaterial = Enum.Material.Rock,
		material = Enum.Material.Slate,
		lane = Color3.fromRGB(150, 145, 140),
		side = Color3.fromRGB(120, 116, 112),
	},
	glacier = {
		laneMaterial = Enum.Material.Ice,
		material = Enum.Material.Snow,
		lane = Color3.fromRGB(190, 230, 250),
		side = Color3.fromRGB(235, 243, 250),
	},
	volcan = {
		laneMaterial = Enum.Material.Basalt,
		material = Enum.Material.Basalt,
		lane = Color3.fromRGB(70, 58, 56),
		side = Color3.fromRGB(45, 38, 38),
	},
	ciel = {
		laneMaterial = Enum.Material.SmoothPlastic,
		material = Enum.Material.SmoothPlastic,
		lane = Color3.fromRGB(255, 255, 255),
		side = Color3.fromRGB(240, 246, 255),
	},
}

------------------------------------------------------------------ couloir et biomes

local function buildBiomeStrip(parent: Instance, strip: { id: string, from: number, to: number }, rng: Random)
	local biome = biomeById[strip.id]
	local folder = Instance.new("Folder")
	folder.Name = biome.name
	folder.Parent = parent

	local color = rgb(World.BiomeColors[strip.id])
	local ground = GROUND[strip.id]
	local length = strip.to - strip.from
	local zMid = (strip.from + strip.to) / 2
	local sideWidth = GROUND_HALF_WIDTH - LANE_HALF_WIDTH

	makePart(folder, {
		name = "Lane",
		size = Vector3.new(LANE_HALF_WIDTH * 2, 2, length),
		cframe = CFrame.new(0, -1, zMid),
		color = ground.lane,
		material = ground.laneMaterial,
	})
	for _, side in { -1, 1 } do
		makePart(folder, {
			name = "Ground",
			size = Vector3.new(sideWidth, 2, length),
			cframe = CFrame.new(side * (LANE_HALF_WIDTH + sideWidth / 2), -1, zMid),
			color = ground.side,
			material = ground.material,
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
		local worst = keepOutOfLane(decor)
		if worst > 0 and RunService:IsStudio() then
			warn(`[WorldBuilder] décor {biome.name} repoussé hors du couloir (intrusion max {worst} studs)`)
		end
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

	-- Panneaux de distance réels, placés avec la même échelle que l'atterrissage (World.zForDistance).
	-- Les arches marquent déjà le début de chaque biome (100 m, 500 m, 2 km, 10 km...).
	local markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = lane
	for _, meters in MARKER_DISTANCES do
		local z = World.zForDistance(meters)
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
				Vector3.new(7, 2.4, 0.4),
				World.distanceLabel(meters),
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
