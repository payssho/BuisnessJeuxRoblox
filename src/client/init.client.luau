-- Point d'entrée client : démarre les contrôleurs et l'interface.

-- Remotes.Toast d'abord : seul le premier gestionnaire reçoit les messages arrivés avant lui.
local ToastBus = require(script.ToastBus)
ToastBus.start()

local ThrowController = require(script.Controllers.ThrowController)
local App = require(script.UI.App)

ThrowController.start()
App.start()

print("Lance-Graines client prêt")
