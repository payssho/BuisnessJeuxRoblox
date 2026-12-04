-- Point d'entrée client : démarre les contrôleurs et l'interface.

-- Remotes.Toast d'abord : seul le premier gestionnaire reçoit les messages arrivés avant lui.
local ToastBus = require(script.ToastBus)
ToastBus.start()

local ThrowController = require(script.Controllers.ThrowController)
local PlantAnimator = require(script.Controllers.PlantAnimator)
local App = require(script.UI.App)

ThrowController.start()
PlantAnimator.start()
App.start()

print("Lance-Graines client prêt")
