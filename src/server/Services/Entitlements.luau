--!strict
-- Passes et boosts actifs d'un joueur. Point unique que la tâche des achats (passes, produits) remplira.
-- Pour l'instant : aucun pass (toujours faux). Les bonus sociaux (friend, group) sont posés par
-- RetentionService via Entitlements.set.

export type Boosts = {
	coins2x: boolean,
	strength2x: boolean,
	vip: boolean,
	superLuck: boolean,
	friend: boolean,
	group: boolean,
}

local Entitlements = {}

local byPlayer: { [Player]: { [string]: boolean } } = {}

function Entitlements.get(player: Player): Boosts
	local flags = byPlayer[player] or {}
	return {
		coins2x = false,
		strength2x = false,
		vip = false,
		superLuck = false,
		friend = flags.friend == true,
		group = flags.group == true,
	}
end

function Entitlements.set(player: Player, key: string, value: boolean)
	local flags = byPlayer[player]
	if flags == nil then
		flags = {}
		byPlayer[player] = flags
	end
	flags[key] = value
end

-- Oublie le joueur (départ).
function Entitlements.clear(player: Player)
	byPlayer[player] = nil
end

return Entitlements
