-- Point d'entrée serveur : démarre les services.

local DataService = require(script.Services.DataService)

DataService.onLoaded.Event:Connect(function(player: Player, data)
	print(`Profil chargé : {player.Name} ({data.coins} pièces)`)
end)

DataService.start()

print("Lance-Graines serveur prêt")
