# Lance-Graines : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** sortir le MVP jouable et monétisé de Lance-Graines sur Roblox, en 8 jalons testables.

**Architecture :** toute la logique de jeu (formules, tirages, économie) vit dans des modules Luau purs sous `src/shared/Logic`, sans API Roblox, donc testables hors Studio avec Lune. Le serveur est seul maître des données (pièces, force, jardin) ; le client n'envoie que des intentions (« je lance avec une charge de 0,8 ») par RemoteEvents, que le serveur valide. La carte est générée par script (pièces + couleurs) pour ne dépendre d'aucun asset externe au lancement.

**Tech Stack :** Luau, Rojo 7 (synchro fichiers → Studio), ProfileStore (sauvegarde, module vendu dans `src/server/Vendor`), Lune 0.10 (tests hors Studio), Roblox Studio pour la carte et la publication.

**Spec :** `docs/03-spec-lance-graines.md`

## Global Constraints
- Biomes et distances : Prairie 0 m, Verger 100 m, Désert 500 m, Marais 2 000 m, Montagne 10 000 m, Glacier 50 000 m, Volcan 250 000 m, Ciel 1 000 000 m.
- 5 raretés : Commune, Rare, Épique, Légendaire, Mythique ; 5 plantes par biome (une par rareté), 40 au total.
- Mutations : Dorée x2, Géante x3, Givrée x5, Arc-en-ciel x10.
- Météo toutes les 600 s : Soleil, Pluie, Neige, Orage, Aurore.
- Revenu hors-ligne plafonné à 8 h. Série de connexion de 7 jours, jour 7 = graine Légendaire. 3 quêtes par jour.
- Bonus : ami sur le serveur +10 % pièces, membre du groupe +5 %.
- Gamepasses : x2 Pièces 99 R$, x2 Force 149 R$, Lancer auto 199 R$, +6 cases 249 R$, VIP 399 R$ (+20 % chance), Super Chance 1 199 R$ (x2 chance).
- Developer products : Pack de départ 49 R$ (une fois), Boost chance 15 min 39 R$, Pousse instantanée 19 R$, Météo forcée 99 R$, Pièces 25/99/299/999 R$, Graine mystère 29 R$.
- Aucun achat ne bloque la progression. Pas de PvP, pas de vol, pas de trading, pas de rebirth dans le MVP.
- Premier lancer possible en moins de 15 s après l'arrivée, sans texte de tutoriel.
- Interface mobile d'abord : boutons de 44 px minimum.
- Moins de 300 plantes actives par serveur.
- Les modules de `src/shared/Logic` n'utilisent aucune API Roblox (`game`, `Instance`, `workspace`, `task`) : ils reçoivent temps et aléa en paramètres.
- Requires par chemin relatif (`require("./Config")`), compris par Lune et par Roblox (require-by-string).

## Décisions prises par ce plan (la spec ne les fixe pas)
| Sujet | Valeur |
|-------|--------|
| Revenu de base par biome (pièces/s, Commune) | 1, 5, 25, 120, 600, 3 000, 15 000, 80 000 |
| Multiplicateur de rareté | Commune x1, Rare x3, Épique x10, Légendaire x40, Mythique x200 |
| Poids de rareté | 60 / 25 / 10 / 4 / 1 |
| Chance | multiplie les poids de toutes les raretés sauf Commune |
| Distance d'un lancer | `force * (0.25 + 0.75 * charge)`, charge entre 0 et 1 |
| Force au niveau L | `40 * 1.6^L` (niveau 0 = 40 m max) |
| Coût du niveau de force L → L+1 | `floor(25 * 2.1^L)` pièces |
| Cases de jardin | 6 au départ, +2 par achat (max 24), +6 avec le pass |
| Coût d'une case n (7e = n 7) | `floor(100 * 3^(n-7))` pièces |
| Maturité après plantation | Commune 0, Rare 0, Épique 5 min, Légendaire 30 min, Mythique 2 h |
| Revenu hors-ligne | 50 % du revenu par seconde, plafond 8 h |
| Récompense quotidienne | jours 1 à 6 = revenu/s x 60, 120, 180, 300, 450, 600 secondes (min 50 pièces) ; jour 7 = graine Légendaire du meilleur biome débloqué |
| Série | un retrait par jour UTC ; série continue si le dernier retrait date de la veille UTC, sinon retour au jour 1 ; après le jour 7, on repart au jour 1 |
| Poids météo | Soleil 40, Pluie 25, Neige 15, Orage 15, Aurore 5 |
| Effet météo | au changement, chaque plante plantée sans mutation a 10 % de chance d'obtenir : Neige → Givrée, Orage → Dorée, Aurore → Arc-en-ciel ; Pluie divise par 2 le temps de maturité restant ; Soleil rien |
| Géante | 5 % de chance à la récolte |
| Quêtes | tirées parmi : lancer N fois (20), récolter N plantes (10), planter une Rare ou mieux (1), gagner N pièces (revenu/s x 300) ; récompense = revenu/s x 120 |

## Review Focus
1. **Données corrompues ou anciennes** : un profil sauvegardé avant l'ajout d'un champ doit se charger avec les valeurs par défaut, sans erreur (test `Data.reconcile`).
2. **Horloge qui recule** (dernière connexion dans le futur) : le revenu hors-ligne vaut 0, jamais négatif (test dans `Offline`).
3. **Client tricheur** : charge hors de [0, 1], NaN, lancers plus rapides que le temps de recharge (0,6 s) ou planter une plante qu'on n'a pas sont refusés côté serveur (tests `Validate`).
4. **Achat Robux rejoué** : le même `PurchaseId` traité deux fois ne crédite qu'une fois (test `Receipts.alreadyGranted`).
5. **Jardin plein** : récolter quand le sac est plein ou planter sans case libre renvoie un refus clair, la plante n'est pas perdue (tests `Garden`).

---

## Jalon 0 : mise en place du projet

### Task 0 : squelette Rojo + lanceur de tests

**Files :**
- Create : `default.project.json`, `rokit.toml`, `selene.toml`, `stylua.toml`, `.gitignore`
- Create : `src/shared/Logic/` (vide), `src/server/init.server.luau`, `src/client/init.client.luau`
- Create : `tests/run.luau`, `tests/expect.luau`

**Interfaces :**
- Produces : `expect(value)` avec `:toBe(x)`, `:toBeCloseTo(x, eps)`, `:toBeTruthy()`, `:toThrow()` ; `tests/run.luau` exécute chaque `tests/**/*.spec.luau` (chaque spec renvoie une table `{ [nom] = function() ... end }`) et sort avec le code 1 si un test échoue.
- Mapping Rojo : `src/shared` → `ReplicatedStorage.Shared`, `src/server` → `ServerScriptService.Server`, `src/client` → `StarterPlayer.StarterPlayerScripts.Client`.
- `rokit.toml` épingle `rojo = "rojo-rbx/rojo@7.5.1"`, `lune = "lune-org/lune@0.10.4"`, `stylua`, `selene`.

- [ ] **Step 1 :** écrire `tests/smoke.spec.luau` avec `["1 + 1 = 2"] = function() expect(1 + 1):toBe(2) end` et `["échec volontaire"]` qui attend `3`.
- [ ] **Step 2 :** `lune run tests/run` → 1 succès, 1 échec, code de sortie 1.
- [ ] **Step 3 :** retirer le test volontairement faux ; `lune run tests/run` → `1 passed, 0 failed`.
- [ ] **Step 4 :** `rojo build -o build/test.rbxl` réussit ; ouvrir dans Studio, Play : aucune erreur dans la sortie.
- [ ] **Step 5 :** commit `chore: squelette Rojo et lanceur de tests`.

---

## Jalon 1 : logique pure (testée hors Studio)

### Task 1 : Config et catalogue de plantes

**Files :** Create `src/shared/Logic/Config.luau` ; Test `tests/config.spec.luau`

**Interfaces :**
- Produces :
  - `Config.Biomes : { { id: string, name: string, minDistance: number, baseIncome: number } }` (ordre croissant)
  - `Config.Rarities : { { id: string, weight: number, mult: number, maturity: number } }`
  - `Config.Mutations : { [id]: { name: string, mult: number } }` avec ids `"golden"`, `"giant"`, `"frozen"`, `"rainbow"`
  - `Config.Plants : { [plantId]: { id: string, name: string, biome: string, rarity: string } }` (40 entrées, ids `"<biome>_<rarity>"`)
  - `Config.Weather : { { id: string, weight: number } }` avec ids `"sunny"`, `"rain"`, `"snow"`, `"storm"`, `"aurora"`
  - Constantes : `THROW_COOLDOWN = 0.6`, `OFFLINE_CAP = 8*3600`, `OFFLINE_RATE = 0.5`, `START_SLOTS = 6`, `MAX_SLOTS = 24`, `WEATHER_PERIOD = 600`, `MAX_PLANTS_PER_SERVER = 300`

- [ ] **Step 1 : tests** : 8 biomes dans l'ordre avec les distances des Global Constraints ; 40 plantes ; chaque biome a exactement une plante par rareté ; somme des poids de rareté = 100 ; `Mutations.rainbow.mult == 10`.
- [ ] **Step 2 :** `lune run tests/run` → échec (module absent).
- [ ] **Step 3 :** écrire `Config.luau` avec les valeurs du tableau « Décisions » ; noms français originaux des plantes (ex. « Pâquerette-fusée », « Cactus-lanterne »).
- [ ] **Step 4 :** tests verts.
- [ ] **Step 5 :** commit `feat: catalogue biomes, plantes, raretés`.

### Task 2 : lancer, biome, tirage de plante

**Files :** Create `src/shared/Logic/Throw.luau` ; Test `tests/throw.spec.luau`

**Interfaces :**
- Consumes : `Config`
- Produces :
  - `Throw.strengthAt(level: number): number`
  - `Throw.distance(strength: number, charge: number): number` (charge bornée à [0, 1])
  - `Throw.biomeAt(distance: number): string` (dernier biome dont `minDistance <= distance`)
  - `Throw.rollRarity(luck: number, rng: () -> number): string` (`rng` renvoie [0, 1))
  - `Throw.rollPlant(distance: number, luck: number, rng): string` (plantId)

- [ ] **Step 1 : tests** : `strengthAt(0) == 40` ; `distance(40, 1) == 40` ; `distance(40, 0) == 10` ; `distance(40, 1.5) == 40` ; `biomeAt(99) == "prairie"` ; `biomeAt(100) == "verger"` ; `biomeAt(5e6) == "ciel"` ; `rollRarity(1, function() return 0 end) == "common"` ; `rollRarity(1, function() return 0.9999 end) == "mythic"` ; sur 10 000 tirages avec un RNG à graine, chance 2 donne plus de non-Communes que chance 1.
- [ ] **Step 2 :** tests rouges.
- [ ] **Step 3 :** implémenter. Tirage pondéré : poids non-Commune x `luck`, puis parcours cumulatif.
- [ ] **Step 4 :** tests verts.
- [ ] **Step 5 :** commit `feat: formules de lancer et tirage`.

### Task 3 : économie (revenu, coûts, multiplicateurs)

**Files :** Create `src/shared/Logic/Economy.luau` ; Test `tests/economy.spec.luau`

**Interfaces :**
- Produces :
  - `Economy.plantIncome(plant: PlantState): number` où `PlantState = { id: string, mutations: {string}, plantedAt: number, readyAt: number }` ; mutations cumulées en multipliant.
  - `Economy.incomePerSecond(garden: {PlantState}, now: number, boosts: { coins2x: boolean, friend: boolean, group: boolean }): number` (ignore les plantes pas mûres ; x2, puis +10 % et +5 % additifs).
  - `Economy.strengthCost(level: number): number`, `Economy.slotCost(slotNumber: number): number`
  - `Economy.luck(boosts: { vip: boolean, superLuck: boolean, luckBoostUntil: number }, now: number): number` (VIP x1,2 ; Super Chance x2 ; boost 15 min x2 ; multiplicatifs)

- [ ] **Step 1 : tests** : Commune Prairie = 1/s ; Mythique Ciel dorée + géante = 80 000 × 200 × 2 × 3 ; plante avec `readyAt > now` compte 0 ; `coins2x + friend + group` sur 100/s = 230 ; `strengthCost(0) == 25` ; `slotCost(7) == 100` ; `luck({vip=true, superLuck=true, luckBoostUntil=0}, 0)` ≈ 2,4.
- [ ] **Step 2 → 5 :** rouge, implémenter, vert, commit `feat: économie`.

### Task 4 : hors-ligne, quotidien, quêtes, météo

**Files :** Create `src/shared/Logic/Offline.luau`, `Daily.luau`, `Quests.luau`, `Weather.luau` ; Tests `tests/offline.spec.luau`, `daily.spec.luau`, `quests.spec.luau`, `weather.spec.luau`

**Interfaces :**
- `Offline.earnings(incomePerSec: number, lastSeen: number, now: number): number`
- `Daily.status(state: { streak: number, lastClaimDay: number? }, now: number): { canClaim: boolean, day: number }` ; `Daily.claim(state, now): (newState, reward: { coins: number? , seedRarity: string? })` ; jour UTC = `floor(now / 86400)`
- `Quests.generate(dayIndex: number, incomePerSec: number, rng): { Quest }` (3 quêtes distinctes), `Quest = { kind: "throw"|"harvest"|"plantRare"|"earn", target: number, progress: number, reward: number, claimed: boolean }` ; `Quests.progress(quests, kind, amount): quests`
- `Weather.pick(rng): string` ; `Weather.apply(weatherId: string, garden: {PlantState}, now: number, rng): {PlantState}`

- [ ] **Step 1 : tests** :
  - Offline : 1 h à 10/s → 18 000 ; 20 h → plafonné à 8 h → 144 000 ; `lastSeen > now` → 0.
  - Daily : premier retrait → jour 1 ; retrait le lendemain UTC → jour 2 ; deux jours d'absence → jour 1 ; deux retraits le même jour → refus ; jour 7 → `seedRarity == "legendary"` puis jour 1 ensuite.
  - Quests : 3 quêtes de types différents ; `progress` ne dépasse pas `target`.
  - Weather : avec rng = 0, `apply("snow")` sur une plante sans mutation ajoute `"frozen"` ; une plante déjà mutée n'est pas touchée ; Pluie divise par 2 le temps restant.
- [ ] **Step 2 → 5 :** rouge, implémenter, vert, commit `feat: hors-ligne, quotidien, quêtes, météo`.

### Task 5 : validation et données joueur

**Files :** Create `src/shared/Logic/Validate.luau`, `src/shared/Logic/Data.luau` ; Tests `tests/validate.spec.luau`, `tests/data.spec.luau`

**Interfaces :**
- `Data.template(): Profile` où `Profile = { coins: number, strengthLevel: number, slots: number, bag: {string}, garden: {PlantState}, daily: {...}, quests: {...}, questDay: number, lastSeen: number, receipts: { [string]: boolean }, starterPackBought: boolean, luckBoostUntil: number, stats: { throws: number, harvests: number } }`
- `Data.reconcile(saved: table): Profile` (ajoute les champs manquants, garde les existants)
- `Validate.charge(x: any): number?` (nil si pas un nombre, NaN ou hors de [0, 1])
- `Validate.cooldown(lastThrow: number, now: number): boolean`
- `Validate.canPlant(profile, bagIndex: number): (boolean, string?)` ; raisons `"no_item"`, `"garden_full"`
- `Validate.canHarvest(profile): (boolean, string?)` ; raison `"bag_full"` (sac max 20)

- [ ] **Step 1 : tests** : cas du Review Focus 1, 3 et 5 ; `Validate.charge(0/0) == nil` ; `charge(1.2) == nil` ; `cooldown(10, 10.5) == false`.
- [ ] **Step 2 → 5 :** rouge, implémenter, vert, commit `feat: validation et modèle de données`.

**Point de contrôle jalon 1 :** `lune run tests/run` tout vert. Démo : aucune, c'est le moteur.

---

## Jalon 2 : serveur

### Task 6 : sauvegarde et remotes

**Files :** Create `src/server/Vendor/ProfileStore.luau` (copie de la version officielle MadStudio), `src/server/Services/DataService.luau`, `src/shared/Remotes.luau`

**Interfaces :**
- `Remotes` crée/récupère sous `ReplicatedStorage.Remotes` : RemoteEvents `Throw`, `Harvest`, `Plant`, `BuyStrength`, `BuySlot`, `ClaimDaily`, `ClaimQuest`, `RedeemCode` ; RemoteEvent serveur→client `State` (instantané du profil filtré) et `Toast`.
- `DataService.get(player): Profile?`, `DataService.update(player, fn: (Profile) -> ())` (applique puis renvoie `State`), `DataService.onLoaded: BindableEvent`
- Store : `"LanceGraines_v1"`, clé `"Player_" .. userId`, session locking ProfileStore, `Data.reconcile` au chargement, `lastSeen` mis à jour à la sortie.

- [ ] **Step 1 :** dans Studio (Game Settings → Security → Enable Studio Access to API Services), Play : la sortie affiche `Profil chargé` ; ajouter 100 pièces via la barre de commande ; Stop puis Play : les pièces sont toujours là.
- [ ] **Step 2 :** commit `feat: sauvegarde ProfileStore et remotes`.

### Task 7 : services de jeu

**Files :** Create `src/server/Services/ThrowService.luau`, `GardenService.luau`, `WeatherService.luau`, `UpgradeService.luau`

**Interfaces :**
- `ThrowService` : sur `Throw(charge)` → `Validate.charge`, `Validate.cooldown`, calcule distance avec `Throw.strengthAt(profile.strengthLevel)` (x2 pendant l'entraînement si pass x2 Force), tire la plante, ajoute au sac via `Validate.canHarvest`, déclenche `Toast` client `{ kind = "landed", distance, plantId }`.
- `GardenService` : `Plant(bagIndex)` (fixe `readyAt = now + maturity`), boucle 1 s qui crédite `Economy.incomePerSecond`, applique la limite `MAX_PLANTS_PER_SERVER`.
- `WeatherService` : toutes les 600 s `Weather.pick` puis `Weather.apply` sur tous les jardins ; attribut `ReplicatedStorage:SetAttribute("Weather", id)` ; `WeatherService.force(id, byPlayer)` pour le produit Météo forcée.
- `UpgradeService` : `BuyStrength`, `BuySlot` avec `Economy.strengthCost/slotCost`.

- [ ] **Step 1 :** test en Studio avec 2 joueurs (Test → Clients and Servers, 2) : lancer, récolter, planter, voir les pièces monter chez chacun ; envoyer depuis la console client `Remotes.Throw:FireServer(5)` → refusé, aucune plante ajoutée.
- [ ] **Step 2 :** commit `feat: services lancer, jardin, météo, améliorations`.

---

## Jalon 3 : client et sensations

### Task 8 : lancer jouable

**Files :** Create `src/client/Controllers/ThrowController.luau`, `src/client/Controllers/Effects.luau`

**Interfaces :**
- Maintenir clic / doigt / bouton manette → jauge 0 à 1 en 1,2 s (aller-retour) ; relâcher → `Remotes.Throw:FireServer(charge)`.
- À la réponse `Toast landed` : graine en arc (`TweenService`, hauteur = distance × 0,3, plafonnée), caméra qui suit puis revient, pousse de plante en 2 s avec particules couleur de rareté et son, texte de distance.
- Les très grandes distances (au-delà de la carte visible) : la graine part vers le ciel, fondu, et la plante apparaît dans la vitrine du biome atteint (pas de vrai trajet d'1 000 km).

- [ ] **Step 1 :** Play sur PC et en émulation mobile (Studio → Device) : premier lancer en moins de 15 s, sans lire de texte.
- [ ] **Step 2 :** commit `feat: lancer avec jauge, trajectoire et effets`.

### Task 9 : HUD, sac, jardin, boutique d'améliorations

**Files :** Create `src/client/UI/Hud.luau`, `Bag.luau`, `GardenUI.luau`, `Upgrades.luau`, `src/client/UI/Theme.luau`

- HUD : pièces (format 1,2 k / 3,4 M), revenu/s, distance max, météo en cours.
- Sac : liste des plantes récoltées, bouton « Planter le meilleur ».
- Jardin : cases sur la parcelle du joueur (6 parcelles par serveur, attribuées à l'arrivée), chiffres flottants de pièces.
- Boutons 44 px minimum, `UIScale` selon la taille d'écran.

- [ ] **Step 1 :** émulation iPhone SE et tablette : rien ne déborde, tous les boutons sont touchables.
- [ ] **Step 2 :** commit `feat: interface HUD, sac, jardin, améliorations`.

---

## Jalon 4 : la carte

### Task 10 : génération des biomes et des parcelles

**Files :** Create `src/server/World/WorldBuilder.luau`

- Bande de lancer en ligne droite depuis la zone de départ ; les 3 premiers biomes visibles physiquement (0 à 500 m) avec couleurs de sol propres ; au-delà, des « portails-vitrines » décoratifs pour chaque biome avec la distance requise affichée.
- 6 parcelles de jardin autour du spawn, 24 emplacements chacune.
- Éclairage et ciel changent avec l'attribut `Weather`.

- [ ] **Step 1 :** Play : on voit les 3 premiers biomes depuis le spawn ; les panneaux de distance sont lisibles.
- [ ] **Step 2 :** commit `feat: génération de la carte`.

**Point de contrôle jalons 2 à 4 : premier test jouable entre nous (version privée sur Roblox).**

---

## Jalon 5 : rétention

### Task 11 : quotidien, hors-ligne, quêtes, codes, bonus sociaux

**Files :** Create `src/server/Services/RetentionService.luau`, `src/client/UI/DailyUI.luau`, `src/client/UI/WelcomeBack.luau`, `src/client/UI/QuestsUI.luau`, `src/shared/Logic/Codes.luau` ; Test `tests/codes.spec.luau`

**Interfaces :**
- À la connexion : `Offline.earnings` crédité et affiché dans « Pendant ton absence » ; génération des quêtes si `questDay` a changé.
- `Codes.redeem(profileCodes: {[string]: boolean}, code: string, now: number): (ok: boolean, reward: number?, reason: string?)` ; codes en table avec date d'expiration ; insensible à la casse ; raisons `"unknown"`, `"used"`, `"expired"`.
- Bonus ami : `player:IsFriendsWith` testé à l'arrivée de chaque joueur ; bonus groupe : `player:IsInGroup(GROUP_ID)` (constante dans `Config`).

- [ ] **Step 1 : tests Codes** : code valide → récompense ; deux fois → `"used"` ; `"LANCE"` et `"lance"` équivalents ; expiré → `"expired"`.
- [ ] **Step 2 :** tests verts ; dans Studio, changer l'heure simulée (`Config.DEBUG_TIME_OFFSET`) pour vérifier série et hors-ligne.
- [ ] **Step 3 :** commit `feat: rétention quotidienne, quêtes et codes`.

---

## Jalon 6 : monétisation

### Task 12 : gamepasses, developer products, boutique

**Files :** Create `src/server/Services/ShopService.luau`, `src/shared/Logic/Receipts.luau`, `src/client/UI/Shop.luau` ; Modify `src/shared/Logic/Config.luau` (table `Monetization` avec les ids) ; Test `tests/receipts.spec.luau`

**Interfaces :**
- `Config.Monetization.Passes = { coins2x = id, strength2x = id, autoThrow = id, slots6 = id, vip = id, superLuck = id }`, `Config.Monetization.Products = { starter = id, luck15 = id, instantGrow = id, forceWeather = id, coins25 = id, coins99 = id, coins299 = id, coins999 = id, mysterySeed = id }` (ids remplis au Jalon 7, valeur `0` en attendant).
- `Receipts.alreadyGranted(profile, purchaseId: string): boolean`, `Receipts.mark(profile, purchaseId)` ; garder les 200 derniers ids.
- `ShopService` : `MarketplaceService.ProcessReceipt` qui renvoie `PurchaseGranted` seulement après `DataService.update` réussi, sinon `NotProcessedYet` ; passes vérifiés via `UserOwnsGamePassAsync` à l'arrivée et à `PromptGamePassPurchaseFinished`.
- Lancer auto : un lancer à charge 0,8 toutes les 2 s tant que le joueur est connecté.
- Pack de départ proposé seulement si `starterPackBought == false` et compte de moins de 3 jours de jeu.

- [ ] **Step 1 : tests Receipts** (Review Focus 4) : même id deux fois → crédité une fois ; plus de 200 ids → les plus anciens sortent.
- [ ] **Step 2 :** tests verts ; en Studio, achats de test (gratuits en Studio) de chaque pass et produit.
- [ ] **Step 3 :** commit `feat: boutique, gamepasses et developer products`.

---

## Jalon 7 : finitions et publication

### Task 13 : analytics, onboarding, publication

**Files :** Create `src/server/Services/AnalyticsService.luau` ; Modify `ThrowController`, `Hud`

- Entonnoir `AnalyticsService:LogOnboardingFunnelStepEvent` : 1 arrivée, 2 premier lancer, 3 première récolte, 4 première plantation, 5 premier achat d'amélioration.
- Économie : `LogEconomyEvent` pour chaque source et dépense de pièces.
- Onboarding : flèche animée vers la zone de lancer, main qui mime « maintenir puis relâcher », aucun texte obligatoire.

**Étapes de publication (avec toi dans Studio) :**
- [ ] File → Publish to Roblox : nom « Lance-Graines » (provisoire), genre Simulation, appareils PC + mobile + tablette + console.
- [ ] Creator Dashboard : créer les 6 gamepasses et 9 produits aux prix des Global Constraints, copier les ids dans `Config.Monetization`, republier.
- [ ] Questionnaire de maturité (classement du contenu) rempli.
- [ ] Icône 512×512 et 2 miniatures 1920×1080.
- [ ] Test privé avec 5 à 10 amis (accès privé ou lien), corrections.
- [ ] Passage en public, premier code (`LANCE`), groupe Roblox créé, `GROUP_ID` renseigné.
- [ ] commit `release: v1.0.0`, tag `v1.0.0`.

---

## Récapitulatif des jalons
| Jalon | Contenu | Démo |
|-------|---------|------|
| 0 | Squelette Rojo, tests | `lune run tests/run` |
| 1 | Logique pure | Tests verts |
| 2 | Serveur | Pièces qui montent et se sauvegardent |
| 3 | Client | Le lancer est fun |
| 4 | Carte | **Premier test jouable** |
| 5 | Rétention | Série, hors-ligne, quêtes, codes |
| 6 | Monétisation | Achats de test |
| 7 | Finitions | **Jeu publié** |
