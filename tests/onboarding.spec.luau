--!strict
local expect = require("./expect")
local Data = require("../src/shared/Logic/Data")
local Onboarding = require("../src/shared/Logic/Onboarding")

return {
	["template et reconcile : onboarding.step = 0"] = function()
		expect(Data.template().onboarding.step):toBe(0)
		local p = Data.reconcile({ coins = 5 } :: any)
		expect(p.onboarding.step):toBe(0)
		local q = Data.reconcile({ onboarding = { step = 3 } } :: any)
		expect(q.onboarding.step):toBe(3)
	end,
	["nouveau joueur : arrivée validée une seule fois"] = function()
		local p = Data.template()
		expect(Onboarding.arrive(p)):toBe(true)
		expect(p.onboarding.step):toBe(1)
		expect(Onboarding.arrive(p)):toBe(false)
		expect(p.onboarding.step):toBe(1)
	end,
	["ancien joueur : sorti de l'entonnoir sans événement"] = function()
		local p = Data.template()
		p.stats.throws = 12
		expect(Onboarding.arrive(p)):toBe(false)
		expect(p.onboarding.step):toBe(Onboarding.DONE)
		for step = 2, Onboarding.DONE do
			expect(Onboarding.advance(p, step)):toBe(false)
		end
	end,
	["étapes dans l'ordre, chacune une fois"] = function()
		local p = Data.template()
		Onboarding.arrive(p)
		expect(Onboarding.advance(p, 2)):toBe(true)
		expect(Onboarding.advance(p, 2)):toBe(false)
		expect(Onboarding.advance(p, 3)):toBe(true)
		expect(Onboarding.advance(p, 5)):toBe(false) -- saute l'étape 4
		expect(Onboarding.advance(p, 4)):toBe(true)
		expect(Onboarding.advance(p, 5)):toBe(true)
		expect(p.onboarding.step):toBe(5)
		expect(Onboarding.advance(p, 6)):toBe(false)
	end,
	["étape 1 non passable par advance"] = function()
		local p = Data.template()
		expect(Onboarding.advance(p, 1)):toBe(false)
		expect(Onboarding.advance(p, 2)):toBe(false)
		expect(p.onboarding.step):toBe(0)
	end,
	["STEPS : 5 noms"] = function()
		expect(#Onboarding.STEPS):toBe(5)
		expect(Onboarding.STEPS[1]):toBe("Arrivée")
		expect(Onboarding.STEPS[5]):toBe("Première amélioration")
	end,
}
