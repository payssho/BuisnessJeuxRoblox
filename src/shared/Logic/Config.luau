--!strict
-- Configuration et catalogue du jeu. Aucune API Roblox ici.

export type Biome = { id: string, name: string, minDistance: number, baseIncome: number }
export type Rarity = { id: string, weight: number, mult: number, maturity: number }
export type Mutation = { name: string, mult: number }
export type Plant = { id: string, name: string, biome: string, rarity: string }
export type WeatherEntry = { id: string, weight: number }

local Config = {}

Config.Biomes = {
	{ id = "prairie", name = "Prairie", minDistance = 0, baseIncome = 1 },
	{ id = "verger", name = "Verger", minDistance = 100, baseIncome = 5 },
	{ id = "desert", name = "Désert", minDistance = 500, baseIncome = 25 },
	{ id = "marais", name = "Marais", minDistance = 2000, baseIncome = 120 },
	{ id = "montagne", name = "Montagne", minDistance = 10000, baseIncome = 600 },
	{ id = "glacier", name = "Glacier", minDistance = 50000, baseIncome = 3000 },
	{ id = "volcan", name = "Volcan", minDistance = 250000, baseIncome = 15000 },
	{ id = "ciel", name = "Ciel", minDistance = 1000000, baseIncome = 80000 },
} :: { Biome }

-- maturity en secondes
Config.Rarities = {
	{ id = "common", weight = 60, mult = 1, maturity = 0 },
	{ id = "rare", weight = 25, mult = 3, maturity = 0 },
	{ id = "epic", weight = 10, mult = 10, maturity = 300 },
	{ id = "legendary", weight = 4, mult = 40, maturity = 1800 },
	{ id = "mythic", weight = 1, mult = 200, maturity = 7200 },
} :: { Rarity }

Config.Mutations = {
	golden = { name = "Dorée", mult = 2 },
	giant = { name = "Géante", mult = 3 },
	frozen = { name = "Givrée", mult = 5 },
	rainbow = { name = "Arc-en-ciel", mult = 10 },
} :: { [string]: Mutation }

Config.Weather = {
	{ id = "sunny", weight = 40 },
	{ id = "rain", weight = 25 },
	{ id = "snow", weight = 15 },
	{ id = "storm", weight = 15 },
	{ id = "aurora", weight = 5 },
} :: { WeatherEntry }

-- Noms par biome, dans l'ordre des raretés (common, rare, epic, legendary, mythic).
local PLANT_NAMES: { [string]: { string } } = {
	prairie = { "Pâquerette-fusée", "Trèfle-ressort", "Coquelicot-pétard", "Tournesol-comète", "Pissenlit-astral" },
	verger = { "Pommier-nain", "Cerisier-tambour", "Poirier-lanterne", "Pêcher-doré", "Cognassier-royal" },
	desert = { "Cactus-lanterne", "Aloès-miroir", "Figuier-mirage", "Palmier-sablier", "Agave-soleil" },
	marais = { "Nénuphar-bulle", "Roseau-flûte", "Mousse-luciole", "Saule-brumeux", "Lotus-spectre" },
	montagne = { "Edelweiss-pic", "Gentiane-écho", "Sapin-avalanche", "Rhododendron-tonnerre", "Génépi-cime" },
	glacier = { "Lichen-givre", "Saxifrage-cristal", "Pin-aiguille", "Rose-banquise", "Fougère-aurore" },
	volcan = { "Fougère-cendre", "Bambou-braise", "Orchidée-magma", "Palmier-lave", "Fleur-phénix" },
	ciel = { "Nuagette-fleurie", "Liane-arc", "Orchidée-éclair", "Chêne-flottant", "Lotus-étoilé" },
}

local plants: { [string]: Plant } = {}
for _, biome in Config.Biomes do
	local names = PLANT_NAMES[biome.id]
	for i, rarity in Config.Rarities do
		local id = biome.id .. "_" .. rarity.id
		plants[id] = { id = id, name = names[i], biome = biome.id, rarity = rarity.id }
	end
end
Config.Plants = plants

Config.THROW_COOLDOWN = 0.6
Config.OFFLINE_CAP = 8 * 3600
Config.OFFLINE_RATE = 0.5
Config.START_SLOTS = 6
Config.MAX_SLOTS = 24
Config.WEATHER_PERIOD = 600
Config.MAX_PLANTS_PER_SERVER = 300
Config.GIANT_CHANCE = 0.05 -- chance qu'une plante devienne Géante au moment où elle est plantée

-- Groupe Roblox du jeu pour le bonus de groupe (+5 %). 0 = désactivé (aucun appel à IsInGroup).
Config.GROUP_ID = 0

-- Décalage d'horloge en secondes, appliqué UNIQUEMENT dans Studio (quotidien, quêtes, hors-ligne).
-- ATTENTION : remettre à 0 avant de publier (ignoré en ligne, mais ne pas laisser de valeur de test).
-- Ex. 86400 = on est « demain » ; 3 * 3600 = 3 h d'absence simulée à la connexion.
Config.DEBUG_TIME_OFFSET = 0

-- Pass « +6 cases » : cases en plus de profile.slots (jamais sauvegardées), plafond total.
Config.PASS_SLOT_BONUS = 6
Config.MAX_TOTAL_SLOTS = Config.MAX_SLOTS + Config.PASS_SLOT_BONUS -- 30 emplacements construits par parcelle

-- Pass « Lancer auto » : un lancer à cette charge toutes les AUTO_THROW_PERIOD secondes.
Config.AUTO_THROW_PERIOD = 2
Config.AUTO_THROW_CHARGE = 0.8

-- Pack de départ proposé pendant les STARTER_OFFER_DAYS premiers jours (depuis profile.firstJoin).
Config.STARTER_OFFER_DAYS = 3

-- Achats Robux. Ids à remplir depuis le Creator Dashboard (Jalon 7) : 0 = pas encore créé (bouton « Bientôt »).
-- Prices : prix en Robux affichés si GetProductInfo est indisponible. Aucun achat ne bloque la progression.
Config.Monetization = {
	Passes = {
		coins2x = 0,
		strength2x = 0,
		autoThrow = 0,
		slots6 = 0,
		vip = 0,
		superLuck = 0,
	},
	Products = {
		starter = 0,
		luck15 = 0,
		instantGrow = 0,
		forceWeather = 0,
		coins25 = 0,
		coins99 = 0,
		coins299 = 0,
		coins999 = 0,
		mysterySeed = 0,
	},
	Prices = {
		coins2x = 99,
		strength2x = 149,
		autoThrow = 199,
		slots6 = 249,
		vip = 399,
		superLuck = 1199,
		starter = 49,
		luck15 = 39,
		instantGrow = 19,
		forceWeather = 99,
		coins25 = 25,
		coins99 = 99,
		coins299 = 299,
		coins999 = 999,
		mysterySeed = 29,
	},
	-- Packs de pièces : max(floor, revenu/s × seconds).
	CoinPacks = {
		coins25 = { floor = 250, seconds = 300 },
		coins99 = { floor = 1200, seconds = 1500 },
		coins299 = { floor = 4000, seconds = 5400 },
		coins999 = { floor = 15000, seconds = 21600 },
	},
	STARTER_COINS_FLOOR = 500,
	STARTER_COINS_SECONDS = 600,
	STARTER_LUCK_SECONDS = 1800,
	LUCK_BOOST_SECONDS = 900,
	MYSTERY_LUCK_MULT = 2,
	MYSTERY_FALLBACK_SECONDS = 600, -- sac plein : revenu de la plante × 600 en pièces
}

return Config
