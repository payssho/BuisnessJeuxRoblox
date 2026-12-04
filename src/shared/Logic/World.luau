--!strict
-- Géométrie et textes de la carte (biomes, parcelles, éclairage). Aucune API Roblox ici :
-- positions en { x, z } (studs, 1 m = 1 stud), couleurs en { r, g, b } 0-255.

local Config = require("./Config")
local Format = require("./Format")

export type XZ = { x: number, z: number }
export type RGB = { number }
export type LightingPreset = {
	brightness: number,
	clockTime: number,
	ambient: RGB,
	outdoorAmbient: RGB,
	atmosphereDensity: number,
	atmosphereHaze: number,
	atmosphereColor: RGB,
	tint: RGB,
	saturation: number,
	contrast: number,
	lightning: boolean,
}
export type PlantVisual = { scale: number, transparency: number, neon: boolean, ready: boolean }

local World = {}

World.PLOT_COUNT = 6
World.PAD_COLUMNS = 6 -- le long de X
World.PAD_ROWS = 5 -- le long de Z (30 emplacements : 24 achetables + 6 du pass « +6 cases »)
World.PAD_SPACING = 5 -- le long de X
World.PAD_SPACING_Z = 4.5 -- plus serré en Z pour que 5 rangées tiennent entre deux parcelles (27 studs)
World.PAD_SIZE = 4
World.PLOT_SIZE_X = World.PAD_COLUMNS * World.PAD_SPACING + 4 -- 34
World.PLOT_SIZE_Z = World.PAD_ROWS * World.PAD_SPACING_Z + 4 -- 26,5
World.PLOT_CENTER_X = 30 -- distance au couloir central
World.PLOT_ROWS_Z = { -15, -42, -69 } -- 3 parcelles par côté, derrière le spawn
World.COIN_WINDOW = 5 -- secondes entre deux bulles « +N »

-- Les 8 biomes sont des bandes du couloir, à échelle visuelle (160 studs par biome, sauf la Prairie).
World.BUILT_BIOMES = {
	{ id = "prairie", from = 0, to = 100 },
	{ id = "verger", from = 100, to = 260 },
	{ id = "desert", from = 260, to = 420 },
	{ id = "marais", from = 420, to = 580 },
	{ id = "montagne", from = 580, to = 740 },
	{ id = "glacier", from = 740, to = 900 },
	{ id = "volcan", from = 900, to = 1060 },
	{ id = "ciel", from = 1060, to = 1220 },
}

World.LANE_LENGTH = 1220 -- fin de la dernière bande
World.MAX_DISTANCE = 5000000 -- distance qui atterrit tout au bout du Ciel
World.LANE_END_MARGIN = 10 -- l'atterrissage reste à 10 studs avant la fin du Ciel

-- Bande { from, to } (studs en Z) d'un biome.
function World.bandOf(biomeId: string): { from: number, to: number }
	for _, band in World.BUILT_BIOMES do
		if band.id == biomeId then
			return { from = band.from, to = band.to }
		end
	end
	error(`biome inconnu : {biomeId}`)
end

-- Position Z (studs) d'une distance réelle (m). Prairie et Verger : linéaire (1 m = 1 stud dans la Prairie) ;
-- ensuite, échelle log dans la bande de chaque biome, entre son minDistance et celui du suivant
-- (le Ciel va jusqu'à MAX_DISTANCE et s'arrête LANE_END_MARGIN avant la fin). NaN et négatif valent 0.
function World.zForDistance(distance: number): number
	local d = if distance == distance then math.clamp(distance, 0, World.MAX_DISTANCE) else 0
	local count = #Config.Biomes
	for i = count, 1, -1 do
		local biome = Config.Biomes[i]
		if d >= biome.minDistance then
			local band = World.BUILT_BIOMES[i]
			local nextMin = if i < count then Config.Biomes[i + 1].minDistance else World.MAX_DISTANCE
			local zTo = if i < count then band.to else band.to - World.LANE_END_MARGIN
			local frac
			if i <= 2 then
				frac = (d - biome.minDistance) / (nextMin - biome.minDistance)
			else
				frac = math.log(d / biome.minDistance) / math.log(nextMin / biome.minDistance)
			end
			return band.from + (zTo - band.from) * math.clamp(frac, 0, 1)
		end
	end
	return 0
end

-- Point d'atterrissage visuel d'un lancer. Le lancer part toujours vers +Z (le couloir), quelle que soit
-- l'orientation du joueur. far = au-delà du Verger (distance réelle comprimée).
World.LANE_HALF_WIDTH = 20
World.LANDING_MARGIN = 4
World.LANDING_MIN_Z = 6

function World.landingPoint(fromX: number, distance: number): { x: number, z: number, far: boolean }
	local half = World.LANE_HALF_WIDTH - World.LANDING_MARGIN
	local x = if fromX == fromX then math.clamp(fromX, -half, half) else 0
	local d = if distance == distance then math.max(distance, 0) else 0
	local z = math.max(World.zForDistance(d), World.LANDING_MIN_Z)
	return { x = x, z = z, far = d >= Config.Biomes[3].minDistance }
end

World.BiomeColors = {
	prairie = { 112, 178, 84 },
	verger = { 74, 138, 62 },
	desert = { 226, 196, 128 },
	marais = { 70, 100, 70 },
	montagne = { 135, 130, 125 },
	glacier = { 185, 225, 245 },
	volcan = { 205, 75, 35 },
	ciel = { 140, 195, 255 },
} :: { [string]: RGB }

World.RarityColors = {
	common = { 150, 185, 135 },
	rare = { 70, 140, 255 },
	epic = { 170, 80, 230 },
	legendary = { 255, 200, 40 },
	mythic = { 255, 90, 200 },
} :: { [string]: RGB }

-- Centre de la parcelle `index` (1..6) : impaires à gauche (-X), paires à droite (+X).
function World.plotCenter(index: number): XZ
	assert(index >= 1 and index <= World.PLOT_COUNT and index % 1 == 0, "index de parcelle invalide")
	local side = if index % 2 == 1 then -1 else 1
	local row = (index + 1) // 2
	return { x = side * World.PLOT_CENTER_X, z = World.PLOT_ROWS_Z[row] }
end

-- Décalage de l'emplacement `slot` (1..30) par rapport au centre de sa parcelle.
-- Rangée 1 côté couloir de lancer (+Z), colonnes de -X vers +X.
function World.padOffset(slot: number): XZ
	assert(slot >= 1 and slot <= Config.MAX_TOTAL_SLOTS and slot % 1 == 0, "emplacement invalide")
	local col = (slot - 1) % World.PAD_COLUMNS
	local row = (slot - 1) // World.PAD_COLUMNS
	return {
		x = (col - (World.PAD_COLUMNS - 1) / 2) * World.PAD_SPACING,
		z = ((World.PAD_ROWS - 1) / 2 - row) * World.PAD_SPACING_Z,
	}
end

-- "0 m", "100 m", "2 km", "1 000 km" (distances en mètres).
function World.distanceLabel(meters: number): string
	if meters < 1000 then
		return `{math.floor(meters)} m`
	end
	local km = math.floor(meters / 1000)
	local text = tostring(km)
	if km >= 1000 then
		-- Espace des milliers à la française.
		text = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1 ")))
		text = string.gsub(text, "^ ", "")
	end
	return `{text} km`
end

function World.signText(biome: Config.Biome): string
	return `{biome.name} — {World.distanceLabel(biome.minDistance)}`
end

-- Texte de la bulle de revenu ; nil si rien à afficher.
function World.coinPopupText(delta: number): string?
	if delta ~= delta or delta < 1 then
		return nil
	end
	return "+" .. Format.number(delta)
end

-- title : titre du pass Saison (deuxième ligne), nil = aucun.
function World.ownerSignText(displayName: string?, title: string?): string
	if displayName == nil or displayName == "" then
		return "Parcelle libre"
	end
	if title ~= nil and title ~= "" then
		return `Jardin de {displayName}\n{title}`
	end
	return `Jardin de {displayName}`
end

-- Apparence d'une plante : petite et translucide tant qu'elle pousse, néon pour légendaire et mythique.
function World.plantVisual(plant: { id: string, readyAt: number }, now: number): PlantVisual
	local def = Config.Plants[plant.id]
	local rarity = if def then def.rarity else "common"
	local ready = plant.readyAt <= now
	return {
		scale = if ready then 1 else 0.55,
		transparency = if ready then 0 else 0.45,
		neon = rarity == "legendary" or rarity == "mythic",
		ready = ready,
	}
end

-- Empreinte d'un jardin pour savoir s'il faut redessiner (plantes, mutations, maturité, emplacements).
function World.gardenSignature(garden: { { id: string, mutations: { string }, readyAt: number } }, slots: number, now: number): string
	local parts = { tostring(slots) }
	for _, plant in garden do
		local ready = if plant.readyAt <= now then "1" else "0"
		table.insert(parts, `{plant.id}:{ready}:{table.concat(plant.mutations, ",")}`)
	end
	return table.concat(parts, "|")
end

local SUNNY: LightingPreset = {
	brightness = 3,
	clockTime = 14,
	ambient = { 110, 110, 110 },
	outdoorAmbient = { 140, 140, 140 },
	atmosphereDensity = 0.25,
	atmosphereHaze = 0.5,
	atmosphereColor = { 200, 220, 255 },
	tint = { 255, 250, 240 },
	saturation = 0.1,
	contrast = 0.05,
	lightning = false,
}

World.Lighting = {
	sunny = SUNNY,
	rain = {
		brightness = 1.6,
		clockTime = 14,
		ambient = { 85, 90, 100 },
		outdoorAmbient = { 95, 100, 115 },
		atmosphereDensity = 0.38,
		atmosphereHaze = 2,
		atmosphereColor = { 150, 160, 175 },
		tint = { 215, 225, 240 },
		saturation = -0.15,
		contrast = 0,
		lightning = false,
	},
	snow = {
		brightness = 2.4,
		clockTime = 13,
		ambient = { 120, 130, 150 },
		outdoorAmbient = { 160, 175, 200 },
		atmosphereDensity = 0.35,
		atmosphereHaze = 1.5,
		atmosphereColor = { 220, 235, 255 },
		tint = { 220, 235, 255 },
		saturation = -0.1,
		contrast = 0,
		lightning = false,
	},
	storm = {
		brightness = 0.8,
		clockTime = 17.5,
		ambient = { 60, 60, 80 },
		outdoorAmbient = { 70, 70, 95 },
		atmosphereDensity = 0.45,
		atmosphereHaze = 2.5,
		atmosphereColor = { 100, 100, 125 },
		tint = { 190, 190, 220 },
		saturation = -0.3,
		contrast = 0.15,
		lightning = true,
	},
	aurora = {
		brightness = 1,
		clockTime = 21,
		ambient = { 70, 80, 110 },
		outdoorAmbient = { 90, 110, 140 },
		atmosphereDensity = 0.3,
		atmosphereHaze = 1,
		atmosphereColor = { 120, 220, 190 },
		tint = { 200, 255, 225 },
		saturation = 0.25,
		contrast = 0.1,
		lightning = false,
	},
} :: { [string]: LightingPreset }

-- Préréglage d'éclairage d'une météo (ensoleillé si inconnue).
function World.lightingFor(weather: any): LightingPreset
	if type(weather) == "string" and World.Lighting[weather] then
		return World.Lighting[weather]
	end
	return SUNNY
end

return World
