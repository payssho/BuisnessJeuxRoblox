-- Point d'entrée serveur : démarre les services.

local WorldBuilder = require(script.World.WorldBuilder)
local WeatherVisuals = require(script.World.WeatherVisuals)
local DataService = require(script.Services.DataService)
local ThrowService = require(script.Services.ThrowService)
local GardenService = require(script.Services.GardenService)
local WeatherService = require(script.Services.WeatherService)
local UpgradeService = require(script.Services.UpgradeService)
local PlotService = require(script.Services.PlotService)
local RetentionService = require(script.Services.RetentionService)
local ShopService = require(script.Services.ShopService)
local SeasonService = require(script.Services.SeasonService)
local WheelService = require(script.Services.WheelService)
local RebirthService = require(script.Services.RebirthService)
local AnalyticsService = require(script.Services.AnalyticsService)

DataService.onLoaded.Event:Connect(function(player: Player, data)
	print(`Profil chargé : {player.Name} ({data.coins} pièces)`)
end)

-- La carte d'abord : PlotService a besoin des parcelles, et elles doivent exister avant les premiers profils.
WorldBuilder.build()
PlotService.start()
WeatherVisuals.start()

AnalyticsService.start() -- avant DataService : étape 1 de l'entonnoir posée à onLoaded
RetentionService.start() -- avant DataService : son écoute de onLoaded doit être branchée
ShopService.start() -- idem (vérification des passes à l'arrivée)
SeasonService.start()
WheelService.start()
DataService.start()
ThrowService.start()
GardenService.start()
WeatherService.start()
UpgradeService.start()
RebirthService.start()

print("Lance-Graines serveur prêt")
