# Lance-Graines v1.2 : 8 biomes construits, progression rééquilibrée, Renaissance — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Construire physiquement les 8 biomes, ralentir la progression (aujourd'hui le Ciel est atteint en ~5 min de jeu) et ajouter la Renaissance (rebirth) qui devient nécessaire pour finir le jeu.

**Architecture:** Les formules restent dans `src/shared/Logic` (testées avec Lune) ; `scripts/simulate.luau` rejoue un joueur actif avec ces formules pour vérifier la courbe. Le monde reste généré par `WorldBuilder` à partir de `World` (géométrie pure, testée).

**Tech Stack:** Luau, Rojo 7.5.1, Lune 0.10.4.

**Spec:** demande de Marius du 2026-12-04 (« implémente tous les biomes, analyse le temps pour finir le jeu, analyse la pertinence du rebirth ») + `docs/03-spec-lance-graines.md`.

## Global Constraints
- Français pour tout texte joueur et commentaire ; pas d'assets ni de noms copiés.
- Logic sans API Roblox, `require("./X")`, testée ; serveur autoritaire ; mobile d'abord (≥ 44 px).
- `lune run tests/run` et `lune run scripts/check-syntax` verts avant chaque commit. Chaque implémenteur ne `git add` que ses propres fichiers (deux tâches tournent en parallèle).
- Ids Robux restent à 0 ; StudioBuy couvre tout.

## Mesure actuelle (simulation, joueur actif, 1 lancer / 1,6 s, charge 0,8)
Verger 0,2 min · Désert 0,3 · Marais 0,8 · Montagne 1,6 · Glacier 2,7 · Volcan 3,7 · **Ciel 5,5 min**. Cause : force ×1,6 par niveau pour un coût ×2,1, et la vente rapporte 60 s de revenu.

## Décisions
| Sujet | Décision |
|---|---|
| Courbe visée (temps de jeu actif cumulé) | Verger 3 min · Désert 10 min · Marais ~30 min · Montagne ~75 min · Glacier ~3 h · Volcan ~6-7 h · Ciel ~12-15 h (≈ 2 à 3 semaines à 45 min/jour). |
| Formules (trouvées par recherche sur grille avec la simulation) | `Throw.strengthAt(level) = 40 × 1,35^level` (× multiplicateur de Renaissance) ; `Economy.strengthCost(level) = floor(4000 × 1,8^level)` ; `Economy.slotCost(n) = floor(16000 × 2,6^(n−7))` ; `Economy.sellValue` = **10 s** de revenu (au lieu de 60), plancher 5. Résultat simulé : Verger 3 · Désert 10 · Marais 35 · Montagne 75 · Glacier 166 · Volcan 373 · Ciel 756 min. |
| Renaissance | Débloquée quand `coins ≥ Rebirth.cost(n) = 1 000 000 × 25^n` (n = renaissances déjà faites). Remet à zéro : pièces, niveau de force, cases (6), jardin, sac. Garde : passes, saison, roue (biomesSeen compris), cadeau du jour, quêtes, codes, stats, record de distance, goldenPending. Gain permanent : revenu × (1 + 0,5·n), force × (1 + 0,15·n), +1 tour de roue, +50 XP de saison, titre « Renaissance n » sur la parcelle. Sans Renaissance, le Volcan prend ~10 h et le Ciel n'est pas atteint en 25 h : la Renaissance est nécessaire (6 environ pour le Ciel). |
| Après le Ciel | Renaissances infinies (coût ×25), revenus multipliés : c'est la boucle de fin de jeu, avec saison, roue et quêtes. |
| Biomes construits | Les 8 biomes sont des bandes du couloir, à échelle visuelle : Prairie 0-100 studs, Verger 100-260, Désert 260-420, Marais 420-580, Montagne 580-740, Glacier 740-900, Volcan 900-1060, Ciel 1060-1220. Distance réelle → position : linéaire dans la bande Prairie/Verger jusqu'à 500 m, puis log dans chaque bande entre `minDistance` du biome et celui du suivant (Ciel : jusqu'à 5 000 000 m). Panneaux de distance réels (« 2 km », « 10 km »…). Les portails-vitrines disparaissent. |
| Décor par biome | Procédural (parts, pas d'asset) : Prairie fleurs et herbes ; Verger arbres fruitiers ; Désert cactus et dunes (Sand) ; Marais eau (Water material ou part bleue translucide) et roseaux ; Montagne rochers et sapins (Slate) ; Glacier pics de glace (Ice/Glacier) ; Volcan roches noires et rivières de lave (Neon orange, Basalt) ; Ciel îlots de nuages flottants et sol nuage blanc. Arche d'entrée avec le nom du biome. ≤ 1 500 parts au total. |
| Streaming | `Workspace.StreamingEnabled = false` dans `default.project.json` (carte de ~1 300 studs, les plantes au loin doivent être visibles pendant la caméra de suivi). |

## Review Focus
1. Vieux profil sans `rebirths` → 0 ; vieux niveau de force très haut (ancienne formule) : il reste valide (pas d'erreur), il garde son avance.
2. Double clic sur Renaissance : une seule renaissance, coût re-vérifié dans le même `DataService.update`.
3. Lancer depuis une parcelle ou depuis la place : atterrissage toujours dans la bonne bande du bon biome, jamais derrière le joueur.
4. Distances énormes (≥ 5 000 000 m, NaN) : atterrissage au bout du Ciel, sans erreur.

---

### Task 1: Rééquilibrage et Renaissance
**Files:** `src/shared/Logic/{Throw,Economy,Config,Data}.luau`, Create `src/shared/Logic/Rebirth.luau`, `tests/rebirth.spec.luau` (+ mise à jour des tests existants touchés par les formules), `scripts/simulate.luau` (réécrit : formules réelles + politique de renaissance, affiche les temps par biome), Create `src/server/Services/RebirthService.luau`, Modify `Remotes.luau` (+ `Rebirth`), `DataService` snapshot (+ `rebirths`), `GardenService`/`Economy.incomePerSecond` (multiplicateur), `ThrowService` (force × multiplicateur), `PlotService` (titre), Create `src/client/UI/RebirthUI.luau` (panneau avec gains/pertes, barre de progression vers le coût, bouton « Renaître » avec confirmation, confettis), Modify `Hud.luau` (bouton « Renaissance »), `Logic/Nudges.luau` (+ clé `rebirth`), `Labels.luau`, `App.luau`.
**Interfaces:** `Rebirth.cost(n): number`, `Rebirth.incomeMult(n): number`, `Rebirth.strengthMult(n): number`, `Rebirth.canRebirth(coins, n): boolean`, `Rebirth.apply(data): ()` (remet à zéro ce qui doit l'être, n += 1). Remote `Rebirth()` ; Toast `{ kind = "rebirth", n }`.
- [ ] Tests Rebirth (coûts, multiplicateurs, apply garde/efface les bons champs), tests Economy/Throw mis à jour aux nouvelles formules, Data (vieux profil → rebirths 0).
- [ ] `lune run scripts/simulate` : temps par biome dans ±30 % de la courbe visée ; coller la sortie dans le rapport.
- [ ] Serveur + UI ; check-syntax + tests verts ; commit `feat: progression rééquilibrée et Renaissance`.

### Task 2: Les 8 biomes construits
**Files:** `src/shared/Logic/World.luau` (BUILT_BIOMES = 8 bandes, `landingPoint` par bande, suppression de `showcaseBiomes` si plus utilisé), `tests/world.spec.luau`, `src/server/World/WorldBuilder.luau` (bandes, décor par biome, arches, panneaux, suppression des vitrines), `src/client/Controllers/Effects.luau` (MAX_FLIGHT_STUDS = longueur du couloir, durée de vol ≤ 2,2 s), `default.project.json` (StreamingEnabled false), `src/server/World/WeatherVisuals.luau` si la météo dépend de la longueur.
**Interfaces:** `World.bandOf(biomeId): { from: number, to: number }`, `World.landingPoint(fromX, distance): { x, z, far }` (même signature qu'avant ; `far` = au-delà du Verger).
- [ ] Tests : bandes contiguës et croissantes pour les 8 biomes ; chaque distance de `Config.Biomes[i].minDistance` atterrit au début de la bande i ; monotone ; NaN / énorme bornés au bout du Ciel ; x borné au couloir.
- [ ] WorldBuilder : décor procédural par biome (voir Décisions), budget ≤ 1 500 parts, rien dans le couloir de lancer (|x| < 20) sauf le sol.
- [ ] check-syntax + tests verts ; commit `feat: les 8 biomes construits le long du couloir`.
