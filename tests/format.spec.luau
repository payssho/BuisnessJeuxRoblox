--!strict
local expect = require("./expect")
local Format = require("../src/shared/Logic/Format")

return {
	["0 -> 0"] = function()
		expect(Format.number(0)):toBe("0")
	end,
	["999 -> 999"] = function()
		expect(Format.number(999)):toBe("999")
	end,
	["décimales sous 1000 tronquées"] = function()
		expect(Format.number(12.7)):toBe("12")
	end,
	["1000 -> 1 k"] = function()
		expect(Format.number(1000)):toBe("1 k")
	end,
	["1234 -> 1,2 k"] = function()
		expect(Format.number(1234)):toBe("1,2 k")
	end,
	["999999 ne devient pas 1000,0 k"] = function()
		expect(Format.number(999999)):toBe("999,9 k")
	end,
	["3400000 -> 3,4 M"] = function()
		expect(Format.number(3400000)):toBe("3,4 M")
	end,
	["5.6e9 -> 5,6 Md"] = function()
		expect(Format.number(5.6e9)):toBe("5,6 Md")
	end,
	["7.8e12 -> 7,8 T"] = function()
		expect(Format.number(7.8e12)):toBe("7,8 T")
	end,
	["au-delà des T reste en T"] = function()
		expect(Format.number(2e15)):toBe("2000 T")
	end,
	["négatif -> -1,2 k"] = function()
		expect(Format.number(-1234)):toBe("-1,2 k")
	end,
	["négatif sous 1000"] = function()
		expect(Format.number(-5)):toBe("-5")
	end,
	["NaN et infini ne plantent pas"] = function()
		expect(Format.number(0 / 0)):toBe("0")
		expect(Format.number(math.huge)):toBe("∞")
	end,
	["durée : secondes"] = function()
		expect(Format.duration(45)):toBe("45 s")
		expect(Format.duration(0.2)):toBe("1 s")
	end,
	["durée : minutes"] = function()
		expect(Format.duration(60)):toBe("1 min")
		expect(Format.duration(245)):toBe("4 min 5 s")
	end,
	["durée : heures"] = function()
		expect(Format.duration(7200)):toBe("2 h")
		expect(Format.duration(7380)):toBe("2 h 3 min")
	end,
	["durée : nulle ou négative"] = function()
		expect(Format.duration(0)):toBe("0 s")
		expect(Format.duration(-3)):toBe("0 s")
		expect(Format.duration(0 / 0)):toBe("0 s")
	end,
	["percent : entier sans décimale, virgule française sinon"] = function()
		expect(Format.percent(24)):toBe("24 %")
		expect(Format.percent(100)):toBe("100 %")
		expect(Format.percent(5.714)):toBe("5,7 %")
		expect(Format.percent(1.43)):toBe("1,4 %")
		expect(Format.percent(0)):toBe("0 %")
	end,
	["multiplier : virgule française, zéros de fin retirés"] = function()
		expect(Format.multiplier(1)):toBe("1")
		expect(Format.multiplier(1.5)):toBe("1,5")
		expect(Format.multiplier(1.15)):toBe("1,15")
		expect(Format.multiplier(2.5)):toBe("2,5")
		expect(Format.multiplier(10)):toBe("10")
		expect(Format.multiplier(0 / 0)):toBe("1")
		expect(Format.multiplier(nil)):toBe("1")
	end,
}
