# Roadmap et sprints

_Hypothèse : 1 à 2 personnes, environ 15 à 20 h par semaine. Sprints de 2 semaines._

## Vue d'ensemble

| Période | Objectif |
|---------|----------|
| 3 déc. → 14 déc. 2026 | Sprint 1 : boucle de base jouable |
| 15 déc. → 28 déc. 2026 | Sprint 2 : contenu, économie, monétisation |
| 29 déc. 2026 → 11 janv. 2027 | Sprint 3 : finitions, mobile, analytics, test fermé |
| ~13 janv. 2027 | **Sortie publique** |
| Janv. → fév. 2027 | Mise à jour chaque vendredi, trading en semaine 5 |
| Mars 2027 | Grosse mise à jour (rebirth + nouveau monde) et début du jeu n°2 (Foreuse Infinie) |

## Sprint 1 : boucle de base (3 → 14 déc.)
**But :** un joueur peut lancer, faire pousser, récolter, planter et gagner des pièces, et tout est sauvegardé.
- [ ] Structure du projet (Rojo + Git), conventions de code
- [ ] Lancer chargé + trajectoire + caméra qui suit
- [ ] Pousse de plante avec effets, ramassage
- [ ] Jardin : cases, plantation, revenu par seconde
- [ ] Sauvegarde (ProfileStore), anti-triche serveur
- [ ] 2 biomes et 10 plantes de test
**Définition de « fini » :** 10 min de jeu sans bug sur PC et mobile.

## Sprint 2 : contenu et argent (15 → 28 déc.)
- [ ] 8 biomes, ~40 plantes, 5 raretés
- [ ] Météo et mutations
- [ ] Boutique d'améliorations
- [ ] Gamepasses et developer products (`ProcessReceipt`)
- [ ] Récompense quotidienne, revenu hors-ligne, quêtes quotidiennes
- [ ] Codes
**Note :** les vacances de Noël sont le gros pic Roblox ; si possible, sortir une version « bêta publique » avant le 24 déc. pour en profiter, même incomplète.

## Sprint 3 : finitions et lancement (29 déc. → 11 janv.)
- [ ] Onboarding sans texte (premier lancer en moins de 15 s)
- [ ] Interface mobile, sons, musique libre de droits
- [ ] Entonnoir AnalyticsService
- [ ] Icône + miniatures (2 versions à tester)
- [ ] Test fermé avec 10 à 20 joueurs, corrections
- [ ] Page du jeu, groupe Roblox, serveur Discord

## Après la sortie
- **Chaque vendredi :** une nouveauté (plante limitée, météo, biome) + un code.
- **Semaine 3 :** classements (distance, plantes rares).
- **Semaine 5 :** trading de plantes.
- **Semaine 8 :** rebirth « Nouvelle saison ».
- **Pub :** 5 000 à 10 000 R$ en Sponsored Ads au lancement, puis réinvestir les gains si D1 ≥ 15 %.

## Règles de décision
- Si D1 < 10 % après 2 semaines : on corrige la boucle et l'onboarding avant d'ajouter du contenu.
- Si D1 ≥ 15 % mais conversion < 1 % : on retravaille la boutique et les prix.
- Si une nouvelle vague apparaît dans le top 20 : prototype en 1 semaine avec le kit de modules réutilisables.

## Kit réutilisable (pour sortir un jeu par mois ensuite)
Parcelle + revenu passif, sauvegarde, boutique / gamepasses / produits, récompenses quotidiennes, codes, quêtes, météo / événements, interface mobile, analytics.
