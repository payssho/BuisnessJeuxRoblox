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
		vip = { name = "VIP", effect = "+20 % de chance de rareté et badge VIP" },
		superLuck = { name = "Super Chance", effect = "Chance de rareté x2, pour toujours" },
		starter = { name = "Pack de départ", effect = "Pièces, une graine épique et 30 min de chance x2" },
		luck15 = { name = "Boost chance 15 min", effect = "Chance de rareté x2 pendant 15 min (cumulable)" },
		instantGrow = { name = "Pousse instantanée", effect = "Toutes les plantes du jardin mûrissent tout de suite" },
		forceWeather = { name = "Météo forcée", effect = "Un orage pour tout le serveur, ton nom affiché" },
		mysterySeed = { name = "Graine mystère", effect = "Une graine de ta zone, tirée avec une chance x2" },
		coins25 = { name = "Bourse de pièces", effect = "Au moins 5 min de revenu" },
		coins99 = { name = "Sac de pièces", effect = "Au moins 25 min de revenu" },
		coins299 = { name = "Coffre de pièces", effect = "Au moins 1 h 30 de revenu" },
		coins999 = { name = "Trésor de pièces", effect = "Au moins 6 h de revenu" },
	} :: { [string]: { name: string, effect: string } },
	-- Toast « purchase » (merci !).
	thanks = "Merci ! %s",
	gotPass = "Pass activé : %s",
	gotCoins = "+%s pièces",
	gotSeed = "%s ajoutée au sac",
	gotLuck = "Chance x2 pendant %s",
	gotGrow = "%d plante(s) mûres",
	gotWeather = "Orage lancé !",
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
