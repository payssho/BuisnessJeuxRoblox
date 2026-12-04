--!strict
-- Flèches rouges : quelles actions utiles sont possibles maintenant ? Aucune API Roblox ici.
-- compute(state, ctx) renvoie { clé = vrai/faux } pour les boutons du HUD. Ajouter une clé
-- (ex. la roue) = ajouter une ligne dans RULES.
-- ctx.now : instant courant (secondes unix, même horloge que state.luckBoostUntil / coinsBoostUntil).
-- ctx.lastRareAt : instant du dernier lancer Épique+ (nil = aucun).

local Config = require("./Config")
local Economy = require("./Economy")
local Rebirth = require("./Rebirth")
local Season = require("./Season")
local Validate = require("./Validate")

export type Context = { now: number, lastRareAt: number? }
type State = { [string]: any }
type Rule = (state: State, ctx: Context) -> boolean

local Nudges = {}

Nudges.RARE_WINDOW = 60 -- secondes après un lancer Épique+ pendant lesquelles la boutique est signalée

local function num(value: any, default: number): number
	return if type(value) == "number" and value == value then value else default
end

local function tbl(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

local function totalSlots(state: State): number
	return math.min(num(state.slots, 0) + num(state.slotBonus, 0), Config.MAX_TOTAL_SLOTS)
end

local function upgrades(state: State): boolean
	local coins = num(state.coins, 0)
	local level = num(state.strengthLevel, 1)
	if coins >= Economy.strengthCost(level) then
		return true
	end
	local slots = num(state.slots, Config.MAX_SLOTS)
	return slots < Config.MAX_SLOTS and coins >= Economy.slotCost(slots + 1)
end

local function daily(state: State): boolean
	return tbl(state.dailyStatus).canClaim == true
end

local function quests(state: State): boolean
	for _, quest in tbl(state.quests) do
		if type(quest) == "table" and quest.claimed ~= true and type(quest.target) == "number" and num(quest.progress, 0) >= quest.target then
			return true
		end
	end
	return false
end

local function season(state: State): boolean
	local s = tbl(state.season)
	local tier = Season.tierOf(num(s.xp, 0))
	if tier < 1 then
		return false
	end
	local hasPass = tbl(state.passes).seasonPass == true
	local free, premium = tbl(s.free), tbl(s.premium)
	for t = 1, tier do
		local key = tostring(t)
		if free[key] ~= true or (hasPass and premium[key] ~= true) then
			return true
		end
	end
	return false
end

local function bag(state: State): boolean
	local items = tbl(state.bag)
	local count = #items
	if count == 0 then
		return false
	end
	return count >= Validate.BAG_MAX or #tbl(state.garden) < totalSlots(state)
end

local function shop(state: State, ctx: Context): boolean
	if state.starterOffer == true then
		return true
	end
	local last = ctx.lastRareAt
	if last == nil or ctx.now - last >= Nudges.RARE_WINDOW or ctx.now < last then
		return false
	end
	return num(state.luckBoostUntil, 0) <= ctx.now and num(state.paidLuckUntil, 0) <= ctx.now and num(state.coinsBoostUntil, 0) <= ctx.now
end

-- Roue : au moins un tour (gratuit du jour ou en réserve). state.wheelSpins vient du serveur (Logic/Wheel.spinsAvailable).
local function wheel(state: State): boolean
	return num(state.wheelSpins, 0) > 0
end

-- Renaissance : assez de pièces pour renaître (state.rebirths vient du serveur).
local function rebirth(state: State): boolean
	return Rebirth.canRebirth(num(state.coins, 0), num(state.rebirths, 0))
end

local RULES: { [string]: Rule } = {
	upgrades = upgrades,
	daily = daily,
	quests = quests,
	season = season,
	bag = bag,
	shop = shop,
	wheel = wheel,
	rebirth = rebirth,
}

function Nudges.keys(): { string }
	local out = {}
	for key in RULES do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

function Nudges.compute(state: State, ctx: Context): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for key, rule in RULES do
		out[key] = rule(state, ctx) == true
	end
	return out
end

return Nudges
