--!strict
-- Mini bibliothèque d'assertions : expect(valeur):toBe(x), etc.

local Expectation = {}
Expectation.__index = Expectation

local function expect(value: any)
	return setmetatable({ value = value }, Expectation)
end

function Expectation:toBe(expected: any)
	if self.value ~= expected then
		error(string.format("attendu %s, reçu %s", tostring(expected), tostring(self.value)), 2)
	end
end

function Expectation:toBeCloseTo(expected: number, epsilon: number?)
	local eps = epsilon or 1e-6
	if type(self.value) ~= "number" or math.abs(self.value - expected) > eps then
		error(
			string.format("attendu ~%s (±%s), reçu %s", tostring(expected), tostring(eps), tostring(self.value)),
			2
		)
	end
end

function Expectation:toBeTruthy()
	if not self.value then
		error(string.format("attendu une valeur truthy, reçu %s", tostring(self.value)), 2)
	end
end

function Expectation:toThrow()
	if type(self.value) ~= "function" then
		error("toThrow attend une fonction", 2)
	end
	local ok = pcall(self.value)
	if ok then
		error("attendu une erreur, aucune levée", 2)
	end
end

return expect
