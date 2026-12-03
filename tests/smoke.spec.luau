--!strict
local expect = require("./expect")

return {
	["1 + 1 = 2"] = function()
		expect(1 + 1):toBe(2)
	end,
}
