--!strict
local expect = require("./expect")
local Offline = require("../src/shared/Logic/Offline")

return {
	["1 h à 10/s = 18000"] = function()
		expect(Offline.earnings(10, 0, 3600)):toBe(18000)
	end,
	["20 h plafonné à 8 h = 144000"] = function()
		expect(Offline.earnings(10, 0, 20 * 3600)):toBe(144000)
	end,
	["lastSeen dans le futur = 0"] = function()
		expect(Offline.earnings(10, 500, 100)):toBe(0)
	end,
}
