--!strict
-- Codes promo : catalogue avec date d'expiration (unix), insensibles à la casse et aux espaces.
-- Aucune API Roblox ici. redeem ne modifie rien : l'appelant marque profileCodes[Codes.normalize(code)] = true.

export type CodeEntry = { reward: number, expires: number }

local Codes = {}

-- Récompenses en pièces.
Codes.CATALOG = {
	LANCE = { reward = 500, expires = 1798761600 }, -- 01/01/2027 00:00 UTC
	GRAINE = { reward = 1000, expires = 1801353600 }, -- 31/01/2027 00:00 UTC
} :: { [string]: CodeEntry }

-- Alias : même récompense et même marque « déjà utilisé » que le code d'origine (pas de double récompense).
Codes.ALIASES = {
	LAUNCH = "LANCE",
} :: { [string]: string }

function Codes.normalize(code: string): string
	local key = string.upper((string.gsub(code, "^%s*(.-)%s*$", "%1")))
	return Codes.ALIASES[key] or key
end

function Codes.redeem(
	profileCodes: { [string]: boolean },
	code: string,
	now: number,
	catalog: { [string]: CodeEntry }?
): (boolean, number?, string?)
	if type(code) ~= "string" then
		return false, nil, "unknown"
	end
	local key = Codes.normalize(code)
	local entry = (catalog or Codes.CATALOG)[key]
	if key == "" or entry == nil then
		return false, nil, "unknown"
	end
	if profileCodes[key] then
		return false, nil, "used"
	end
	if now >= entry.expires then
		return false, nil, "expired"
	end
	return true, entry.reward, nil
end

return Codes
