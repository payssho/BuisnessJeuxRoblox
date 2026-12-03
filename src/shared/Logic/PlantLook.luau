--!strict
-- Apparence des plantes : silhouette par biome, réglages par rareté, effets des mutations.
-- Décision pure (aucune API Roblox) ; le rendu est dans Visuals/PlantModels.

local Config = require("./Config")

export type Color = { number } -- {r, g, b}, 0-255

export type Look = {
	shape: string, -- id de biome : prairie, verger, desert, marais, montagne, glacier, volcan, ciel
	primary: Color, -- pétales / fruits / cristaux
	secondary: Color, -- centre, feuillage, corps
	petals: number, -- nombre d'éléments décoratifs (3 à 7), borné par le budget de parts
	scale: number,
	glow: boolean,
	particles: boolean,
	halo: boolean,
	orbs: number,
	material: string, -- "SmoothPlastic" | "Neon" | "Foil" | "Ice" | "Glass"
	rainbow: boolean,
	frosted: boolean,
	mutated: boolean, -- Dorée, Givrée ou Arc-en-ciel : toute la silhouette est recolorée
}

local PlantLook = {}

local FALLBACK_BIOME = "prairie"
local FALLBACK_RARITY = "common"

-- {primary, secondary} par biome
local PALETTES: { [string]: { Color } } = {
	prairie = { { 250, 250, 245 }, { 255, 205, 50 } },
	verger = { { 225, 60, 60 }, { 70, 150, 60 } },
	desert = { { 255, 110, 170 }, { 95, 165, 95 } },
	marais = { { 240, 150, 200 }, { 70, 140, 100 } },
	montagne = { { 250, 250, 255 }, { 40, 110, 80 } },
	glacier = { { 170, 225, 255 }, { 210, 240, 255 } },
	volcan = { { 255, 110, 30 }, { 120, 35, 25 } },
	ciel = { { 255, 175, 215 }, { 255, 235, 130 } },
}

local RARITY_ORDER = { "common", "rare", "epic", "legendary", "mythic" }

local PETALS: { [string]: number } = { common = 3, rare = 4, epic = 5, legendary = 6, mythic = 7 }
local SCALES: { [string]: number } = { common = 0.8, rare = 0.95, epic = 1.1, legendary = 1.3, mythic = 1.55 }
local MATERIALS: { [string]: string } = {
	common = "SmoothPlastic",
	rare = "SmoothPlastic",
	epic = "Glass",
	legendary = "Neon",
	mythic = "Neon",
}

local GOLD: Color = { 255, 205, 60 }
local FROST_PRIMARY: Color = { 175, 225, 255 }
local FROST_SECONDARY: Color = { 225, 245, 255 }

local function rarityIndex(rarity: string): number
	for i, id in RARITY_ORDER do
		if id == rarity then
			return i
		end
	end
	return 1
end

local function copy(c: Color): Color
	return { c[1], c[2], c[3] }
end

function PlantLook.describe(plantId: string, mutations: { string }): Look
	local def = Config.Plants[plantId]
	local biome = if def then def.biome else FALLBACK_BIOME
	local rarity = if def then def.rarity else FALLBACK_RARITY
	local idx = rarityIndex(rarity)
	local palette = PALETTES[biome] or PALETTES[FALLBACK_BIOME]

	local look: Look = {
		shape = if PALETTES[biome] then biome else FALLBACK_BIOME,
		primary = copy(palette[1]),
		secondary = copy(palette[2]),
		petals = PETALS[rarity],
		scale = SCALES[rarity],
		glow = idx >= 4,
		particles = idx >= 3,
		halo = idx >= 4,
		orbs = if rarity == "mythic" then 3 else 0,
		material = MATERIALS[rarity],
		rainbow = false,
		frosted = false,
		mutated = false,
	}

	local has: { [string]: boolean } = {}
	for _, m in mutations do
		has[m] = true
	end

	if has.golden then
		look.primary = copy(GOLD)
		look.material = "Foil"
		look.mutated = true
		look.glow = true
	end
	if has.frozen then
		look.primary = copy(FROST_PRIMARY)
		look.secondary = copy(FROST_SECONDARY)
		look.material = "Ice"
		look.frosted = true
		look.mutated = true
	end
	if has.rainbow then
		look.rainbow = true
		look.mutated = true
		look.glow = true
	end
	if has.giant then
		look.scale *= 1.6
	end
	return look
end

return PlantLook
