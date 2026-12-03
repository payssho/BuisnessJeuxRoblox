# BuisnessJeuxRoblox

Studio de jeux Roblox : veille, concepts et code des jeux.

## Démarrer

1. Installer [Rokit](https://github.com/rojo-rbx/rokit) (gestionnaire d'outils).
2. Dans le dépôt : `rokit install` (installe Rojo, Lune, StyLua, Selene aux versions épinglées).
3. Lancer les tests (hors Studio) : `lune run tests/run`
   Vérifier la syntaxe de tout le code (y compris serveur/client Roblox) : `lune run scripts/check-syntax`
4. Synchroniser avec Studio : `rojo serve`, puis « Connect » dans le plugin Rojo de Roblox Studio.
5. Construire un place de test : `rojo build -o build/test.rbxl`
