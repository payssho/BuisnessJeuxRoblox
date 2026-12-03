--!strict
-- Effets visuels du lancer (client uniquement) : graine en arc (Bézier quadratique sur RenderStepped),
-- traînée, caméra qui suit puis revient (2,5 s au total), pousse de plante en 2 s avec particules et son,
-- texte de distance flottant. Tout ce qui est créé est nettoyé via Debris.
-- Au-delà de MAX_VISIBLE_DISTANCE, la graine part vers le ciel en fondu et la plante apparaît
-- à une position provisoire devant le joueur (la vitrine du biome viendra avec la carte).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Logic.Config)

local Effects = {}

local MAX_VISIBLE_DISTANCE = 500 -- 1 m = 1 stud
local SKY_PLANT_OFFSET = 30
local MAX_ARC_HEIGHT = 150
local ARC_HEIGHT_RATIO = 0.3
local CAMERA_TOTAL = 2.5
local CAMERA_RETURN = 0.4
local GROW_TIME = 2
local PLANT_LIFETIME = 8
local TEXT_LIFETIME = 3.5
local PING_SOUND = "rbxasset://sounds/electronicpingshort.wav"
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local RARITY_COLORS: { [string]: Color3 } = {
	common = Color3.fromRGB(150, 185, 135), -- gris-vert
	rare = Color3.fromRGB(70, 140, 255), -- bleu
	epic = Color3.fromRGB(170, 80, 230), -- violet
	legendary = Color3.fromRGB(255, 200, 40), -- or
	mythic = Color3.fromRGB(255, 90, 200), -- rose arc-en-ciel
}

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 200)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 170, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 100, 255)),
})

local RARITY_PITCH: { [string]: number } = {
	common = 1,
	rare = 1.1,
	epic = 1.2,
	legendary = 1.35,
	mythic = 1.5,
}

local cameraBusy = false
local container: Folder? = nil

local function getContainer(): Folder
	local existing = container
	if existing and existing.Parent then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ThrowEffects"
	folder.Parent = Workspace
	container = folder
	return folder
end

function Effects.rarityColor(rarity: string): Color3
	return RARITY_COLORS[rarity] or RARITY_COLORS.common
end

local function raritySequence(rarity: string): ColorSequence
	if rarity == "mythic" then
		return RAINBOW
	end
	return ColorSequence.new(Effects.rarityColor(rarity))
end

function Effects.formatDistance(distance: number): string
	if distance >= 1000 then
		local km = string.format("%.1f km", distance / 1000)
		return (string.gsub(km, "%.", ","))
	end
	return string.format("%d m", math.floor(distance + 0.5))
end

local function makePart(name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Pose un point au sol par raycast vers le bas ; à défaut, garde la hauteur de repli.
local function groundAt(position: Vector3, fallbackY: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { getContainer() }
	local character = Players.LocalPlayer.Character
	if character then
		table.insert(exclude, character)
	end
	params.FilterDescendantsInstances = exclude
	local origin = Vector3.new(position.X, fallbackY + 60, position.Z)
	local result = Workspace:Raycast(origin, Vector3.new(0, -200, 0), params)
	if result then
		return result.Position
	end
	return Vector3.new(position.X, fallbackY, position.Z)
end

local function bezier(p0: Vector3, p1: Vector3, p2: Vector3, t: number): Vector3
	local u = 1 - t
	return p0 * (u * u) + p1 * (2 * u * t) + p2 * (t * t)
end

local function makeSeed(rarity: string, origin: Vector3): Part
	local seed = makePart("Seed", Vector3.new(0.8, 0.8, 0.8), Effects.rarityColor(rarity))
	seed.Shape = Enum.PartType.Ball
	seed.Material = Enum.Material.Neon
	seed.CFrame = CFrame.new(origin)

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.3, 0)
	a0.Parent = seed
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.3, 0)
	a1.Parent = seed

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = raritySequence(rarity)
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Lifetime = 0.45
	trail.FaceCamera = true
	trail.LightEmission = 0.6
	trail.Parent = seed

	seed.Parent = getContainer()
	return seed
end

-- Caméra : suit la cible pendant le vol puis revient. Durée totale fixe CAMERA_TOTAL.
-- getTarget renvoie la position à regarder (graine puis plante).
local function runCamera(look: Vector3, getTarget: () -> Vector3?)
	if cameraBusy then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	cameraBusy = true

	local savedType = camera.CameraType
	local savedCFrame = camera.CFrame
	local savedRootPos = root.Position
	camera.CameraType = Enum.CameraType.Scriptable

	local start = os.clock()
	local followEnd = CAMERA_TOTAL - CAMERA_RETURN
	local returnFrom: CFrame? = nil
	local connection: RBXScriptConnection? = nil

	local function restore()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = savedType
		end
		cameraBusy = false
	end

	local function step(dt: number)
		local cam = Workspace.CurrentCamera
		if not cam or cam ~= camera then
			restore()
			return
		end
		local elapsed = os.clock() - start
		if elapsed < followEnd then
			local target = getTarget()
			if target then
				local eye = target - look * 22 + Vector3.new(0, 10, 0)
				local goal = CFrame.lookAt(eye, target)
				local alpha = 1 - math.exp(-dt * 6)
				cam.CFrame = cam.CFrame:Lerp(goal, alpha)
			end
		elseif elapsed < CAMERA_TOTAL then
			if not returnFrom then
				returnFrom = cam.CFrame
			end
			-- Retour vers la vue d'origine, décalée si le personnage a bougé.
			local currentRoot = root.Parent and root.Position or savedRootPos
			local home = savedCFrame + (currentRoot - savedRootPos)
			local t = math.clamp((elapsed - followEnd) / CAMERA_RETURN, 0, 1)
			local eased = TweenService:GetValue(t, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			cam.CFrame = (returnFrom :: CFrame):Lerp(home, eased)
		else
			restore()
		end
	end

	connection = RunService.RenderStepped:Connect(function(dt: number)
		-- Une erreur ne doit jamais laisser la caméra bloquée en Scriptable.
		local ok, err = pcall(step, dt)
		if not ok then
			warn("Effets caméra interrompus : " .. tostring(err))
			restore()
		end
	end)
end

local function floatingText(adornee: Attachment, distance: number, plantName: string, color: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Name = "DistanceText"
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(240, 70)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 1000

	local big = Instance.new("TextLabel")
	big.BackgroundTransparency = 1
	big.Size = UDim2.new(1, 0, 0.62, 0)
	big.Font = Enum.Font.FredokaOne
	big.TextScaled = true
	big.TextColor3 = Color3.new(1, 1, 1)
	big.TextStrokeTransparency = 0.2
	big.Text = Effects.formatDistance(distance)
	big.Parent = gui

	local small = Instance.new("TextLabel")
	small.BackgroundTransparency = 1
	small.Position = UDim2.new(0, 0, 0.62, 0)
	small.Size = UDim2.new(1, 0, 0.38, 0)
	small.Font = Enum.Font.FredokaOne
	small.TextScaled = true
	small.TextColor3 = color
	small.TextStrokeTransparency = 0.3
	small.Text = plantName
	small.Parent = gui

	gui.Parent = adornee
	TweenService:Create(gui, TweenInfo.new(TEXT_LIFETIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffset = Vector3.new(0, 7, 0),
	}):Play()
	local fade = TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, TEXT_LIFETIME - 0.6)
	TweenService:Create(big, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	TweenService:Create(small, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(gui, TEXT_LIFETIME)
end

-- Plante provisoire : tige (cylindre) + tête (sphère) couleur de rareté, qui pousse de 5 % à 100 % en 2 s.
local function growPlant(groundPos: Vector3, plantId: string, distance: number)
	local plant = Config.Plants[plantId]
	local rarity = plant and plant.rarity or "common"
	local plantName = plant and plant.name or plantId
	local color = Effects.rarityColor(rarity)

	local model = Instance.new("Model")
	model.Name = "PlantSprout"

	local stem = makePart("Stem", Vector3.new(3, 0.5, 0.5), Color3.fromRGB(80, 160, 70))
	stem.Shape = Enum.PartType.Cylinder
	-- Le cylindre est orienté sur X : rotation de 90° pour le mettre debout.
	stem.CFrame = CFrame.new(groundPos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	stem.Parent = model

	local head = makePart("Head", Vector3.new(1.8, 1.8, 1.8), color)
	head.Shape = Enum.PartType.Ball
	head.Material = Enum.Material.Neon
	head.CFrame = CFrame.new(groundPos + Vector3.new(0, 3.6, 0))
	head.Parent = model

	model.PrimaryPart = stem
	model.WorldPivot = CFrame.new(groundPos)
	model:ScaleTo(0.05)
	model.Parent = getContainer()

	-- Particules, son et texte sur une Attachment hors du modèle (sous Terrain), à la hauteur finale de la tête :
	-- Model:ScaleTo ne les agrandit donc pas pendant la pousse.
	local attachment = Instance.new("Attachment")
	attachment.Name = "PlantFx"
	attachment.Parent = Workspace.Terrain
	attachment.WorldPosition = groundPos + Vector3.new(0, 3.6, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARKLE_TEXTURE
	emitter.Color = raritySequence(rarity)
	emitter.LightEmission = 0.8
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Transparency = NumberSequence.new(0, 1)
	emitter.Parent = attachment

	local sound = Instance.new("Sound")
	sound.SoundId = PING_SOUND
	sound.Volume = 0.6
	sound.PlaybackSpeed = RARITY_PITCH[rarity] or 1
	sound.RollOffMaxDistance = 600
	sound.Parent = attachment

	emitter:Emit(25)
	sound:Play()

	local scale = Instance.new("NumberValue")
	scale.Value = 0.05
	scale.Changed:Connect(function(value: number)
		if model.Parent then
			model:ScaleTo(math.max(value, 0.01))
		end
	end)
	local tween =
		TweenService:Create(scale, TweenInfo.new(GROW_TIME, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
	tween.Completed:Connect(function()
		if attachment.Parent then
			emitter:Emit(40)
		end
		scale:Destroy()
	end)
	tween:Play()

	floatingText(attachment, distance, plantName, color)
	Debris:AddItem(model, PLANT_LIFETIME)
	Debris:AddItem(attachment, PLANT_LIFETIME)
	return head
end

-- Joue toute la séquence d'un lancer réussi. Ne bloque pas (s'exécute sur RenderStepped / tweens).
-- look : direction capturée au relâchement (pas au moment où la réponse arrive).
-- opts.camera = false : version légère (graine + pousse, sans prendre la caméra), pour le lancer auto.
function Effects.playLanded(root: BasePart, look: Vector3, distance: number, plantId: string, opts: { camera: boolean? }?)
	local plant = Config.Plants[plantId]
	local rarity = plant and plant.rarity or "common"

	local flat = Vector3.new(look.X, 0, look.Z)
	look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, 1)
	local rootPos = root.Position
	local floorY = rootPos.Y - 3

	local p0 = rootPos + look * 2 + Vector3.new(0, 2, 0)
	local p2: Vector3
	local p1: Vector3
	local flight: number
	local sky = distance > MAX_VISIBLE_DISTANCE
	local plantPos: Vector3

	if sky then
		-- Trop loin pour la carte visible : la graine file vers le ciel et disparaît.
		p2 = p0 + look * 40 + Vector3.new(0, 140, 0)
		p1 = p0 + look * 10 + Vector3.new(0, 60, 0)
		flight = 1.2
		plantPos = groundAt(rootPos + look * SKY_PLANT_OFFSET, floorY)
	else
		local d = math.max(distance, 0)
		plantPos = groundAt(rootPos + look * d, floorY)
		p2 = plantPos + Vector3.new(0, 0.4, 0)
		local height = math.min(d * ARC_HEIGHT_RATIO, MAX_ARC_HEIGHT)
		-- Pour une Bézier quadratique, le sommet vaut la moitié du décalage du point de contrôle.
		p1 = (p0 + p2) / 2 + Vector3.new(0, height * 2 + 2, 0)
		flight = math.clamp(0.5 + d / MAX_VISIBLE_DISTANCE * 1.1, 0.5, 1.6)
	end

	local seed = makeSeed(rarity, p0)
	local current: Vector3 = p0
	local plantHead: BasePart? = nil

	if not (opts and opts.camera == false) then
		runCamera(look, function(): Vector3?
			if plantHead and plantHead.Parent then
				return plantHead.Position
			end
			return current
		end)
	end

	local start = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - start) / flight, 0, 1)
		current = bezier(p0, p1, p2, t)
		if seed.Parent then
			seed.CFrame = CFrame.new(current)
			if sky then
				seed.Transparency = t
			end
		end
		if t >= 1 then
			if connection then
				connection:Disconnect()
				connection = nil
			end
			seed.Transparency = 1
			-- Laisse la traînée s'estomper avant de supprimer la graine.
			Debris:AddItem(seed, 0.5)
			if sky then
				current = plantPos
			end
			plantHead = growPlant(plantPos, plantId, distance)
		end
	end)
end

return Effects
