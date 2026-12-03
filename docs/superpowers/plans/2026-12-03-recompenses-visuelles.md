# Lance-Graines v1.1 : plus beau, plus de Robux, plus de récompenses — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rendre les plantes beaucoup plus belles, ajouter un Pass Saison payant et de nouveaux achats Robux, et récompenser visuellement le joueur au maximum (pièces qui volent, révélations de rareté, confettis, flèches rouges qui indiquent quoi faire).

**Architecture:** Toute règle décidable sans Roblox va dans `src/shared/Logic` (testée avec Lune) : apparence des plantes (`PlantLook`), saison (`Season`), indices visuels (`Nudges`). Le rendu Roblox va dans `src/shared/Visuals/PlantModels.luau` (partagé serveur/client) et dans des modules client (`Controllers/PlantAnimator`, `UI/RewardFx`, `UI/Nudge`, `UI/SeasonUI`). Le serveur reste seul maître des données ; le client ne fait qu'afficher.

**Tech Stack:** Luau, Rojo 7.5.1, Lune 0.10.4 (`lune run tests/run`, `lune run scripts/check-syntax`), ProfileStore.

**Spec:** demande de Marius du 2026-12-03 (fil du projet) + `docs/03-spec-lance-graines.md` (monétisation, rétention). Cette demande est la spec ; ce plan en fixe les choix.

## Global Constraints
- Français pour tout texte joueur et tout commentaire. Pas de noms, personnages ou assets copiés d'autres jeux.
- Modules `src/shared/Logic/*` : aucune API Roblox, requires relatifs `require("./X")`, testés dans `tests/*.spec.luau`.
- Serveur autoritaire : un RemoteEvent ne porte qu'une intention, validée côté serveur (types, bornes, cooldown).
- Mobile d'abord : boutons ≥ 44 px, rien ne déborde à 375 px de large (UIScale existant).
- Performance : ≤ 300 plantes par serveur ; une plante de parcelle ≤ 14 parts ; ParticleEmitter seulement à partir d'Épique ; animations client seulement (jamais de boucle serveur par frame).
- `prefers-reduced-motion` n'existe pas sur Roblox : chaque effet plein écran dure ≤ 2,5 s et ne bloque jamais l'entrée (Active = false sur les calques d'effets).
- Aucun achat ne bloque la progression ; tout ce qui s'achète se gagne aussi (plus lentement), sauf la piste premium du pass qui n'est que cosmétique + bonus.
- Ids Robux à 0 tant que non créés ; le mode Studio (`Remotes.StudioBuy`, PR #3) doit couvrir les nouveaux pass et produits.
- `lune run tests/run` et `lune run scripts/check-syntax` verts avant chaque commit.

## Décisions
| Sujet | Décision |
|---|---|
| « Un pass payant » | **Pass Saison** : 20 paliers, piste gratuite + piste premium (gamepass `seasonPass`, 499 R$). XP : lancer 1, plantation 3, quête réclamée 25. Palier n = 40 + 10·(n−1) XP cumulés en plus du précédent. Saison = 28 jours à partir de `Config.Season.START` (unix), id = numéro de saison ; changer de saison remet XP et réclamations à zéro. |
| Récompenses du pass | Gratuit : pièces (revenu × secondes, plancher), graines d'un biome atteint, boost chance 15 min. Premium : plus de pièces, graines Épique/Légendaire, mutation Dorée garantie sur la prochaine plante plantée, titre « Jardinier de saison » affiché sur la parcelle. Palier 20 premium : graine Mythique. |
| Nouveaux achats Robux | Produits : `boost3x` (49 R$, pièces x3 pendant 10 min), `mysteryTriple` (79 R$, 3 graines mystère), `seasonSkip` (99 R$, +5 paliers d'XP). Pass : `seasonPass` (499 R$). |
| Plantes | Une silhouette par biome (Prairie marguerite, Verger arbuste à fruits, Désert cactus fleuri, Marais nénuphar à quenouilles, Montagne sapin-edelweiss, Glacier fleur de cristal, Volcan lys de feu, Ciel fleur-nuage flottante). La rareté ajoute pétales, taille, matériaux et lumière ; Épique+ : particules ; Légendaire+ : halo ; Mythique : orbes en orbite. Mutations : Dorée (Foil doré), Givrée (Ice bleuté + neige), Arc-en-ciel (pétales multicolores), Géante (x1,6). |
| Animation des plantes | Client seulement : balancement doux + respiration de la tête, rotation des orbes ; plantes taguées `LGPlant` via CollectionService. |
| Roue de la chance | Une roue de 8 cases : 1 tour gratuit par jour + 1 tour gratuit à chaque nouveau biome atteint pour la première fois (cumulables, stockés). Tour en plus : produit `wheelSpin` (25 R$). Le serveur tire la case, le client anime la roue jusqu'à elle (accélère, ralentit, tic-tac, confettis). Cases : pièces (revenu × 120 s), pièces (× 600 s), graine Épique, graine Légendaire, graine Mythique (rare), chance x2 15 min, pièces x3 10 min, Dorée garantie sur la prochaine plantation. Graines du meilleur biome atteint. |
| Objets aléatoires payants | Règle Roblox : `wheelSpin`, `mysterySeed` et `mysteryTriple` affichent leurs probabilités et sont masqués/refusés quand `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted` est vrai (vérifié côté serveur, transmis au client dans l'instantané). |
| Flèches rouges | Une flèche rouge qui rebondit au-dessus d'un bouton du HUD quand une action utile est possible : Améliorer (une amélioration abordable), Cadeau (réclamable), Quêtes (récompense réclamable), Pass (palier réclamable), Sac (sac plein ou plante plantable), Boutique (offre de départ dispo, ou boost x3/chance pas actif après un lancer Épique+). Dans les panneaux : flèche sur chaque bouton « Acheter/Réclamer » réalisable. |

## Review Focus
1. Profil ancien sans champ `season` / `nextGolden` / `coinsBoostUntil` : réconcilié sans erreur, saison à zéro.
2. Changement de saison pendant une session : les réclamations de l'ancienne saison ne débloquent rien dans la nouvelle.
3. Réclamer deux fois le même palier (double clic, remote rejoué) : une seule récompense.
4. Révélations et confettis empilés (lancer auto + achats) : file d'attente, jamais plus d'un effet plein écran à la fois, aucun calque qui reste affiché.
5. 300 plantes animées : l'animateur ne touche que les plantes à moins de 120 studs de la caméra.

---

### Task 1: Plantes travaillées

**Files:**
- Create: `src/shared/Logic/PlantLook.luau`, `tests/plantlook.spec.luau`
- Create: `src/shared/Visuals/PlantModels.luau`
- Create: `src/client/Controllers/PlantAnimator.luau`
- Modify: `src/server/Services/PlotService.luau` (buildPlant utilise PlantModels), `src/client/Controllers/Effects.luau` (growPlant utilise PlantModels), `src/client/init.client.luau` (démarre PlantAnimator)

**Interfaces:**
- Produces: `PlantLook.describe(plantId: string, mutations: { string }): Look` avec `Look = { shape: string, primary: {r,g,b}, secondary: {r,g,b}, petals: number, scale: number, glow: boolean, particles: boolean, halo: boolean, orbs: number, material: string, rainbow: boolean, frosted: boolean }` (couleurs 0-255, `material` ∈ "SmoothPlastic" | "Neon" | "Foil" | "Ice" | "Glass").
- Produces: `PlantModels.build(plantId: string, mutations: { string }, opts: { scale: number?, transparency: number?, ready: boolean? }): Model` — pivot au sol (base du modèle à Y = 0 du pivot), PrimaryPart = la tête, tag `LGPlant`, attribut `HeadHeight` (number).

- [ ] Tests `PlantLook` : chaque plant id de `Config.Plants` a une `shape` = son biome ; `petals` croît avec la rareté ; `particles` faux pour common/rare, vrai pour epic+ ; `halo` vrai pour legendary+ ; `orbs` > 0 seulement pour mythic ; mutation `gold` → material "Foil" ; `frozen` → "Ice" et `frosted` ; `rainbow` → `rainbow = true` ; `giant` → scale × 1,6 ; id inconnu → silhouette prairie common sans erreur.
- [ ] Implémenter `PlantLook` (palette par biome, réglages par rareté), tests verts.
- [ ] Implémenter `PlantModels.build` : 8 silhouettes procédurales (parts, pas de mesh externe), ≤ 14 parts, anchored, CanCollide/CanQuery/CanTouch faux ; PointLight si `glow` ; ParticleEmitter (texture sparkles existante) si `particles` ; halo = anneau Neon fin ; orbes = petites boules Neon (`Orb1..n`).
- [ ] PlotService et Effects utilisent `PlantModels.build` (Effects garde sa pousse ScaleTo, ses particules et son texte) ; la plaque de nom de PlotService reste.
- [ ] `PlantAnimator` : CollectionService `LGPlant`, RenderStepped à 30 Hz max, seulement à < 120 studs de la caméra ; balancement ±4° autour du pivot, tête qui « respire » (±4 %), orbes qui tournent ; ne déplace rien côté serveur (le client anime des copies locales : les plantes de parcelle sont rendues côté serveur, donc l'animateur applique un `PivotTo` local, ce qui est sans effet réseau).
- [ ] check-syntax + tests verts, commit `feat: plantes travaillées par biome, rareté et mutation, animées`.

### Task 2: Pass Saison et nouveaux achats Robux

**Files:**
- Create: `src/shared/Logic/Season.luau`, `tests/season.spec.luau`
- Modify: `src/shared/Logic/Config.luau` (Config.Season, nouveaux ids/prix), `src/shared/Logic/Data.luau` (+ `season = { id = 0, xp = 0, free = {}, premium = {} }`, `nextGolden = false`, `coinsBoostUntil = 0`), `src/shared/Logic/Economy.luau` (boost x3 dans `incomePerSecond` via `boosts.coins3x`), `tests/data.spec.luau`, `tests/economy.spec.luau`
- Modify: `src/shared/Remotes.luau` (+ `ClaimSeason`), `src/server/Services/ShopService.luau` (GRANTS boost3x, mysteryTriple, seasonSkip ; pass seasonPass), `src/server/Services/RetentionService.luau` ou nouveau `SeasonService.luau` (XP, réclamations), `GardenService` (consomme `nextGolden` à la plantation), `DataService` snapshot (+ season, coinsBoostUntil), PlotService (titre premium)
- Create: `src/client/UI/SeasonUI.luau` ; Modify: `Hud.luau` (bouton « Pass »), `Shop.luau` (nouvelles cartes), `Labels.luau`, `App.luau`

**Interfaces:**
- Produces: `Season.currentId(now: number): number`, `Season.tierOf(xp: number): number` (0..20), `Season.xpForTier(tier: number): number` (cumulé), `Season.reconcile(season, now): season` (remet à zéro si id différent), `Season.canClaim(season, tier: number, track: "free"|"premium", hasPremium: boolean): (boolean, string?)`, `Season.reward(tier: number, track: string): Reward` avec `Reward = { kind: "coins"|"seed"|"luck"|"golden"|"title", seconds: number?, floor: number?, rarity: string? }`.
- Produces: Remote `ClaimSeason(tier: number, track: string)` ; Toast `{ kind = "season", tier, track, reward }`.

- [ ] Tests `Season` : paliers (palier 1 à 40 XP, palier 2 à 90), plafond 20, reconcile change d'id → xp 0 et réclamations vides, canClaim refuse palier non atteint / déjà pris / premium sans pass / tier hors 1..20 ou non entier, reward palier 20 premium = seed mythic.
- [ ] Tests Data (vieux profil → champs ajoutés) et Economy (coins3x multiplie par 3, cumulable avec coins2x → x6).
- [ ] Implémenter logique + serveur (XP sur lancer/plantation/quête, réclamation validée dans un seul `DataService.update`, Studio couvre `seasonPass` et les 3 produits).
- [ ] SeasonUI : panneau défilant de 20 paliers (deux colonnes Gratuit / Premium), barre d'XP, bouton « Réclamer » par case, cadenas sur Premium sans pass avec bouton « Débloquer (499 R$) ».
- [ ] check-syntax + tests verts, commit `feat: Pass Saison payant et nouveaux achats Robux`.

### Task 3: Récompenses visuelles et flèches rouges

**Files:**
- Create: `src/shared/Logic/Nudges.luau`, `tests/nudges.spec.luau`
- Create: `src/client/UI/RewardFx.luau`, `src/client/UI/Nudge.luau`
- Modify: `Hud.luau` (pièces qui volent vers le compteur + compteur qui « pulse »), `Upgrades.luau`, `QuestsUI.luau`, `DailyUI.luau`, `SeasonUI.luau`, `Shop.luau`, `Bag.luau` (flèches sur boutons réalisables), `ThrowController.luau` / `ToastBus` abonnements (révélation Épique+), `App.luau`

**Interfaces:**
- Produces: `Nudges.compute(state: { [string]: any }, ctx: { now: number, lastRareAt: number? }): { [string]: boolean }` — clés `upgrades`, `daily`, `quests`, `season`, `bag`, `shop`.
- Produces: `RewardFx.coins(amount: number, fromScreen: Vector2?)`, `RewardFx.reveal(plantId: string, mutations: { string }?)`, `RewardFx.confetti(color: Color3?)`, `RewardFx.bump(gui: GuiObject)` ; file d'attente interne pour les effets plein écran.
- Produces: `Nudge.attach(button: GuiObject, key: string)`, `Nudge.set(key: string, on: boolean)` — flèche rouge (ImageLabel ou triangle de Frames) qui rebondit au-dessus du bouton, ZIndex au-dessus, Active = false.

- [ ] Tests `Nudges` : chaque clé vraie/fausse selon l'état (pièces ≥ coût de Force ou de case ; daily réclamable ; quête terminée non réclamée ; palier de saison réclamable ; sac plein ou plante plantable avec case libre ; boutique : offre de départ dans sa fenêtre et non achetée, ou lancer Épique+ il y a < 60 s sans boost actif).
- [ ] RewardFx : pièces (8 à 14 icônes qui volent jusqu'au compteur, compteur qui grossit puis revient), « +N » géant pour gros gains, révélation Épique+ (bandeau centré, rayons qui tournent, nom + rareté colorés, léger tremblement caméra ≤ 0,3 s, son), confettis (Frames colorées qui tombent) sur amélioration, achat, réclamation, palier de saison.
- [ ] Nudge sur les 6 boutons du HUD (+ « Pass ») et sur les boutons réalisables dans les panneaux ; recalcul à chaque instantané Store.
- [ ] check-syntax + tests verts, commit `feat: récompenses visuelles et flèches rouges`.

### Task 4: Roue de la chance et objets aléatoires conformes

**Files:**
- Create: `src/shared/Logic/Wheel.luau`, `tests/wheel.spec.luau`
- Modify: `Config.luau` (Config.Wheel : cases, poids, `wheelSpin` id/prix), `Data.luau` (+ `wheel = { lastFreeDay = -1, bonusSpins = 0, biomesSeen = {} }`), `tests/data.spec.luau`
- Create: `src/server/Services/WheelService.luau` ; Modify: `Remotes.luau` (+ `SpinWheel`), `ThrowService` (nouveau biome atteint → `bonusSpins += 1`, Toast `new_biome`), `ShopService` (GRANTS `wheelSpin` ; PolicyService pour `wheelSpin`/`mysterySeed`/`mysteryTriple`, y compris StudioBuy), `DataService` snapshot (+ `wheel`, `paidRandomRestricted`), `server init`
- Create: `src/client/UI/WheelUI.luau` ; Modify: `Hud.luau` (bouton « Roue » avec flèche rouge quand un tour est dispo, via `Nudges` clé `wheel`), `Shop.luau` (probabilités affichées, cartes masquées si restreint), `Labels.luau`, `App.luau`, `Nudges` (+ `wheel`)

**Interfaces:**
- Produces: `Wheel.SEGMENTS` (8 cases `{ id, kind, weight, ... }`), `Wheel.freeAvailable(wheel, dayIndex: number): boolean`, `Wheel.spinsAvailable(wheel, dayIndex): number`, `Wheel.pick(rng: () -> number): number` (index 1..8), `Wheel.odds(): { { id: string, percent: number } }` (somme 100), `Wheel.newBiomes(seen: { [string]: boolean }, maxDistance: number): { string }`.
- Produces: Remote `SpinWheel()` ; Toast `{ kind = "wheel", index, segment, reward }` ; Toast `{ kind = "new_biome", biome }`.

- [ ] Tests `Wheel` : poids → `odds` somme 100 ; `pick` couvre toutes les cases avec un rng déterministe (0, 0.999…) ; tour gratuit dispo une fois par jour ; bonus cumulés ; `newBiomes` renvoie seulement les biomes non vus dont la distance est atteinte (Prairie compte comme vue au départ).
- [ ] Serveur : `SpinWheel` consomme d'abord le tour gratuit du jour puis un bonus, tire la case et accorde la récompense dans un seul `DataService.update`, cooldown 4 s (durée de l'animation) ; refuse sans tour dispo.
- [ ] PolicyService : appel pcall au chargement du joueur (repli : restreint = false en Studio, true si l'appel échoue en ligne) ; ProcessReceipt et StudioBuy refusent `wheelSpin`/`mysterySeed`/`mysteryTriple` si restreint ; la boutique affiche « Probabilités » (pourcentages) pour ces 3 achats.
- [ ] WheelUI : roue dessinée en 8 parts colorées avec icône/texte, aiguille, rotation tween (≥ 3 tours, ralentissement Quint), tic à chaque case, révélation + confettis via RewardFx à l'arrêt ; bouton « Tourner » (gratuit) ou « Tour en plus (25 R$) » ; s'ouvre tout seul au premier nouveau biome (après la caméra du lancer).
- [ ] check-syntax + tests verts, commit `feat: roue de la chance quotidienne et à chaque nouveau biome`.

