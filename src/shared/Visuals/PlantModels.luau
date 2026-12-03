--!strict
-- Rendu des plantes (serveur et client) : 8 silhouettes procédurales, une par biome, faites de parts simples.
-- La rareté ajoute pétales, taille, matériaux et lumière ; les mutations changent couleur et matériau
-- (voir Logic/PlantLook, qui décide de tout et reste testé).
--
-- Contrat : le modèle est ancré, sans collision, ≤ 14 parts, pivot au sol (le pivot du modèle est la base
-- de la plante : PivotTo(CFrame.new(sol)) la pose). PrimaryPart = la tête. Tag `LGPlant` (animé côté client
-- par PlantAnimator). Attribut `HeadHeight` : hauteur de la tête au-dessus du pivot, échelle comprise.

local CollectionService = game:GetService("CollectionService")

local PlantLook = require(script.Parent.Parent.Logic.PlantLook)

local PlantModels = {}

PlantModels.TAG = "LGPlant"

local MAX_PARTS = 14
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local MATERIALS: { [string]: Enum.Material } = {
	SmoothPlastic = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
	Foil = Enum.Material.Foil,
	Ice = Enum.Material.Ice,
	Glass = Enum.Material.Glass,
}

local STEM_GREEN = Color3.fromRGB(80, 150, 60)
local WOOD = Color3.fromRGB(110, 75, 45)
local YELLOW = Color3.fromRGB(255, 220, 90)
local CLOUD = Color3.fromRGB(250, 250, 255)

export type Options = { scale: number?, transparency: number?, ready: boolean? }

type Ctx = {
	model: Model,
	k: number, -- échelle totale (rareté x mutation x opts.scale)
	transparency: number,
	ready: boolean,
	look: PlantLook.Look,
	count: number,
	material: Enum.Material,
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Mutation visible partout : corps, tête et tiges prennent la couleur et le matériau de la mutation
-- (tiges un peu plus sombres). Pétales, givre, halo, orbes et rocher gardent leur propre style.
local function mutate(ctx: Ctx, name: string, color: Color3, material: Enum.Material): (Color3, Enum.Material)
	local look = ctx.look
	if not look.mutated or name == "Rock" or name == "Frost" or name == "Halo" then
		return color, material
	end
	if string.sub(name, 1, 3) == "Orb" or string.sub(name, 1, 5) == "Petal" then
		return color, material
	end
	local tinted = look.material == "Foil" or look.material == "Ice"
	local base: Color3
	if look.rainbow then
		base = Color3.fromHSV((ctx.count * 0.17) % 1, 0.55, 1)
	elseif tinted then
		base = rgb(look.primary)
	else
		return color, material
	end
	if name == "Stem" or name == "Arm" or name == "Reed" or name == "Leaf" then
		base = base:Lerp(Color3.new(0, 0, 0), 0.25)
	end
	return base, if tinted then ctx.material else material
end

local function addPart(
	ctx: Ctx,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	ctx.count += 1
	color, material = mutate(ctx, name, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Transparency = math.max(ctx.transparency, transparency or 0)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = ctx.model
	return part
end

-- Cylindre debout : base à y0, hauteur h, diamètre d (unités non mises à l'échelle).
local function cyl(ctx: Ctx, name: string, x: number, y0: number, z: number, h: number, d: number, color: Color3, material: Enum.Material?): Part
	local k = ctx.k
	return addPart(
		ctx,
		name,
		Enum.PartType.Cylinder,
		Vector3.new(h * k, d * k, d * k),
		CFrame.new(x * k, (y0 + h / 2) * k, z * k) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material or Enum.Material.SmoothPlastic
	)
end

local function ball(ctx: Ctx, name: string, x: number, y: number, z: number, d: number, color: Color3, material: Enum.Material?): Part
	local k = ctx.k
	return addPart(
		ctx,
		name,
		Enum.PartType.Ball,
		Vector3.new(d * k, d * k, d * k),
		CFrame.new(x * k, y * k, z * k),
		color,
		material or Enum.Material.SmoothPlastic
	)
end

local function block(ctx: Ctx, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?): Part
	local k = ctx.k
	local cf = CFrame.new(offset.Position * k) * offset.Rotation
	return addPart(ctx, name, Enum.PartType.Block, size * k, cf, color, material or Enum.Material.SmoothPlastic)
end

local function petalColor(ctx: Ctx, i: number, n: number): Color3
	if ctx.look.rainbow then
		return Color3.fromHSV((i - 1) / n, 0.65, 1)
	end
	return rgb(ctx.look.primary)
end

-- Nombre d'éléments décoratifs autorisés : le budget de 14 parts réserve givre, halo et orbes.
local function petalsLeft(ctx: Ctx): number
	local reserve = (if ctx.look.frosted then 1 else 0) + (if ctx.look.halo then 1 else 0) + ctx.look.orbs
	return math.max(0, math.min(ctx.look.petals, MAX_PARTS - ctx.count - reserve))
end

-- Pétale plat qui part du centre, long axe X, relevé de `tilt` radians.
local function flatPetals(ctx: Ctx, center: Vector3, inner: number, len: number, wid: number, tilt: number)
	local n = petalsLeft(ctx)
	local k = ctx.k
	for i = 1, n do
		local a = (i - 1) * 2 * math.pi / n
		local cf = CFrame.new(center * k)
			* CFrame.Angles(0, a, 0)
			* CFrame.Angles(0, 0, tilt)
			* CFrame.new((inner + len / 2) * k, 0, 0)
		addPart(
			ctx,
			"Petal" .. i,
			Enum.PartType.Block,
			Vector3.new(len * k, 0.1 * k, wid * k),
			cf,
			petalColor(ctx, i, n),
			ctx.material
		)
	end
end

-- Éclat (cristal) qui part du centre, long axe Y, incliné vers l'extérieur de `tilt` radians.
local function shards(ctx: Ctx, center: Vector3, inner: number, len: number, w: number, tilt: number)
	local n = petalsLeft(ctx)
	local k = ctx.k
	for i = 1, n do
		local a = (i - 1) * 2 * math.pi / n
		local cf = CFrame.new(center * k)
			* CFrame.Angles(0, a, 0)
			* CFrame.Angles(0, 0, -tilt)
			* CFrame.new(0, (inner + len / 2) * k, 0)
		addPart(
			ctx,
			"Petal" .. i,
			Enum.PartType.Block,
			Vector3.new(w * k, len * k, w * k),
			cf,
			petalColor(ctx, i, n),
			ctx.material
		)
	end
end

-- Chaque silhouette renvoie (tête, hauteur du centre de la tête, hauteur du sommet), sans échelle.
type ShapeResult = { head: Part, headY: number, topY: number }

local SHAPES: { [string]: (ctx: Ctx) -> ShapeResult } = {}

-- Prairie : marguerite
SHAPES.prairie = function(ctx)
	local look = ctx.look
	cyl(ctx, "Stem", 0, 0, 0, 2.5, 0.22, STEM_GREEN)
	block(ctx, "Leaf", Vector3.new(0.9, 0.1, 0.4), CFrame.new(0.45, 0.8, 0) * CFrame.Angles(0, 0, 0.5), STEM_GREEN)
	local head = ball(ctx, "Head", 0, 2.6, 0, 0.8, rgb(look.secondary), ctx.material)
	flatPetals(ctx, Vector3.new(0, 2.6, 0), 0.3, 1.0, 0.45, if ctx.ready then 0.12 else 1.2)
	return { head = head, headY = 2.6, topY = 3.0 }
end

-- Verger : arbuste à fruits
SHAPES.verger = function(ctx)
	local look = ctx.look
	cyl(ctx, "Stem", 0, 0, 0, 1.3, 0.5, WOOD)
	local head = ball(ctx, "Head", 0, 2.2, 0, 2.6, rgb(look.secondary))
	local n = petalsLeft(ctx)
	local heights = { 0.5, -0.2, 0.3, -0.5, 0.1, 0.6, -0.1 }
	local green = rgb(look.secondary)
	for i = 1, n do
		local a = (i - 1) * 2 * math.pi / n + 0.4
		local yo = heights[i]
		local r = math.sqrt(1.3 * 1.3 - yo * yo) + 0.05
		local color = if ctx.ready then petalColor(ctx, i, n) else petalColor(ctx, i, n):Lerp(green, 0.6)
		ball(ctx, "Petal" .. i, math.cos(a) * r, 2.2 + yo, math.sin(a) * r, if ctx.ready then 0.6 else 0.35, color, ctx.material)
	end
	return { head = head, headY = 2.2, topY = 3.5 }
end

-- Désert : cactus fleuri
SHAPES.desert = function(ctx)
	local look = ctx.look
	cyl(ctx, "Stem", 0, 0, 0, 2.8, 0.9, rgb(look.secondary))
	cyl(ctx, "Arm", 0.65, 1.1, 0, 1.1, 0.45, rgb(look.secondary))
	local head = ball(ctx, "Head", 0, 3.1, 0, 0.6, YELLOW, ctx.material)
	flatPetals(ctx, Vector3.new(0, 3.1, 0), 0.2, 0.6, 0.3, if ctx.ready then 0.5 else 1.2)
	return { head = head, headY = 3.1, topY = 3.5 }
end

-- Marais : nénuphar (lotus) et quenouille
SHAPES.marais = function(ctx)
	local look = ctx.look
	cyl(ctx, "Stem", 0, 0, 0, 0.3, 3.4, rgb(look.secondary)) -- feuille de nénuphar
	cyl(ctx, "Reed", 1.1, 0, 0.3, 2.4, 0.3, Color3.fromRGB(120, 85, 50))
	local head = ball(ctx, "Head", 0, 0.75, 0, 0.8, YELLOW, ctx.material)
	flatPetals(ctx, Vector3.new(0, 0.7, 0), 0.25, 0.9, 0.5, if ctx.ready then 0.75 else 1.3)
	return { head = head, headY = 0.75, topY = 1.3 }
end

-- Montagne : sapin couronné d'edelweiss
SHAPES.montagne = function(ctx)
	local look = ctx.look
	cyl(ctx, "Stem", 0, 0, 0, 1.0, 0.35, WOOD)
	cyl(ctx, "Tier1", 0, 0.9, 0, 0.9, 2.4, rgb(look.secondary))
	local lighter = rgb(look.secondary):Lerp(Color3.new(1, 1, 1), 0.2)
	local head = cyl(ctx, "Head", 0, 1.8, 0, 0.9, 1.5, lighter)
	flatPetals(ctx, Vector3.new(0, 2.75, 0), 0.05, 0.7, 0.22, if ctx.ready then 0.5 else 1.2)
	return { head = head, headY = 2.25, topY = 2.9 }
end

-- Glacier : fleur de cristal
SHAPES.glacier = function(ctx)
	local look = ctx.look
	cyl(ctx, "Stem", 0, 0, 0, 2.0, 0.22, rgb(look.secondary), Enum.Material.Ice)
	local head = block(
		ctx,
		"Head",
		Vector3.new(0.7, 1.5, 0.7),
		CFrame.new(0, 2.6, 0) * CFrame.Angles(0.3, 0.6, 0.2),
		rgb(look.primary),
		ctx.material
	)
	shards(ctx, Vector3.new(0, 2.0, 0), 0.2, 1.0, 0.22, if ctx.ready then 0.55 else 0.12)
	return { head = head, headY = 2.6, topY = 3.4 }
end

-- Volcan : lys de feu sur un rocher
SHAPES.volcan = function(ctx)
	local look = ctx.look
	block(ctx, "Rock", Vector3.new(1.5, 0.6, 1.4), CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0.5, 0), Color3.fromRGB(50, 40, 40), Enum.Material.Basalt)
	cyl(ctx, "Stem", 0, 0.3, 0, 2.2, 0.2, rgb(look.secondary))
	local head = ball(ctx, "Head", 0, 2.6, 0, 0.6, Color3.fromRGB(255, 170, 40), Enum.Material.Neon)
	flatPetals(ctx, Vector3.new(0, 2.5, 0), 0.2, 1.3, 0.5, if ctx.ready then 0.95 else 1.25)
	return { head = head, headY = 2.6, topY = 3.2 }
end

-- Ciel : fleur-nuage flottante
SHAPES.ciel = function(ctx)
	local look = ctx.look
	ball(ctx, "Stem", 0, 1.3, 0, 2.0, CLOUD, Enum.Material.SmoothPlastic)
	ball(ctx, "Cloud2", 0.9, 1.0, 0.3, 1.2, CLOUD, Enum.Material.SmoothPlastic)
	local head = ball(ctx, "Head", 0, 2.4, 0, 0.7, rgb(look.secondary), ctx.material)
	flatPetals(ctx, Vector3.new(0, 2.4, 0), 0.2, 0.8, 0.4, if ctx.ready then 0.35 else 1.2)
	return { head = head, headY = 2.4, topY = 2.9 }
end

local function rainbowSequence(): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 200)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 60)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 255, 140)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 170, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 100, 255)),
	})
end

function PlantModels.build(plantId: string, mutations: { string }, opts: Options?): Model
	local options: Options = opts or {}
	local look = PlantLook.describe(plantId, mutations)
	local ready = options.ready ~= false
	local k = look.scale * (options.scale or 1)

	local model = Instance.new("Model")
	model.Name = "Plant"

	local ctx: Ctx = {
		model = model,
		k = k,
		transparency = options.transparency or 0,
		ready = ready,
		look = look,
		count = 0,
		material = MATERIALS[look.material] or Enum.Material.SmoothPlastic,
	}

	local shape = SHAPES[look.shape] or SHAPES.prairie
	local result = shape(ctx)
	local head = result.head
	local headPos = Vector3.new(0, result.headY * k, 0)

	-- Givre : calotte de neige au sommet.
	if look.frosted then
		block(ctx, "Frost", Vector3.new(1.0, 0.25, 1.0), CFrame.new(0, result.topY - 0.05, 0), Color3.fromRGB(245, 250, 255), Enum.Material.Snow)
	end

	-- Halo : disque Neon fin et translucide au-dessus de la plante.
	if look.halo then
		addPart(
			ctx,
			"Halo",
			Enum.PartType.Cylinder,
			Vector3.new(0.06 * k, 2.4 * k, 2.4 * k),
			CFrame.new(0, (result.topY + 0.7) * k, 0) * CFrame.Angles(0, 0, math.rad(90)),
			if look.rainbow then Color3.fromRGB(255, 220, 255) else rgb(look.primary),
			Enum.Material.Neon,
			0.55
		)
	end

	-- Orbes en orbite autour de la tête ; PlantAnimator les fait tourner (OrbitR, Phase).
	for i = 1, look.orbs do
		local phase = (i - 1) * 2 * math.pi / look.orbs
		local radius = 1.7 * k
		local orb = addPart(
			ctx,
			"Orb" .. i,
			Enum.PartType.Ball,
			Vector3.new(0.35 * k, 0.35 * k, 0.35 * k),
			CFrame.new(headPos + Vector3.new(math.cos(phase) * radius, 0, math.sin(phase) * radius)),
			if look.rainbow then Color3.fromHSV((i - 1) / look.orbs, 0.6, 1) else rgb(look.primary),
			Enum.Material.Neon,
			0.1
		)
		orb:SetAttribute("OrbitR", radius)
		orb:SetAttribute("Phase", phase)
	end

	if look.glow then
		local light = Instance.new("PointLight")
		light.Color = if look.rainbow then Color3.new(1, 1, 1) else rgb(look.primary)
		light.Brightness = 1.2
		light.Range = math.max(6, 8 * k)
		light.Shadows = false
		light.Parent = head
	end

	-- Particules : seulement quand la plante est prête (le look les réserve à Épique et plus).
	if look.particles and ready then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = SPARKLE_TEXTURE
		emitter.Color = if look.rainbow then rainbowSequence() else ColorSequence.new(rgb(look.primary))
		emitter.LightEmission = 0.7
		emitter.Rate = 5
		emitter.Lifetime = NumberRange.new(1, 2)
		emitter.Speed = NumberRange.new(0.5, 1.5)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new(0.35 * k, 0)
		emitter.Transparency = NumberSequence.new(0, 1)
		emitter.Parent = head
	end

	-- Pivot au sol : l'origine locale (la base de la plante) devient le pivot du modèle.
	head.PivotOffset = head.CFrame:Inverse()
	model.PrimaryPart = head
	model:SetAttribute("HeadHeight", result.headY * k)
	model:SetAttribute("TopHeight", result.topY * k)
	CollectionService:AddTag(model, PlantModels.TAG)
	return model
end

return PlantModels
