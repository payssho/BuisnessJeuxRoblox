-- Point d'entrée client : démarre les contrôleurs et l'interface.

local ThrowController = require(script.Controllers.ThrowController)
local App = require(script.UI.App)

ThrowController.start()
App.start()

print("Lance-Graines client prêt")
