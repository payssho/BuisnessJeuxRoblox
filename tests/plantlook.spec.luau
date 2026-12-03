--!strict
local expect = require("./expect")
local Config = require("../src/shared/Logic/Config")
local PlantLook = require("../src/shared/Logic/PlantLook")

local RARITIES = { "common", "rare", "epic", "legendary", "mythic" }

return {
	["la silhouette de chaque plante est son biome"] = function()
		for id, plant in Config.Plants do
			expect(PlantLook.describe(id, {}).shape):toBe(plant.biome)
		end
	end,

	["les pétales croissent avec la rareté"] = function()
		for _, biome in Config.Biomes do
			local last = 0
			for _, rarity in RARITIES do
				local petals = PlantLook.describe(biome.id .. "_" .. rarity, {}).petals
				expect(petals > last):toBe(true)
				last = petals
			end
		end
	end,

	["particules seulement à partir d'Épique"] = function()
		expect(PlantLook.describe("desert_common", {}).particles):toBe(false)
		expect(PlantLook.describe("desert_rare", {}).particles):toBe(false)
		expect(PlantLook.describe("desert_epic", {}).particles):toBe(true)
		expect(PlantLook.describe("desert_mythic", {}).particles):toBe(true)
	end,

	["halo seulement à partir de Légendaire"] = function()
		expect(PlantLook.describe("ciel_epic", {}).halo):toBe(false)
		expect(PlantLook.describe("ciel_legendary", {}).halo):toBe(true)
		expect(PlantLook.describe("ciel_mythic", {}).halo):toBe(true)
	end,

	["orbes seulement pour Mythique"] = function()
		for _, rarity in RARITIES do
			local orbs = PlantLook.describe("volcan_" .. rarity, {}).orbs
			if rarity == "mythic" then
				expect(orbs > 0):toBe(true)
			else
				expect(orbs):toBe(0)
			end
		end
	end,

	["la taille croît avec la rareté"] = function()
		local last = 0
		for _, rarity in RARITIES do
			local scale = PlantLook.describe("prairie_" .. rarity, {}).scale
			expect(scale > last):toBe(true)
			last = scale
		end
	end,

	["mutation Dorée : matériau Foil"] = function()
		local look = PlantLook.describe("verger_rare", { "golden" })
		expect(look.material):toBe("Foil")
		expect(look.glow):toBe(true)
	end,

	["mutation Givrée : Ice et givre"] = function()
		local look = PlantLook.describe("glacier_common", { "frozen" })
		expect(look.material):toBe("Ice")
		expect(look.frosted):toBe(true)
		expect(PlantLook.describe("glacier_common", {}).frosted):toBe(false)
	end,

	["mutation Arc-en-ciel"] = function()
		expect(PlantLook.describe("marais_common", { "rainbow" }).rainbow):toBe(true)
		expect(PlantLook.describe("marais_common", {}).rainbow):toBe(false)
	end,

	["mutation Géante : taille x1,6"] = function()
		local base = PlantLook.describe("montagne_epic", {}).scale
		local giant = PlantLook.describe("montagne_epic", { "giant" }).scale
		expect(giant):toBeCloseTo(base * 1.6)
	end,

	["mutated : vrai pour Dorée, Givrée, Arc-en-ciel, faux sinon"] = function()
		expect(PlantLook.describe("desert_common", {}).mutated):toBe(false)
		expect(PlantLook.describe("desert_common", { "giant" }).mutated):toBe(false)
		for _, m in { "golden", "frozen", "rainbow" } do
			expect(PlantLook.describe("desert_common", { m }).mutated):toBe(true)
		end
	end,

	["id inconnu : prairie commune, sans erreur"] = function()
		local look = PlantLook.describe("nimportequoi", { "inconnue" })
		local ref = PlantLook.describe("prairie_common", {})
		expect(look.shape):toBe("prairie")
		expect(look.petals):toBe(ref.petals)
		expect(look.scale):toBe(ref.scale)
		expect(look.particles):toBe(false)
	end,

	["couleurs valides 0-255"] = function()
		for id in Config.Plants do
			local look = PlantLook.describe(id, { "golden", "frozen" })
			for _, c in { look.primary, look.secondary } do
				expect(#c):toBe(3)
				for _, v in c do
					expect(v >= 0 and v <= 255):toBe(true)
				end
			end
		end
	end,
}
