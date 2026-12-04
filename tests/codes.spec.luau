--!strict
local expect = require("./expect")
local Codes = require("../src/shared/Logic/Codes")

local NOW = 1798761600 - 86400 -- 31/12/2026, avant toute expiration
local CATALOG = {
	TEST = { reward = 250, expires = NOW + 100 },
	VIEUX = { reward = 999, expires = NOW - 1 },
}

return {
	["code valide = récompense"] = function()
		local codes = {}
		local ok, reward, reason = Codes.redeem(codes, "TEST", NOW, CATALOG)
		expect(ok):toBe(true)
		expect(reward):toBe(250)
		expect(reason):toBe(nil)
	end,
	["deux fois = used"] = function()
		local codes = {}
		Codes.redeem(codes, "TEST", NOW, CATALOG)
		codes[Codes.normalize("TEST")] = true
		local ok, reward, reason = Codes.redeem(codes, "TEST", NOW, CATALOG)
		expect(ok):toBe(false)
		expect(reward):toBe(nil)
		expect(reason):toBe("used")
	end,
	["redeem ne modifie pas la table des codes"] = function()
		local codes = {}
		Codes.redeem(codes, "TEST", NOW, CATALOG)
		expect(next(codes)):toBe(nil)
	end,
	["LANCE et lance équivalents"] = function()
		local ok1, reward1 = Codes.redeem({}, "LANCE", NOW)
		local ok2, reward2 = Codes.redeem({}, "lance", NOW)
		expect(ok1):toBe(true)
		expect(ok2):toBe(true)
		expect(reward1):toBe(500)
		expect(reward2):toBe(500)
		local _, _, reason = Codes.redeem({ LANCE = true }, "Lance", NOW)
		expect(reason):toBe("used")
	end,
	["espaces ignorés"] = function()
		local ok, reward = Codes.redeem({}, "  graine ", NOW)
		expect(ok):toBe(true)
		expect(reward):toBe(1000)
	end,
	["expiré = expired"] = function()
		local ok, reward, reason = Codes.redeem({}, "VIEUX", NOW, CATALOG)
		expect(ok):toBe(false)
		expect(reward):toBe(nil)
		expect(reason):toBe("expired")
		local _, _, reason2 = Codes.redeem({}, "LANCE", 1798761600)
		expect(reason2):toBe("expired")
	end,
	["inconnu = unknown"] = function()
		local _, _, reason = Codes.redeem({}, "NIMPORTEQUOI", NOW)
		expect(reason):toBe("unknown")
		local _, _, reason2 = Codes.redeem({}, "", NOW)
		expect(reason2):toBe("unknown")
	end,
	["entrée non texte = unknown"] = function()
		local _, _, reason = Codes.redeem({}, (42 :: any), NOW)
		expect(reason):toBe("unknown")
	end,
	["LAUNCH : alias de LANCE, même récompense, une seule fois"] = function()
		local ok, reward = Codes.redeem({}, "launch", NOW)
		expect(ok):toBe(true)
		expect(reward):toBe(500)
		expect(Codes.normalize("LAUNCH")):toBe("LANCE")
		local ok2, _, reason = Codes.redeem({ LANCE = true }, "LAUNCH", NOW)
		expect(ok2):toBe(false)
		expect(reason):toBe("used")
	end,
}
