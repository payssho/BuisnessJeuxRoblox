--!strict
-- Renaissance : remise à zéro de la progression contre un bonus permanent. Aucune API Roblox ici.
-- n = nombre de renaissances déjà faites.

local Config = require("./Config")

local Rebirth = {}

Rebirth.BASE_COST = 1_000_000
Rebirth.COST_GROWTH = 25
Rebirth.INCOME_PER = 0.5 -- revenu × (1 + 0,5·n)
Rebirth.STRENGTH_PER = 0.15 -- force × (1 + 0,15·n)
Rebirth.BONUS_SPINS = 1 -- tours de roue offerts par renaissance
Rebirth.SEASON_XP = 50 -- XP de saison offerts par renaissance (accordés par RebirthService)
Rebirth.COOLDOWN = 2 -- secondes entre deux demandes (serveur)

local function count(n: any): number
	if type(n) ~= "number" or n ~= n or n < 0 then
		return 0
	end
	return math.floor(n)
end

function Rebirth.cost(n: number): number
	return Rebirth.BASE_COST * Rebirth.COST_GROWTH ^ count(n)
end

function Rebirth.incomeMult(n: number): number
	return 1 + Rebirth.INCOME_PER * count(n)
end

function Rebirth.strengthMult(n: number): number
	return 1 + Rebirth.STRENGTH_PER * count(n)
end

function Rebirth.canRebirth(coins: number, n: number): boolean
	-- NaN : la comparaison est fausse, donc refusé.
	return type(coins) == "number" and coins >= Rebirth.cost(n)
end

-- Le bouton « Renaissance » du HUD apparaît dès la première renaissance faite, ou quand le joueur approche du coût
-- (5 %) : pas de ligne en plus dans le HUD pour un débutant.
function Rebirth.visible(coins: number, n: number): boolean
	return count(n) > 0 or (type(coins) == "number" and coins >= Rebirth.cost(n) * 0.05)
end

-- Remet à zéro : pièces, niveau de force, cases, jardin, sac. Garde tout le reste (passes, saison, roue,
-- quotidien, quêtes, codes, stats, record, goldenPending). Ajoute une renaissance et un tour de roue.
function Rebirth.apply(data: any)
	data.coins = 0
	data.strengthLevel = 0
	data.slots = Config.START_SLOTS
	data.garden = {}
	data.bag = {}
	data.rebirths = count(data.rebirths) + 1
	local wheel = data.wheel
	if type(wheel) == "table" then
		wheel.bonusSpins = count(wheel.bonusSpins) + Rebirth.BONUS_SPINS
	end
end

return Rebirth
