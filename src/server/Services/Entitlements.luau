--!strict
-- Passes et boosts actifs d'un joueur. Point unique que la tâche des achats (passes, produits) remplira.
-- Pour l'instant : aucun pass, tout est faux.

export type Boosts = {
	coins2x: boolean,
	strength2x: boolean,
	vip: boolean,
	superLuck: boolean,
	friend: boolean,
	group: boolean,
}

local Entitlements = {}

function Entitlements.get(_player: Player): Boosts
	return {
		coins2x = false,
		strength2x = false,
		vip = false,
		superLuck = false,
		friend = false,
		group = false,
	}
end

return Entitlements
