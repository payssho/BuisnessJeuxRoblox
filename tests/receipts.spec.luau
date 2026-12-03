--!strict
local expect = require("./expect")
local Receipts = require("../src/shared/Logic/Receipts")
local Data = require("../src/shared/Logic/Data")

-- Simule ProcessReceipt : crédite seulement si l'id n'a pas déjà été accordé.
local function process(profile: any, purchaseId: string, amount: number)
	if Receipts.alreadyGranted(profile, purchaseId) then
		return false
	end
	profile.coins += amount
	Receipts.mark(profile, purchaseId)
	return true
end

return {
	["id inconnu = pas encore accordé"] = function()
		local p = Data.template()
		expect(Receipts.alreadyGranted(p, "abc")):toBe(false)
	end,
	["même id deux fois = crédité une fois"] = function()
		local p = Data.template()
		expect(process(p, "achat-1", 100)):toBe(true)
		expect(process(p, "achat-1", 100)):toBe(false)
		expect(p.coins):toBe(100)
		expect(#p.receipts.order):toBe(1)
	end,
	["mark deux fois ne duplique pas l'id"] = function()
		local p = Data.template()
		Receipts.mark(p, "x")
		Receipts.mark(p, "x")
		expect(#p.receipts.order):toBe(1)
		expect(Receipts.alreadyGranted(p, "x")):toBe(true)
	end,
	["plus de 200 ids : les plus anciens sortent"] = function()
		local p = Data.template()
		for i = 1, 205 do
			Receipts.mark(p, "id" .. i)
		end
		expect(#p.receipts.order):toBe(Receipts.MAX)
		expect(Receipts.MAX):toBe(200)
		for i = 1, 5 do
			expect(Receipts.alreadyGranted(p, "id" .. i)):toBe(false)
		end
		expect(Receipts.alreadyGranted(p, "id6")):toBe(true)
		expect(Receipts.alreadyGranted(p, "id205")):toBe(true)
		expect(p.receipts.order[1]):toBe("id6")
		expect(p.receipts.order[200]):toBe("id205")
		local count = 0
		for _ in p.receipts.ids do
			count += 1
		end
		expect(count):toBe(200)
	end,
	["receipts absent ou abîmé : recréé"] = function()
		local p: any = { coins = 0 }
		expect(Receipts.alreadyGranted(p, "a")):toBe(false)
		Receipts.mark(p, "a")
		expect(Receipts.alreadyGranted(p, "a")):toBe(true)
		local q: any = { receipts = { ids = "oops" } }
		Receipts.mark(q, "b")
		expect(Receipts.alreadyGranted(q, "b")):toBe(true)
		expect(#q.receipts.order):toBe(1)
	end,
}
