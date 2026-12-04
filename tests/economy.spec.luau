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
		expect(Economy.strengthCost(0)):toBe(4000)
		expect(Economy.strengthCost(1)):toBe(7200)
		expect(Economy.strengthCost(2)):toBe(12960)
	end,
	["slotCost"] = function()
		expect(Economy.slotCost(7)):toBe(16000)
		expect(Economy.slotCost(8)):toBe(41600)
		expect(Economy.slotCost(9)):toBe(108160)
	end,
	["luck"] = function()
		expect(Economy.luck({ vip = true, superLuck = true, luckBoostUntil = 0 }, 0)):toBeCloseTo(2.4)
		expect(Economy.luck({ vip = false, superLuck = false, luckBoostUntil = 0 }, 0)):toBe(1)
		expect(Economy.luck({ vip = true, superLuck = false, luckBoostUntil = 100 }, 50)):toBeCloseTo(2.4)
		expect(Economy.luck({ vip = false, superLuck = false, luckBoostUntil = 50 }, 50)):toBe(1)
	end,
	["luck : restreint ignore le VIP seulement"] = function()
		expect(Economy.luck({ vip = true, superLuck = false, luckBoostUntil = 0 }, 0, true)):toBe(1)
		expect(Economy.luck({ vip = true, superLuck = false, luckBoostUntil = 0 }, 0, false)):toBeCloseTo(1.2)
		expect(Economy.luck({ vip = true, superLuck = true, luckBoostUntil = 100 }, 50, true)):toBe(2)
	end,
	["luck : restreint ignore tout le payant, garde le gratuit"] = function()
		local b = { vip = true, superLuck = true, luckBoostUntil = 0, paidLuckUntil = 100 }
		expect(Economy.luck(b, 50, true)):toBe(1)
		expect(Economy.luck(b, 50, false)):toBeCloseTo(4.8)
		b.luckBoostUntil = 100
		expect(Economy.luck(b, 50, true)):toBe(2)
		expect(Economy.luck(b, 50, false)):toBeCloseTo(4.8)
	end,
	["packCoins : plancher ou revenu × secondes"] = function()
		expect(Economy.packCoins(250, 300, 0)):toBe(250)
		expect(Economy.packCoins(250, 300, 10)):toBe(3000)
		expect(Economy.packCoins(1200, 1500, 0.5)):toBe(1200)
		expect(Economy.packCoins(15000, 21600, 1.5)):toBe(32400)
		expect(Economy.packCoins(500, 600, 0 / 0)):toBe(500)
	end,
	["sellValue : revenu frais × 10, plancher 5"] = function()
		expect(Economy.sellValue("prairie_common")):toBe(10)
		expect(Economy.sellValue("verger_rare")):toBe(150)
		expect(Economy.sellValue("nope")):toBe(5)
		expect(Economy.sellValue("prairie_common", nil)):toBe(10)
	end,
	["sellValue : multiplicateur de Renaissance"] = function()
		expect(Economy.sellValue("verger_rare", 2.5)):toBe(375)
		expect(Economy.sellValue("nope", 3)):toBe(5)
		expect(Economy.uprootValue(plant("verger_rare", { "giant" }), 2.5)):toBe(1125)
	end,
	["uprootValue : prix de vente × mutations"] = function()
		expect(Economy.uprootValue(plant("prairie_common"))):toBe(10)
		expect(Economy.uprootValue(plant("prairie_common", { "giant" }))):toBe(30)
		expect(Economy.uprootValue(plant("prairie_common", { "golden", "giant", "bogus" }))):toBe(60)
		expect(Economy.uprootValue(plant("nope", { "giant" }))):toBe(15)
	end,
	["boost x3 : triple le revenu, cumulable avec x2 (x6)"] = function()
		local g = { plant("verger_common"), plant("verger_common") } -- 10/s
		expect(Economy.incomePerSecond(g, NOW, { coins2x = false, friend = false, group = false, coins3x = true })):toBe(30)
		expect(Economy.incomePerSecond(g, NOW, { coins2x = true, friend = false, group = false, coins3x = true })):toBe(60)
		expect(Economy.incomePerSecond(g, NOW, { coins2x = true, friend = false, group = false, coins3x = false })):toBe(20)
		expect(Economy.incomePerSecond(g, NOW, NO_BOOST)):toBe(10)
	end,
	["incomePerSecond : multiplicateur de Renaissance"] = function()
		local g = { plant("verger_common") } -- 5/s
		expect(Economy.incomePerSecond(g, NOW, { coins2x = false, friend = false, group = false, rebirthMult = 2.5 })):toBe(12.5)
		expect(Economy.incomePerSecond(g, NOW, { coins2x = true, friend = false, group = false, coins3x = true, rebirthMult = 2 })):toBe(60)
		expect(Economy.incomePerSecond(g, NOW, { coins2x = false, friend = false, group = false, rebirthMult = nil })):toBe(5)
	end,
	["coûts très élevés : finis aux niveaux réalistes, infinis sans erreur au-delà"] = function()
		local f = Economy.strengthCost(60)
		expect(f == f and f < math.huge and f > 0):toBe(true)
		local g = Economy.slotCost(40)
		expect(g == g and g < math.huge and g > 0):toBe(true)
		expect(Economy.strengthCost(1e6) == math.huge):toBe(true)
		expect(Economy.slotCost(1e6) == math.huge):toBe(true)
	end,
}
