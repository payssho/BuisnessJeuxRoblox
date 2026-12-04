--!strict
-- Modèle de données joueur : gabarit et réconciliation des profils anciens. Aucune API Roblox ici.

local Config = require("./Config")
local Economy = require("./Economy")

export type Profile = {
	coins: number,
	strengthLevel: number,
	slots: number,
	bag: { string },
	garden: { Economy.PlantState },
	daily: { streak: number, lastClaimDay: number? },
	quests: { [string]: any },
	questDay: number,
	lastSeen: number,
	receipts: { ids: { [string]: boolean }, order: { string } },
	starterPackBought: boolean,
	luckBoostUntil: number,
	paidLuckUntil: number, -- fin de la chance x2 achetée en Robux (boost 15 min, pack de départ) : ignorée si objets aléatoires payants restreints
	stats: { throws: number, harvests: number },
	codes: { [string]: boolean },
	maxDistance: number,
	firstJoin: number,
	onboarding: { step: number },
	season: { id: number, xp: number, free: { [string]: boolean }, premium: { [string]: boolean } },
	goldenPending: number, -- nombre de prochaines plantes qui seront Dorées (récompenses du pass / roue, cumulables)
	plantXp: { day: number, xp: number }, -- XP de plantation du jour (plafond Config.Season.PLANT_XP_DAILY_CAP)
	coinsBoostUntil: number, -- fin du boost « pièces x3 » (unix)
	rebirths: number, -- Renaissances faites (Logic/Rebirth)
	wheel: { lastFreeDay: number, bonusSpins: number, biomesSeen: { [string]: boolean } }, -- Logic/Wheel
}

local Data = {}

-- Nouvelle table à chaque appel : aucune table imbriquée n'est partagée.
function Data.template(): Profile
	return {
		coins = 0,
		strengthLevel = 0,
		slots = Config.START_SLOTS,
		bag = {},
		garden = {},
		daily = { streak = 0, lastClaimDay = nil },
		quests = {},
		questDay = -1,
		lastSeen = 0,
		receipts = { ids = {}, order = {} },
		starterPackBought = false,
		luckBoostUntil = 0,
		paidLuckUntil = 0,
		stats = { throws = 0, harvests = 0 },
		codes = {},
		maxDistance = 0,
		firstJoin = 0, -- horodatage unix de la première connexion (posé au premier chargement)
		onboarding = { step = 0 }, -- dernière étape validée de l'entonnoir d'accueil (Logic/Onboarding)
		season = { id = 0, xp = 0, free = {}, premium = {} }, -- Logic/Season.reconcile le remet à zéro à chaque nouvelle saison
		goldenPending = 0,
		plantXp = { day = -1, xp = 0 },
		coinsBoostUntil = 0,
		rebirths = 0,
		wheel = { lastFreeDay = -1, bonusSpins = 0, biomesSeen = {} }, -- jour du dernier tour gratuit, tours en réserve, biomes déjà fêtés
	}
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end

-- Fusionne `saved` sur `default` : garde l'existant, complète le manquant.
-- Un sous-champ du gabarit qui est une table doit rester une table.
local function merge(default: any, saved: any): any
	local out = {}
	for k, v in saved do
		out[k] = deepCopy(v)
	end
	for k, d in default do
		local s = saved[k]
		if type(d) == "table" and next(d) ~= nil then
			if type(s) == "table" then
				out[k] = merge(d, s)
			else
				out[k] = deepCopy(d)
			end
		elseif s == nil then
			out[k] = deepCopy(d)
		elseif type(d) == "table" and type(s) ~= "table" then
			out[k] = deepCopy(d)
		end
	end
	return out
end

function Data.reconcile(saved: any): Profile
	if type(saved) ~= "table" then
		return Data.template()
	end
	local out = merge(Data.template(), saved)
	-- Ancien profil : le booléen nextGolden devient un compteur.
	if saved.nextGolden == true and out.goldenPending == 0 then
		out.goldenPending = 1
	end
	(out :: any).nextGolden = nil
	return out
end

return Data
