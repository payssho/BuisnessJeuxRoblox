--!strict
local expect = require("./expect")
local Economy = require("../src/shared/Logic/Economy")

local NOW = 1000
local NO_BOOST = { coins2x = false, friend = false, group = false }

local function plant(id: string, mutations: { string }?, readyAt: number?): Economy.PlantState
	return { id = id, mutations = mutations or {}, plantedAt = 0, readyAt = readyAt or 0 }
end

return {
	["commune Prairie = 1/s"] = function()
		expect(Economy.plantIncome(plant("prairie_common"))):toBe(1)
	end,
	["mythique Ciel dorée + géante"] = function()
		expect(Economy.plantIncome(plant("ciel_mythic", { "golden", "giant" }))):toBe(80000 * 200 * 2 * 3)
	end,
	["plante inconnue = 0"] = function()
		expect(Economy.plantIncome(plant("nope_common"))):toBe(0)
	end,
	["mutation inconnue ignorée"] = function()
		expect(Economy.plantIncome(plant("prairie_common", { "bogus", "golden" }))):toBe(2)
	end,
	["plante pas mûre compte 0"] = function()
		local g = { plant("prairie_common"), plant("prairie_common", nil, NOW + 1) }
		expect(Economy.incomePerSecond(g, NOW, NO_BOOST)):toBe(1)
	end,
	["plante mûre pile à now compte"] = function()
		expect(Economy.incomePerSecond({ plant("prairie_common", nil, NOW) }, NOW, NO_BOOST)):toBe(1)
	end,
	["bonus x2 + ami + groupe = 230 sur 100"] = function()
		-- verger_common = 5 ; 20 plantes = 100/s
		local g = {}
		for _ = 1, 20 do
			table.insert(g, plant("verger_common"))
		end
		expect(Economy.incomePerSecond(g, NOW, NO_BOOST)):toBe(100)
		expect(Economy.incomePerSecond(g, NOW, { coins2x = true, friend = true, group = true })):toBeCloseTo(230)
	end,
	["strengthCost"] = function()
		expect(Economy.strengthCost(0)):toBe(25)
		expect(Economy.strengthCost(1)):toBe(52)
	end,
	["slotCost"] = function()
		expect(Economy.slotCost(7)):toBe(100)
		expect(Economy.slotCost(8)):toBe(300)
	end,
	["luck"] = function()
		expect(Economy.luck({ vip = true, superLuck = true, luckBoostUntil = 0 }, 0)):toBeCloseTo(2.4)
		expect(Economy.luck({ vip = false, superLuck = false, luckBoostUntil = 0 }, 0)):toBe(1)
		expect(Economy.luck({ vip = true, superLuck = false, luckBoostUntil = 100 }, 50)):toBeCloseTo(2.4)
		expect(Economy.luck({ vip = false, superLuck = false, luckBoostUntil = 50 }, 50)):toBe(1)
	end,
	["packCoins : plancher ou revenu × secondes"] = function()
		expect(Economy.packCoins(250, 300, 0)):toBe(250)
		expect(Economy.packCoins(250, 300, 10)):toBe(3000)
		expect(Economy.packCoins(1200, 1500, 0.5)):toBe(1200)
		expect(Economy.packCoins(15000, 21600, 1.5)):toBe(32400)
		expect(Economy.packCoins(500, 600, 0 / 0)):toBe(500)
	end,
	["sellValue : revenu frais × 60, plancher 5"] = function()
		expect(Economy.sellValue("prairie_common")):toBe(60)
		expect(Economy.sellValue("verger_rare")):toBe(900)
		expect(Economy.sellValue("nope")):toBe(5)
	end,
	["uprootValue : prix de vente × mutations"] = function()
		expect(Economy.uprootValue(plant("prairie_common"))):toBe(60)
		expect(Economy.uprootValue(plant("prairie_common", { "giant" }))):toBe(180)
		expect(Economy.uprootValue(plant("prairie_common", { "golden", "giant", "bogus" }))):toBe(360)
		expect(Economy.uprootValue(plant("nope", { "giant" }))):toBe(15)
	end,
	["boost x3 : triple le revenu, cumulable avec x2 (x6)"] = function()
		local g = { plant("verger_common"), plant("verger_common") } -- 10/s
		expect(Economy.incomePerSecond(g, NOW, { coins2x = false, friend = false, group = false, coins3x = true })):toBe(30)
		expect(Economy.incomePerSecond(g, NOW, { coins2x = true, friend = false, group = false, coins3x = true })):toBe(60)
		expect(Economy.incomePerSecond(g, NOW, { coins2x = true, friend = false, group = false, coins3x = false })):toBe(20)
		expect(Economy.incomePerSecond(g, NOW, NO_BOOST)):toBe(10)
	end,
}
