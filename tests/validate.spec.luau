--!strict
local expect = require("./expect")
local Validate = require("../src/shared/Logic/Validate")

local function profile(bag: { string }, garden: { any }, slots: number): any
	return { bag = bag, garden = garden, slots = slots }
end

return {
	["charge valide renvoyée telle quelle"] = function()
		expect(Validate.charge(0)):toBe(0)
		expect(Validate.charge(0.5)):toBe(0.5)
		expect(Validate.charge(1)):toBe(1)
	end,
	["charge NaN refusée"] = function()
		expect(Validate.charge(0 / 0)):toBe(nil)
	end,
	["charge hors bornes refusée"] = function()
		expect(Validate.charge(1.2)):toBe(nil)
		expect(Validate.charge(-0.1)):toBe(nil)
		expect(Validate.charge(math.huge)):toBe(nil)
	end,
	["charge non numérique refusée"] = function()
		expect(Validate.charge("0.5")):toBe(nil)
		expect(Validate.charge(nil)):toBe(nil)
		expect(Validate.charge({})):toBe(nil)
		expect(Validate.charge(true)):toBe(nil)
	end,
	["cooldown trop rapide refusé"] = function()
		expect(Validate.cooldown(10, 10.5)):toBe(false)
	end,
	["cooldown respecté accepté"] = function()
		expect(Validate.cooldown(0, 0.6)):toBe(true)
		expect(Validate.cooldown(10, 12)):toBe(true)
	end,
	["canPlant plante absente du sac"] = function()
		local p = profile({ "a" }, {}, 6)
		local ok, reason = Validate.canPlant(p, 2)
		expect(ok):toBe(false)
		expect(reason):toBe("no_item")
		ok, reason = Validate.canPlant(p, 0)
		expect(reason):toBe("no_item")
		ok, reason = Validate.canPlant(p, 1.5)
		expect(reason):toBe("no_item")
		ok, reason = Validate.canPlant(p, 0 / 0)
		expect(reason):toBe("no_item")
		ok, reason = Validate.canPlant(p, "1" :: any)
		expect(reason):toBe("no_item")
	end,
	["canPlant jardin plein"] = function()
		local p = profile({ "a" }, { {}, {} }, 2)
		local ok, reason = Validate.canPlant(p, 1)
		expect(ok):toBe(false)
		expect(reason):toBe("garden_full")
		expect(#p.bag):toBe(1)
	end,
	["canPlant accepté"] = function()
		local ok, reason = Validate.canPlant(profile({ "a" }, {}, 6), 1)
		expect(ok):toBe(true)
		expect(reason):toBe(nil)
	end,
	["canHarvest sac plein"] = function()
		local bag = {}
		for i = 1, Validate.BAG_MAX do
			bag[i] = "x"
		end
		local ok, reason = Validate.canHarvest(profile(bag, {}, 6))
		expect(ok):toBe(false)
		expect(reason):toBe("bag_full")
	end,
	["canHarvest avec de la place"] = function()
		local bag = {}
		for i = 1, Validate.BAG_MAX - 1 do
			bag[i] = "x"
		end
		local ok = Validate.canHarvest(profile(bag, {}, 6))
		expect(ok):toBe(true)
	end,
	["canPlant avec bonus de cases (pass +6)"] = function()
		local garden = {}
		for i = 1, 6 do
			garden[i] = {}
		end
		local ok1, reason1 = Validate.canPlant(profile({ "a" }, garden, 6), 1)
		expect(ok1):toBe(false)
		expect(reason1):toBe("garden_full")
		local ok2 = Validate.canPlant(profile({ "a" }, garden, 6), 1, 6)
		expect(ok2):toBe(true)
	end,
	["effectiveSlots plafonné à 30"] = function()
		expect(Validate.effectiveSlots(24, 6)):toBe(30)
		expect(Validate.effectiveSlots(24, 0)):toBe(24)
		expect(Validate.effectiveSlots(10)):toBe(10)
		expect(Validate.effectiveSlots(30, 6)):toBe(30)
	end,
	["index : entier dans [1, n]"] = function()
		expect(Validate.index(1, 3)):toBe(true)
		expect(Validate.index(3, 3)):toBe(true)
		expect(Validate.index(0, 3)):toBe(false)
		expect(Validate.index(4, 3)):toBe(false)
		expect(Validate.index(1.5, 3)):toBe(false)
		expect(Validate.index(0 / 0, 3)):toBe(false)
		expect(Validate.index("1", 3)):toBe(false)
		expect(Validate.index(nil, 3)):toBe(false)
		expect(Validate.index(1, 0)):toBe(false)
	end,
}
