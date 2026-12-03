# Changelog

Toutes les évolutions notables de Lance-Graines. Format inspiré de [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/), versions en [SemVer](https://semver.org/lang/fr/).

## [1.0.0] - non publiée

Première version jouable, prête à publier (voir `docs/05-publication.md`).

### Gameplay
- Lancer de graine : maintenir puis relâcher (clic, gâchette R2 ou bouton tactile « Lancer »). Une jauge fait l'aller-retour et la graine suit une trajectoire avec effets d'atterrissage.
- 8 biomes de la Prairie au Ciel (de 0 à 1 000 000 m), 40 plantes, 5 raretés (Commune, Rare, Épique, Légendaire, Mythique) avec un tirage qui dépend de la distance et de la chance.
- Sac de plantes, jardin personnel de 6 à 24 cases (30 avec le pass), revenu de pièces par seconde, temps de pousse pour les plantes rares.
- Améliorations payées en pièces : force de lancer, cases de jardin.
- Météo toutes les 10 minutes (Soleil, Pluie, Neige, Orage, Aurore) avec des mutations : Dorée, Géante, Givrée, Arc-en-ciel (x10).

### Monde
- Carte générée par le code : place centrale, 6 parcelles de joueurs, couloir de lancer avec arches de biomes et décor.

### Rétention
- Sauvegarde ProfileStore avec verrouillage de session.
- Revenu hors-ligne (50 %, 8 h maximum) et écran « Bon retour ».
- Cadeau quotidien sur 7 jours (graine légendaire le 7e jour) et 3 quêtes du jour.
- Codes cadeaux (`LANCE`, `GRAINE`).
- Bonus sociaux : ami sur le serveur, membre du groupe Roblox (+5 %).

### Boutique
- 6 gamepasses : x2 Pièces, x2 Force, Lancer auto, +6 cases, VIP, Super Chance.
- 9 produits : Pack de départ, Boost chance 15 min, Pousse instantanée, Météo forcée, 4 packs de pièces, Graine mystère.
- Reçus traités une seule fois (rejeu sûr). Aucun achat ne bloque la progression.

### Interface
- HUD (pièces, revenu/s, portée, météo), panneaux Sac, Jardin, Améliorer, Quêtes, Cadeau et Boutique, adaptés au mobile.
- Accueil des nouveaux joueurs sans texte obligatoire : flèche animée vers le couloir, main qui mime « maintenir puis relâcher », bouton Sac qui brille jusqu'à la première plantation. Le mouvement réduit est respecté.

### Analytics
- Entonnoir d'accueil Roblox en 5 étapes : arrivée, premier lancer, première récolte, première plantation, première amélioration.
- Événements d'économie pour chaque source de pièces (jardin, quêtes, cadeau, codes, hors-ligne, achats) et chaque dépense (améliorations).

### Outils
- Projet Rojo 7, logique partagée testée hors Studio avec Lune (`lune run tests/run`), vérification de syntaxe (`lune run scripts/check-syntax`).
- Guide de publication pas à pas : `docs/05-publication.md`.
