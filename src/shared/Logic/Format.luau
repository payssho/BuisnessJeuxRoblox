--!strict
-- Mise en forme des nombres pour l'interface (style français). Aucune API Roblox ici.
-- < 1000 : entier ; puis k, M, Md, T avec une décimale tronquée (jamais arrondie vers le haut),
-- virgule décimale, « ,0 » supprimé : 1000 → "1 k", 1234 → "1,2 k".

local Format = {}

local UNITS = {
	{ value = 1e12, suffix = "T" },
	{ value = 1e9, suffix = "Md" },
	{ value = 1e6, suffix = "M" },
	{ value = 1e3, suffix = "k" },
}

function Format.number(n: number): string
	if n ~= n then
		return "0"
	end
	if n == math.huge then
		return "∞"
	end
	if n == -math.huge then
		return "-∞"
	end
	local sign = if n < 0 then "-" else ""
	local abs = math.abs(n)
	for _, unit in UNITS do
		if abs >= unit.value then
			-- Petite marge pour les erreurs d'arrondi flottant (ex. 3,4e6 / 1e6 = 3,3999…).
			local tenths = math.floor(abs / unit.value * 10 + 1e-9)
			local whole = tenths // 10
			local decimal = tenths % 10
			local text = if decimal == 0 then tostring(whole) else `{whole},{decimal}`
			return `{sign}{text} {unit.suffix}`
		end
	end
	local whole = math.floor(abs)
	if whole == 0 then
		return "0"
	end
	return sign .. tostring(whole)
end

-- Multiplicateur : jusqu'à 2 décimales, zéros de fin retirés, virgule française (1 -> "1", 1.5 -> "1,5").
-- Nil, NaN ou infini : "1".
function Format.multiplier(n: number?): string
	if type(n) ~= "number" or n ~= n or n == math.huge or n == -math.huge then
		return "1"
	end
	local text = string.format("%.2f", n)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	text = string.gsub(text, "%.", ",")
	return text
end

-- Durée courte en français : "45 s", "4 min 5 s", "2 h 3 min". Négatif ou NaN : "0 s".
function Format.duration(seconds: number): string
	if seconds ~= seconds or seconds <= 0 then
		return "0 s"
	end
	local s = math.ceil(seconds)
	if s < 60 then
		return `{s} s`
	end
	if s < 3600 then
		local m, r = s // 60, s % 60
		return if r == 0 then `{m} min` else `{m} min {r} s`
	end
	local h, m = s // 3600, (s % 3600) // 60
	return if m == 0 then `{h} h` else `{h} h {m} min`
end

-- Pourcentage pour afficher une probabilité : "24 %", "5,7 %", "1,4 %" (une décimale, « ,0 » supprimé).
function Format.percent(p: number): string
	if p ~= p or p < 0 then
		return "0 %"
	end
	local tenths = math.floor(p * 10 + 0.5)
	local whole, decimal = tenths // 10, tenths % 10
	return if decimal == 0 then `{whole} %` else `{whole},{decimal} %`
end

return Format
