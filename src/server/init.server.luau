-- Point d'entrée serveur : démarre les services.

local DataService = require(script.Services.DataService)
local ThrowService = require(script.Services.ThrowService)
local GardenService = require(script.Services.GardenService)
local WeatherService = require(script.Services.WeatherService)
local UpgradeService = require(script.Services.UpgradeService)

DataService.onLoaded.Event:Connect(function(player: Player, data)
	print(`Profil chargé : {player.Name} ({data.coins} pièces)`)
end)

DataService.start()
ThrowService.start()
GardenService.start()
WeatherService.start()
UpgradeService.start()

print("Lance-Graines serveur prêt")
