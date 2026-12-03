# Spec : Lance-Graines (MVP)

_Statut : brouillon v0.1, 3 décembre 2026._

## Problème et objectif
Les joueurs Roblox de 9 à 15 ans adorent les simulateurs de collection où un geste simple fait monter des chiffres. Les jeux actuels se ressemblent tous (lancer de nourriture, vol d'œufs). Lance-Graines leur donne la même gratification immédiate avec un monde végétal, de la météo qui crée des moments collectifs et du revenu hors-ligne qui les fait revenir.

**Objectif business :** atteindre 1 000 joueurs simultanés en pointe dans les 6 semaines suivant la sortie et un revenu de 50 000 R$ par mois (≈ 190 $), puis réinvestir en pub Roblox.

## Non-objectifs (MVP)
- Pas de combat ni de PvP.
- Pas de vol entre joueurs.
- Pas de trading au lancement (prévu semaine 5 après la sortie).
- Pas de rebirth au lancement (première grosse mise à jour).

## Joueur cible
Enfant ou ado sur mobile (60 % et plus du trafic Roblox), sessions de 10 à 20 min, joue avec 1 ou 2 amis.

## Boucle de jeu
1. **Charger** : maintenir le clic / le doigt, une jauge monte (la force).
2. **Lancer** : la graine part en arc, la caméra la suit, traînée lumineuse.
3. **Pousser** : à l'atterrissage, la plante sort de terre en 2 s avec particules et son.
4. **Récolter** : toucher la plante, elle vole vers l'inventaire.
5. **Planter** : la poser sur une case du jardin. Elle produit des pièces par seconde (chiffres flottants).
6. **Améliorer** : force de lancer, cases de jardin, sac de graines, chance.

## User stories (MVP)
- En tant que nouveau joueur, je lance ma première graine dans les 15 s après mon arrivée sans lire de tutoriel.
- En tant que joueur, je vois la distance de mon lancer et le prochain biome à atteindre.
- En tant que joueur, je gagne des pièces même déconnecté (plafond 8 h) et je vois un écran « Pendant ton absence » au retour.
- En tant que joueur, je reçois une récompense de connexion qui grandit sur 7 jours.
- En tant que joueur, quand la météo change, toutes mes plantes ont une chance de muter et tout le serveur le voit.
- En tant que joueur, je peux équiper automatiquement mes meilleures plantes (« Planter le meilleur »).
- En tant que joueur avec un ami sur le serveur, je gagne +10 % de pièces.

## Contenu au lancement
- **8 biomes** gatés par la distance : Prairie (0 m), Verger (100 m), Désert (500 m), Marais (2 km), Montagne (10 km), Glacier (50 km), Volcan (250 km), Ciel (1 000 km).
- **~40 plantes** (5 par biome) en 5 raretés : Commune, Rare, Épique, Légendaire, Mythique.
- **4 mutations** : Dorée x2, Géante x3, Givrée x5, Arc-en-ciel x10.
- **Météo** toutes les 10 min : Soleil, Pluie (pousse rapide), Neige (Givrée), Orage (Dorée), Aurore rare (Arc-en-ciel).

## Monétisation

### Gamepasses (achat unique)
| Pass | Prix | Effet |
|------|------|-------|
| x2 Pièces | 99 R$ | Double tout le revenu |
| x2 Force | 149 R$ | Double l'entraînement |
| Lancer auto | 199 R$ | Lance seul pendant que tu joues ailleurs |
| +6 cases de jardin | 249 R$ | Plus de plantes actives |
| VIP | 399 R$ | Tag, zone VIP, +20 % chance, chat coloré |
| Super Chance | 1 199 R$ | x2 chance de rareté (pass « ancre ») |

### Developer products (rachetables)
| Produit | Prix | Effet |
|---------|------|-------|
| Pack de départ | 49 R$ (une fois, nouveaux joueurs) | Pièces + 1 graine Épique + boost 30 min |
| Boost chance 15 min | 39 R$ | x2 chance |
| Pousse instantanée | 19 R$ | Fait mûrir toutes les plantes |
| Météo forcée | 99 R$ | Déclenche un Orage pour tout le serveur (moment social, le nom de l'acheteur s'affiche) |
| Packs de pièces | 25 / 99 / 299 / 999 R$ | Monnaie |
| Graine mystère | 29 R$ | Tirage avec raretés affichées |

Règle : aucun achat ne bloque la progression ; tout ce qui s'achète se gagne aussi en jouant (plus lentement).

## Rétention
- Récompense de connexion sur 7 jours (le 7e jour : graine Légendaire).
- Revenu hors-ligne plafonné à 8 h (on peut acheter ou gagner un plafond plus haut).
- Quêtes quotidiennes : 3 par jour, renouvelées à minuit (heure serveur).
- Timers étalés : plantes rares qui mûrissent en 30 min puis 2 h, pour inciter à une 2e session.
- Codes publiés sur Discord / TikTok à chaque mise à jour.
- Bonus groupe Roblox : +5 % de pièces pour les membres.
- Événement hebdo (vendredi) : nouveau biome, plante limitée ou météo spéciale.

## Exigences techniques
- Luau, structure serveur / client avec RemoteEvents validés côté serveur (anti-triche sur la distance et les pièces).
- ProfileStore (ou équivalent) pour la sauvegarde : session locking, sauvegarde auto toutes les 60 s.
- MarketplaceService : `ProcessReceipt` idempotent pour les developer products.
- Interface adaptée mobile d'abord (gros boutons, 44 px minimum).
- Analytics : `AnalyticsService` pour l'entonnoir (premier lancer, premier plant, premier achat) et les événements d'économie.
- Performances : moins de 300 plantes actives par serveur, pooling des particules.

## Indicateurs de succès
| Indicateur | Cible à 4 semaines | Repère |
|------------|--------------------|--------|
| D1 | 20 % | Médiane marché ~10 % |
| D7 | 5 % | Médiane ~1,2 % |
| Durée moyenne de session | 15 min | Seuil où la monétisation décolle |
| Sessions par jour | 2 | Médiane 2,0 |
| Conversion payeurs | 3 % | |
| Premier lancer en moins de 15 s | 95 % des nouveaux | |

## Questions ouvertes
- Nom final et icône : à tester en A/B avec l'outil de miniatures de Roblox.
- Faut-il un tapis / une machine d'entraînement visible (clips TikTok) ou des améliorations seulement en boutique ?
- Budget pub au lancement (proposition : 5 000 à 10 000 R$).
