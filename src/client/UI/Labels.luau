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
} :: { [string]: string }

return Labels
