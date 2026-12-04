--!strict
local expect = require("./expect")
local Config = require("../src/shared/Logic/Config")
local World = require("../src/shared/Logic/World")

return {
	["6 parcelles, 3 par côté, sans chevauchement"] = function()
		local left, right = 0, 0
		for i = 1, World.PLOT_COUNT do
			local c = World.plotCenter(i)
			if c.x < 0 then
				left += 1
			else
				right += 1
			end
			for j = i + 1, World.PLOT_COUNT do
				local d = World.plotCenter(j)
				local overlapX = math.abs(c.x - d.x) < World.PLOT_SIZE_X
				local overlapZ = math.abs(c.z - d.z) < World.PLOT_SIZE_Z
				expect(overlapX and overlapZ):toBe(false)
			end
		end
		expect(left):toBe(3)
		expect(right):toBe(3)
	end,
	["parcelles hors du couloir de lancer et proches du spawn"] = function()
		for i = 1, World.PLOT_COUNT do
			local c = World.plotCenter(i)
			expect(math.abs(c.x) - World.PLOT_SIZE_X / 2 >= 10):toBe(true)
			expect(c.z + World.PLOT_SIZE_Z / 2 <= 0):toBe(true)
			local nearest = math.sqrt((math.abs(c.x) - World.PLOT_SIZE_X / 2) ^ 2 + (c.z + World.PLOT_SIZE_Z / 2) ^ 2)
			expect(nearest <= 90):toBe(true)
		end
	end,
	["plotCenter refuse un index invalide"] = function()
		expect(function()
			World.plotCenter(0)
		end):toThrow()
		expect(function()
			World.plotCenter(7)
		end):toThrow()
	end,
	["30 emplacements distincts dans la parcelle"] = function()
		expect(World.PAD_COLUMNS * World.PAD_ROWS):toBe(Config.MAX_TOTAL_SLOTS)
		local seen: { [string]: boolean } = {}
		for slot = 1, Config.MAX_TOTAL_SLOTS do
			local o = World.padOffset(slot)
			local key = `{o.x},{o.z}`
			expect(seen[key]):toBe(nil)
			seen[key] = true
			expect(math.abs(o.x) + World.PAD_SIZE / 2 <= World.PLOT_SIZE_X / 2):toBe(true)
			expect(math.abs(o.z) + World.PAD_SIZE / 2 <= World.PLOT_SIZE_Z / 2):toBe(true)
		end
	end,
	["emplacement 1 en haut à gauche, 30 en bas à droite"] = function()
		local first, last = World.padOffset(1), World.padOffset(30)
		expect(first.x):toBe(-12.5)
		expect(first.z):toBe(9)
		expect(last.x):toBe(12.5)
		expect(last.z):toBe(-9)
	end,
	["padOffset refuse 0 et 31"] = function()
		expect(function()
			World.padOffset(0)
		end):toThrow()
		expect(function()
			World.padOffset(31)
		end):toThrow()
	end,
	["distanceLabel en m puis km"] = function()
		expect(World.distanceLabel(0)):toBe("0 m")
		expect(World.distanceLabel(100)):toBe("100 m")
		expect(World.distanceLabel(500)):toBe("500 m")
		expect(World.distanceLabel(2000)):toBe("2 km")
		expect(World.distanceLabel(250000)):toBe("250 km")
		expect(World.distanceLabel(1000000)):toBe("1 000 km")
	end,
	["signText des biomes"] = function()
		expect(World.signText(Config.Biomes[2])):toBe("Verger — 100 m")
		expect(World.signText(Config.Biomes[4])):toBe("Marais — 2 km")
	end,
	["8 bandes contiguës et croissantes de 0 à 1220, une par biome dans l'ordre"] = function()
		expect(#World.BUILT_BIOMES):toBe(#Config.Biomes)
		local prev = 0
		for i, b in World.BUILT_BIOMES do
			expect(b.id):toBe(Config.Biomes[i].id)
			expect(b.from):toBe(prev)
			expect(b.to > b.from):toBe(true)
			expect(World.bandOf(b.id).from):toBe(b.from)
			expect(World.bandOf(b.id).to):toBe(b.to)
			prev = b.to
		end
		expect(prev):toBe(1220)
		expect(function()
			World.bandOf("inconnu")
		end):toThrow()
	end,
	["chaque biome et rareté a une couleur"] = function()
		for _, b in Config.Biomes do
			expect(World.BiomeColors[b.id] ~= nil):toBe(true)
		end
		for _, r in Config.Rarities do
			expect(World.RarityColors[r.id] ~= nil):toBe(true)
		end
	end,
	["coinPopupText"] = function()
		expect(World.coinPopupText(0)):toBe(nil)
		expect(World.coinPopupText(-5)):toBe(nil)
		expect(World.coinPopupText(0 / 0)):toBe(nil)
		expect(World.coinPopupText(42)):toBe("+42")
		expect(World.coinPopupText(1234)):toBe("+1,2 k")
	end,
	["ownerSignText"] = function()
		expect(World.ownerSignText(nil)):toBe("Parcelle libre")
		expect(World.ownerSignText("")):toBe("Parcelle libre")
		expect(World.ownerSignText("Léa")):toBe("Jardin de Léa")
		expect(World.ownerSignText("Léa", "Jardinier de saison")):toBe("Jardin de Léa\nJardinier de saison")
		expect(World.ownerSignText(nil, "Jardinier de saison")):toBe("Parcelle libre")
	end,
	["plantVisual : pousse puis mûre, néon légendaire/mythique"] = function()
		local growing = World.plantVisual({ id = "prairie_epic", readyAt = 200 }, 100)
		expect(growing.ready):toBe(false)
		expect(growing.scale < 1):toBe(true)
		expect(growing.transparency > 0):toBe(true)
		expect(growing.neon):toBe(false)
		local ripe = World.plantVisual({ id = "verger_legendary", readyAt = 100 }, 100)
		expect(ripe.ready):toBe(true)
		expect(ripe.scale):toBe(1)
		expect(ripe.neon):toBe(true)
		expect(World.plantVisual({ id = "ciel_mythic", readyAt = 0 }, 1).neon):toBe(true)
		expect(World.plantVisual({ id = "inconnu", readyAt = 0 }, 1).neon):toBe(false)
	end,
	["gardenSignature change avec la maturité, les mutations et les emplacements"] = function()
		local garden = { { id = "prairie_epic", mutations = {}, readyAt = 200 } }
		local a = World.gardenSignature(garden, 6, 100)
		expect(World.gardenSignature(garden, 6, 150)):toBe(a)
		expect(World.gardenSignature(garden, 6, 200) ~= a):toBe(true)
		expect(World.gardenSignature(garden, 7, 100) ~= a):toBe(true)
		local mutated = { { id = "prairie_epic", mutations = { "golden" }, readyAt = 200 } }
		expect(World.gardenSignature(mutated, 6, 100) ~= a):toBe(true)
	end,
	["éclairage pour chaque météo, orage avec éclairs, repli ensoleillé"] = function()
		for _, w in Config.Weather do
			expect(World.Lighting[w.id] ~= nil):toBe(true)
		end
		expect(World.lightingFor("storm").lightning):toBe(true)
		expect(World.lightingFor("sunny").lightning):toBe(false)
		expect(World.lightingFor("inconnue")):toBe(World.Lighting.sunny)
		expect(World.lightingFor(nil)):toBe(World.Lighting.sunny)
		expect(World.lightingFor("rain").brightness < World.lightingFor("sunny").brightness):toBe(true)
		expect(World.lightingFor("rain").atmosphereDensity > World.lightingFor("sunny").atmosphereDensity):toBe(true)
	end,
	["lancer : toujours dans le couloir, 1 m = 1 stud dans la Prairie"] = function()
		local a = World.landingPoint(30, 50)
		expect(a.x):toBe(World.LANE_HALF_WIDTH - World.LANDING_MARGIN)
		expect(a.z):toBe(50)
		expect(a.far):toBe(false)
		local b = World.landingPoint(-100, 250)
		expect(b.x):toBe(-(World.LANE_HALF_WIDTH - World.LANDING_MARGIN))
		expect(b.far):toBe(false)
		expect(World.landingPoint(0, Config.Biomes[3].minDistance).far):toBe(true)
		expect(World.landingPoint(0, Config.Biomes[3].minDistance - 1).far):toBe(false)
		expect(b.z > 100 and b.z < 260):toBe(true)
		expect(World.landingPoint(0, 1).z):toBe(World.LANDING_MIN_Z)
		expect(World.landingPoint(0, 0 / 0).z):toBe(World.LANDING_MIN_Z)
		expect(World.landingPoint(0, -50).z):toBe(World.LANDING_MIN_Z)
		expect(World.landingPoint(0 / 0, 100).x):toBe(0)
	end,
	["la distance minimale de chaque biome atterrit au début de sa bande"] = function()
		for i, biome in Config.Biomes do
			local p = World.landingPoint(0, biome.minDistance)
			local band = World.BUILT_BIOMES[i]
			if biome.minDistance == 0 then
				expect(p.z):toBe(World.LANDING_MIN_Z)
			else
				expect(math.abs(p.z - band.from) < 1e-6):toBe(true)
			end
			expect(p.far):toBe(biome.minDistance >= Config.Biomes[3].minDistance)
			-- Juste au-dessus : dans la même bande.
			local q = World.landingPoint(0, biome.minDistance * 1.2 + 1)
			expect(q.z >= band.from and q.z < band.to):toBe(true)
		end
	end,
	["lancer : monotone, jamais derrière, borné au bout du Ciel"] = function()
		local lastZ = World.LANE_LENGTH - World.LANE_END_MARGIN
		local prev = 0
		for _, d in { 0, 6, 50, 99, 100, 250, 500, 501, 600, 2000, 5000, 10000, 49999, 50000, 250000, 999999, 1000000, 2500000, 5000000 } do
			local p = World.landingPoint(0, d)
			expect(p.z >= prev):toBe(true)
			expect(p.z <= lastZ):toBe(true)
			prev = p.z
		end
		expect(World.landingPoint(0, 5000000).z):toBe(lastZ)
		expect(World.landingPoint(0, 5e12).z):toBe(lastZ)
		expect(World.landingPoint(0, math.huge).z):toBe(lastZ)
		expect(World.landingPoint(0, 0 / 0).z):toBe(World.LANDING_MIN_Z)
	end,
	["zForDistance : un panneau à 2 km est au début du Marais, 10 km au début de la Montagne"] = function()
		expect(World.zForDistance(2000)):toBe(World.bandOf("marais").from)
		expect(World.zForDistance(10000)):toBe(World.bandOf("montagne").from)
		expect(World.zForDistance(100)):toBe(100)
		expect(World.zForDistance(500)):toBe(World.bandOf("desert").from)
	end,
}
