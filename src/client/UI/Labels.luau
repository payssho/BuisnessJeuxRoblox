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
} :: { [string]: string }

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

Labels.Welcome = {
	title = "Bon retour !",
	body = "Pendant ton absence, tes plantes ont produit %s pièces",
	away = "Absent pendant %s (8 h max comptées)",
	ok = "OK",
}

return Labels
