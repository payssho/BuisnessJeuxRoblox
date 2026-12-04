--!strict
-- Passes et bonus actifs d'un joueur, pour la session (rien n'est sauvegardé ici).
-- Passes (coins2x, strength2x, autoThrow, slots6, vip, superLuck, seasonPass) : posés par ShopService
-- (UserOwnsGamePassAsync à l'arrivée, PromptGamePassPurchaseFinished). Bonus sociaux (friend, group) :
-- posés par RetentionService. Tous via Entitlements.set.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Logic.Config)
local Economy = require(ReplicatedStorage:WaitForChild("Shared").Logic.Economy)
local Rebirth = require(ReplicatedStorage:WaitForChild("Shared").Logic.Rebirth)

export type Boosts = {
	coins2x: boolean,
	strength2x: boolean,
	autoThrow: boolean,
	slots6: boolean,
	vip: boolean,
	superLuck: boolean,
	seasonPass: boolean,
	friend: boolean,
	group: boolean,
}

local Entitlements = {}

-- Clés des passes, dans l'ordre d'affichage (identiques à Config.Monetization.Passes).
Entitlements.PASS_KEYS = { "coins2x", "strength2x", "autoThrow", "slots6", "vip", "superLuck", "seasonPass" }

local byPlayer: { [Player]: { [string]: boolean } } = {}

function Entitlements.get(player: Player): Boosts
	local flags = byPlayer[player] or {}
	return {
		coins2x = flags.coins2x == true,
		strength2x = flags.strength2x == true,
		autoThrow = flags.autoThrow == true,
		slots6 = flags.slots6 == true,
		vip = flags.vip == true,
		superLuck = flags.superLuck == true,
		seasonPass = flags.seasonPass == true,
		friend = flags.friend == true,
		group = flags.group == true,
	}
end

-- Boosts de revenu du joueur à l'instant now (pass x2, bonus ami/groupe, boost x3 de 10 min tiré du profil,
-- multiplicateur de Renaissance : rebirths = data.rebirths).
function Entitlements.incomeBoosts(player: Player, coinsBoostUntil: number, now: number, rebirths: number): Economy.IncomeBoosts
	local flags = byPlayer[player] or {}
	return {
		coins2x = flags.coins2x == true,
		friend = flags.friend == true,
		group = flags.group == true,
		coins3x = coinsBoostUntil > now,
		rebirthMult = Rebirth.incomeMult(rebirths),
	}
end

-- Passes possédés, pour l'instantané client : { coins2x = true, ... } (seulement les vrais).
function Entitlements.passes(player: Player): { [string]: boolean }
	local flags = byPlayer[player] or {}
	local out = {}
	for _, key in Entitlements.PASS_KEYS do
		if flags[key] == true then
			out[key] = true
		end
	end
	return out
end

-- Cases en plus de profile.slots grâce au pass « +6 cases » (6 ou 0).
function Entitlements.slotBonus(player: Player): number
	local flags = byPlayer[player]
	return if flags and flags.slots6 == true then Config.PASS_SLOT_BONUS else 0
end

-- Lecture d'un drapeau de session quelconque (ex. "autoOn" : lancer auto activé par le joueur).
function Entitlements.flag(player: Player, key: string): boolean
	local flags = byPlayer[player]
	return flags ~= nil and flags[key] == true
end

function Entitlements.set(player: Player, key: string, value: boolean)
	local flags = byPlayer[player]
	if flags == nil then
		flags = {}
		byPlayer[player] = flags
	end
	flags[key] = value
end

-- Objets aléatoires payants restreints pour ce joueur (PolicyService, voir ShopService) ?
-- Tant que la politique n'est pas connue : restreint hors Studio (prudence), libre dans Studio.
function Entitlements.paidRandomRestricted(player: Player): boolean
	local flags = byPlayer[player]
	if flags ~= nil and flags.policyKnown == true then
		return flags.paidRandomRestricted == true
	end
	return not RunService:IsStudio()
end

function Entitlements.setPaidRandomRestricted(player: Player, restricted: boolean)
	Entitlements.set(player, "policyKnown", true)
	Entitlements.set(player, "paidRandomRestricted", restricted)
end

-- Oublie le joueur (départ).
function Entitlements.clear(player: Player)
	byPlayer[player] = nil
end

return Entitlements
