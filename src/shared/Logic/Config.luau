--!strict
-- Configuration et catalogue du jeu. Aucune API Roblox ici.

export type Biome = { id: string, name: string, minDistance: number, baseIncome: number }
export type Rarity = { id: string, weight: number, mult: number, maturity: number }
export type Mutation = { name: string, mult: number }
export type Plant = { id: string, name: string, biome: string, rarity: string }
export type WeatherEntry = { id: string, weight: number }

local Config = {}

Config.Biomes = {
	{ id = "prairie", name = "Meadow", minDistance = 0, baseIncome = 1 },
	{ id = "verger", name = "Orchard", minDistance = 100, baseIncome = 5 },
	{ id = "desert", name = "Desert", minDistance = 500, baseIncome = 25 },
	{ id = "marais", name = "Swamp", minDistance = 2000, baseIncome = 120 },
	{ id = "montagne", name = "Mountain", minDistance = 10000, baseIncome = 600 },
	{ id = "glacier", name = "Glacier", minDistance = 50000, baseIncome = 3000 },
	{ id = "volcan", name = "Volcano", minDistance = 250000, baseIncome = 15000 },
	{ id = "ciel", name = "Sky", minDistance = 1000000, baseIncome = 80000 },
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
	golden = { name = "Golden", mult = 2 },
	giant = { name = "Giant", mult = 3 },
	frozen = { name = "Frozen", mult = 5 },
	rainbow = { name = "Rainbow", mult = 10 },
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
	prairie = { "Rocket Daisy", "Spring Clover", "Firecracker Poppy", "Comet Sunflower", "Astral Dandelion" },
	verger = { "Dwarf Apple Tree", "Drum Cherry Tree", "Lantern Pear Tree", "Golden Peach Tree", "Royal Quince" },
	desert = { "Lantern Cactus", "Mirror Aloe", "Mirage Fig", "Hourglass Palm", "Sun Agave" },
	marais = { "Bubble Lily Pad", "Flute Reed", "Glowbug Moss", "Misty Willow", "Ghost Lotus" },
	montagne = { "Peak Edelweiss", "Echo Gentian", "Avalanche Fir", "Thunder Rhododendron", "Summit Bloom" },
	glacier = { "Frost Lichen", "Crystal Saxifrage", "Needle Pine", "Iceberg Rose", "Aurora Fern" },
	volcan = { "Ash Fern", "Ember Bamboo", "Magma Orchid", "Lava Palm", "Phoenix Flower" },
	ciel = { "Cloudlet Bloom", "Rainbow Vine", "Lightning Orchid", "Floating Oak", "Starry Lotus" },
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
		coins2x = 2110776737,
		strength2x = 2110738712,
		autoThrow = 2110478752,
		slots6 = 2109785618,
		vip = 2108712603,
		superLuck = 2110910701,
		seasonPass = 2109551716,
	},
	Products = {
		starter = 3739530532,
		luck15 = 3739530734,
		instantGrow = 3739530939,
		forceWeather = 3739531465,
		coins25 = 3739531611,
		coins99 = 3739531771,
		coins299 = 3739531876,
		coins999 = 3739531968,
		mysterySeed = 3739532084,
		boost3x = 3739532179,
		mysteryTriple = 3739532290,
		seasonSkip = 3739532380,
		wheelSpin = 3739532448,
	},
	Prices = {
		coins2x = 99,
		strength2x = 149,
		autoThrow = 199,
		slots6 = 249,
		vip = 399,
		superLuck = 1199,
		seasonPass = 499,
		starter = 49,
		luck15 = 39,
		instantGrow = 19,
		forceWeather = 99,
		coins25 = 25,
		coins99 = 99,
		coins299 = 299,
		coins999 = 999,
		mysterySeed = 29,
		boost3x = 49,
		mysteryTriple = 79,
		seasonSkip = 99,
		wheelSpin = 25,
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
	BOOST3X_SECONDS = 600, -- boost « pièces x3 » : 10 min, cumulable
}

-- Pass Saison : 20 paliers, piste gratuite + piste premium (gamepass seasonPass).
-- Palier n = FIRST_TIER_XP + STEP_XP·(n−1) XP en plus du précédent. Saison de LENGTH secondes à partir de START.
-- Récompenses (Reward) : coins { seconds, floor } = max(floor, revenu/s × seconds) ; seed { rarity } = graine du
-- meilleur biome atteint ; luck { seconds } = chance x2 ; golden = prochaine plante plantée Dorée ; title.
-- Les listes Free / Premium (index = palier) sont construites ci-dessous : tout est réglable ici.
Config.Season = {
	START = 1796083200, -- 2026-12-01 00:00 UTC
	LENGTH = 28 * 86400,
	TIERS = 20,
	FIRST_TIER_XP = 40,
	STEP_XP = 10,
	XP_THROW = 1,
	XP_PLANT = 3,
	PLANT_XP_DAILY_CAP = 300, -- XP de plantation maximal par jour (filet anti-boucle Planter / Retirer)
	XP_QUEST = 25,
	SKIP_TIERS = 5, -- produit seasonSkip : +5 paliers
	SKIP_FALLBACK = { seconds = 600, floor = 1000 }, -- par palier non donné (proche du 20) : pièces = max(floor, revenu/s x seconds)
	GOLDEN_MUTATION = "golden",
	TITLE_TIER = 10, -- palier premium qui offre le titre « Jardinier de saison »
	TITLE = "Season Gardener",
	LUCK_SECONDS = 900,
} :: { [string]: any }

do
	local free = {}
	local premium = {}
	for tier = 1, Config.Season.TIERS do
		-- Gratuit : pièces, graine rare/épique aux paliers 5·10·15, chance x2 aux paliers 4·8·12·16·20.
		if tier == 5 or tier == 10 then
			free[tier] = { kind = "seed", rarity = "rare" }
		elseif tier == 15 then
			free[tier] = { kind = "seed", rarity = "epic" }
		elseif tier % 4 == 0 then
			free[tier] = { kind = "luck", seconds = Config.Season.LUCK_SECONDS }
		else
			free[tier] = { kind = "coins", seconds = 90 + 30 * tier, floor = 100 + 50 * tier }
		end
		-- Premium : plus de pièces, graines épiques/légendaires, Dorée garantie, titre, graine mythique au 20.
		if tier == 20 then
			premium[tier] = { kind = "seed", rarity = "mythic" }
		elseif tier == Config.Season.TITLE_TIER then
			premium[tier] = { kind = "title" }
		elseif tier % 5 == 0 then
			premium[tier] = { kind = "golden" }
		elseif tier == 12 or tier == 16 or tier == 18 then
			premium[tier] = { kind = "seed", rarity = "legendary" }
		elseif tier % 3 == 0 then
			premium[tier] = { kind = "seed", rarity = "epic" }
		else
			premium[tier] = { kind = "coins", seconds = 240 + 60 * tier, floor = 300 + 100 * tier }
		end
	end
	Config.Season.Free = free
	Config.Season.Premium = premium
end

-- Roue de la chance : 8 cases (l'ordre = l'ordre autour de la roue, à partir du haut, dans le sens horaire).
-- Un tour gratuit par jour (jour UTC) + un tour à chaque nouveau biome atteint ; tours en plus : produit wheelSpin.
-- Récompenses (kind) : coins { seconds, floor } = max(floor, revenu/s x seconds) ; seed { rarity } = graine du meilleur
-- biome atteint (sac plein : sa valeur de vente en pièces) ; luck { seconds } = chance x2 ; boost3x { seconds } = pièces x3 ;
-- golden = prochaine plante plantée Dorée. Les poids font 100 : weight = pourcentage.
Config.Wheel = {
	COOLDOWN = 3, -- secondes entre deux tours (inférieur à l'animation client de 3,5 s : un second tour juste après l'arrêt passe)
	SEGMENTS = {
		{ id = "coins_small", kind = "coins", weight = 24, seconds = 120, floor = 150 },
		{ id = "golden", kind = "golden", weight = 12 },
		{ id = "luck", kind = "luck", weight = 13, seconds = 900 },
		{ id = "seed_legendary", kind = "seed", weight = 6, rarity = "legendary" },
		{ id = "coins_big", kind = "coins", weight = 14, seconds = 600, floor = 800 },
		{ id = "seed_epic", kind = "seed", weight = 17, rarity = "epic" },
		{ id = "boost3x", kind = "boost3x", weight = 12, seconds = 600 },
		{ id = "seed_mythic", kind = "seed", weight = 2, rarity = "mythic" },
	},
} :: { [string]: any }

return Config
