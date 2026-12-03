-- Point d'entrée client : démarre les contrôleurs.

local ThrowController = require(script.Controllers.ThrowController)

ThrowController.start()

print("Lance-Graines client prêt")
