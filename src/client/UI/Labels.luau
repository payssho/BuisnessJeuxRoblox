--!strict
-- Textes français de l'interface (raretés, météo, messages d'erreur).

local Labels = {}

Labels.Rarity = {
	common = "Commune",
	rare = "Rare",
	epic = "Épique",
	legendary = "Légendaire",
	mythic = "Mythique",
} :: { [string]: string }

Labels.Weather = {
	sunny = "Ensoleillé",
	rain = "Pluie",
	snow = "Neige",
	storm = "Orage",
	aurora = "Aurore",
} :: { [string]: string }

-- Erreurs générales (hors lancer). bag_full est affiché par ThrowController.
Labels.Error = {
	garden_full = "Jardin plein",
	not_enough_coins = "Pas assez de pièces",
	max_slots = "Maximum de cases atteint",
	server_full = "Trop de plantes sur ce serveur",
	no_item = "Rien à planter",
	quest_not_ready = "Quête pas encore terminée",
	quest_claimed = "Récompense déjà réclamée",
	daily_claimed = "Cadeau déjà récupéré",
	bag_full_daily = "Sac plein : pièces à la place",
	bag_full_auto = "Sac plein : lancer auto en pause",
	season_bag_full = "Sac plein : libère une place pour réclamer",
	season_not_reached = "Palier pas encore atteint",
	season_claimed = "Récompense déjà réclamée",
	season_no_premium = "Piste premium verrouillée",
	season_bad_tier = "Palier invalide",
	season_bad_track = "Piste invalide",
	wheel_no_spin = "Pas de tour de roue disponible",
	paid_random_restricted = "Achat indisponible pour ton compte",
	rebirth_not_ready = "Pas assez de pièces pour renaître",
} :: { [string]: string }

-- Vente (sac) et retrait (jardin).
Labels.Garden = {
	sell = "Vendre %s",
	uproot = "Retirer",
	sold = "Vendu : +%s pièces",
	uprooted = "%s remise dans le sac",
	replaced = "%s remplacée, retour au sac",
	nothingGrowing = "Rien ne pousse",
}

-- Réponses à un code promo refusé.
Labels.Code = {
	unknown = "Code inconnu",
	used = "Code déjà utilisé",
	expired = "Code expiré",
	cooldown = "Patiente un instant",
} :: { [string]: string }

-- Intitulés des quêtes (n = objectif déjà mis en forme).
Labels.Quest = {
	throw = "Lance %s graines",
	harvest = "Récolte %s plantes",
	plantRare = "Plante %s plante rare ou mieux",
	earn = "Gagne %s pièces",
} :: { [string]: string }

Labels.Menu = {
	quests = "Quêtes",
	daily = "Cadeau",
	shop = "Boutique",
	season = "Pass",
	wheel = "Roue",
	rebirth = "Renaissance",
}

-- Boutique : nom et effet de chaque pass / produit (clés de Config.Monetization).
Labels.Shop = {
	title = "Boutique",
	tabs = { passes = "Passes", boosts = "Boosts", coins = "Pièces" },
	buy = "Acheter",
	owned = "Possédé",
	soon = "Bientôt",
	studioTest = "Tester (Studio)",
	price = "R$ %s",
	offerTag = "Offre de départ",
	luckActive = "Chance x2 active : encore %s",
	coinsAmount = "+%s pièces",
	auto = "Auto : %s",
	on = "ON",
	off = "OFF",
	vip = "VIP",
	items = {
		coins2x = { name = "x2 Pièces", effect = "Tes plantes rapportent deux fois plus, pour toujours" },
		strength2x = { name = "x2 Force", effect = "Tes lancers vont deux fois plus loin" },
		autoThrow = { name = "Lancer auto", effect = "Un lancer automatique toutes les 2 s (bouton Auto)" },
		slots6 = { name = "+6 cases", effect = "6 cases de jardin en plus (jusqu'à 30)" },
		vip = { name = "VIP", effect = "+20 % de chance de rareté et badge VIP", effectNoLuck = "Badge VIP" },
		superLuck = { name = "Super Chance", effect = "Chance de rareté x2, pour toujours" },
		seasonPass = { name = "Pass Saison", effect = "Piste premium : plus de pièces, graines rares, Dorée garantie, titre" },
		starter = { name = "Pack de départ", effect = "Pièces, une graine épique et 30 min de chance x2", effectNoLuck = "Pièces et une graine épique" },
		luck15 = { name = "Boost chance 15 min", effect = "Chance de rareté x2 pendant 15 min (cumulable)" },
		instantGrow = { name = "Pousse instantanée", effect = "Toutes les plantes du jardin mûrissent tout de suite" },
		forceWeather = { name = "Météo forcée", effect = "Un orage pour tout le serveur, ton nom affiché" },
		mysterySeed = { name = "Graine mystère", effect = "Une graine de ta zone, tirée avec une chance x2" },
		boost3x = { name = "Pièces x3 · 10 min", effect = "Revenu x3 pendant 10 min, cumulable avec le x2" },
		mysteryTriple = { name = "3 graines mystère", effect = "Trois graines de ta zone, tirées avec une chance x2" },
		seasonSkip = { name = "Saut de saison", effect = "+5 paliers de Pass Saison tout de suite" },
		wheelSpin = { name = "Tour de roue", effect = "Un tour de la roue de la chance en plus" },
		coins25 = { name = "Bourse de pièces", effect = "Au moins 5 min de revenu" },
		coins99 = { name = "Sac de pièces", effect = "Au moins 25 min de revenu" },
		coins299 = { name = "Coffre de pièces", effect = "Au moins 1 h 30 de revenu" },
		coins999 = { name = "Trésor de pièces", effect = "Au moins 6 h de revenu" },
	} :: { [string]: { name: string, effect: string, effectNoLuck: string? } },
	-- Toast « purchase » (merci !).
	thanks = "Merci ! %s",
	gotPass = "Pass activé : %s",
	gotCoins = "+%s pièces",
	gotSeed = "%s ajoutée au sac",
	gotLuck = "Chance x2 pendant %s",
	gotGrow = "%d plante(s) mûres",
	gotWeather = "Orage lancé !",
	gotSeeds = "%d graines ajoutées au sac",
	gotSeedsCoins = "%d graine(s) au sac, +%s pièces (sac plein)",
	gotBoost3x = "Pièces x3 pendant %s",
	gotSkip = "+%d paliers de saison (palier %d)",
	gotSkipCoins = " · +%s pièces pour les paliers manquants",
	boost3xActive = "Pièces x3 active : encore %s",
	seasonMax = "Palier max",
	odds = "Probabilités : %s",
	oddsMystery = "Probabilités avec ta chance actuelle et le x2 de la graine : %s",
	oddsBoost = "Probabilités avec ce boost : %s",
	oddsRounding = " (arrondies à 0,1 %)",
}

-- Pass Saison.
Labels.Season = {
	title = "Pass Saison",
	tier = "Palier %d",
	free = "Gratuit",
	premium = "Premium",
	claim = "Réclamer",
	claimed = "Réclamé",
	locked = "Verrouillé",
	notReached = "À venir",
	unlock = "Débloquer (%s R$)",
	unlocked = "Piste premium débloquée",
	lockedHint = "Débloque la piste premium pour réclamer ses récompenses",
	progress = "Palier %d / %d · %s / %s XP",
	maxed = "Tous les paliers sont atteints !",
	endsIn = "Fin de saison dans %s",
	how = "XP : lancer +%d, planter +%d, quête +%d",
	rewardCoins = "%s de revenu (min. %s)",
	rewardSeed = "Graine %s",
	rewardLuck = "Chance x2 · %s",
	rewardGolden = "Prochaine plante Dorée",
	rewardTitle = "Titre : %s",
	-- Toast à la réclamation.
	gotCoins = "+%s pièces",
	gotSeed = "%s ajoutée au sac",
	gotSeedCoins = "Sac plein : +%s pièces à la place de la graine",
	gotLuck = "Chance x2 pendant %s",
	gotGolden = "Ta prochaine plante sera Dorée !",
	gotGoldenMany = "Tes %d prochaines plantes seront Dorées !",
	gotTitle = "Titre « %s » affiché sur ta parcelle",
}

-- Renaissance : panneau et confirmation en deux temps.
Labels.Rebirth = {
	title = "Renaissance",
	count = "Renaissances faites : %d",
	progress = "%s / %s pièces",
	ready = "Tu peux renaître !",
	lostTitle = "Tu perds",
	lost = "Pièces, niveau de Force, cases du jardin, jardin et sac",
	keptTitle = "Tu gardes",
	kept = "Passes, Pass Saison, roue, quêtes, cadeau du jour, record",
	gainTitle = "Tu gagnes pour toujours",
	gainIncome = "Revenu : x%s  ->  x%s",
	gainStrength = "Force : x%s  ->  x%s",
	gainOther = "+1 tour de roue, +%d XP de saison, titre sur ta parcelle",
	button = "Renaître",
	locked = "Il manque %s pièces",
	confirmTitle = "Sûr de vouloir renaître ?",
	confirmYes = "Oui, je renais",
	confirmNo = "Annuler",
	done = "Renaissance %d ! Revenu x%s, Force x%s",
} :: { [string]: string }

-- Roue de la chance. segments : nom court (sur la roue) et description (liste des probabilités).
Labels.Wheel = {
	title = "Roue de la chance",
	hint = "1 tour gratuit par jour, et 1 de plus à chaque nouveau biome atteint !",
	spinFree = "Tourner (gratuit)",
	spinN = "Tourner (%d)",
	buy = "Tour en plus (%s R$)",
	soon = "Tour en plus : bientôt",
	tomorrow = "Reviens demain pour un tour gratuit",
	unavailable = "Achat indisponible",
	spinning = "La roue tourne…",
	spinsLine = "Tours disponibles : %d",
	oddsTitle = "Probabilités",
	newBiome = "Nouveau biome : %s ! Un tour de roue offert",
	won = "Gagné : %s",
	gotCoins = "+%s pièces",
	gotSeed = "%s ajoutée au sac",
	gotSeedCoins = "Sac plein : +%s pièces à la place de la graine",
	gotLuck = "Chance x2 pendant %s",
	gotBoost3x = "Pièces x3 pendant %s",
	gotGolden = "Ta prochaine plante sera Dorée !",
	gotGoldenMany = "Tes %d prochaines plantes seront Dorées !",
	segments = {
		coins_small = { name = "Pièces", desc = "Pièces (2 min de revenu)" },
		luck = { name = "Chance x2", desc = "Chance x2 · 15 min" },
		coins_big = { name = "Gros lot", desc = "Pièces (10 min de revenu)" },
		boost3x = { name = "Pièces x3", desc = "Pièces x3 · 10 min" },
		seed_epic = { name = "Épique", desc = "Graine Épique" },
		golden = { name = "Dorée", desc = "Prochaine plante Dorée" },
		seed_legendary = { name = "Légendaire", desc = "Graine Légendaire" },
		seed_mythic = { name = "Mythique", desc = "Graine Mythique" },
	} :: { [string]: { name: string, desc: string } },
}

Labels.Daily = {
	title = "Cadeau du jour",
	day = "Jour %d",
	legendary = "Graine légendaire",
	claim = "Récupérer",
	claimed = "Reviens demain !",
	today = "Aujourd'hui",
	done = "Récupéré",
	hint = "Reviens chaque jour : le 7e jour offre une graine légendaire !",
	rewardCoins = "Jour %d : +%s pièces",
	rewardPlant = "Jour %d : %s !",
}

Labels.Quests = {
	title = "Quêtes du jour",
	claim = "Réclamer",
	claimed = "Réclamée",
	inProgress = "En cours",
	reward = "Récompense : %s pièces",
	codePlaceholder = "Code cadeau",
	codeButton = "Valider",
	codeOk = "Code accepté : +%s pièces",
	empty = "Les quêtes arrivent…",
}

-- Accueil : seul texte, facultatif (la main mime le geste).
Labels.Onboarding = {
	hint = "Maintiens puis relâche",
}

Labels.Welcome = {
	title = "Bon retour !",
	body = "Pendant ton absence, tes plantes ont produit %s pièces",
	away = "Absent pendant %s (8 h max comptées)",
	ok = "OK",
}

return Labels
