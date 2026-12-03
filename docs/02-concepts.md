# Concepts de jeux originaux

Chaque concept reprend des **mécaniques** qui marchent (pas de noms, personnages ou assets d'autres jeux). Notes sur 5 : potentiel (joueurs + revenu) et faisabilité pour un dev solo ou un binôme.

| Rang | Concept | Inspiré de | Potentiel | Faisabilité | Délai MVP |
|------|---------|-----------|-----------|-------------|-----------|
| 1 | **Lance-Graines** | Lancer pour attraper + ferme à mutations | 5 | 5 | 5 à 6 sem. |
| 2 | **Aspi-Bestioles** | Collection d'animaux + raid léger | 4 | 4 | 6 sem. |
| 3 | **Foreuse Infinie** | Idle tycoon + biomes en profondeur | 4 | 4 | 6 à 7 sem. |
| 4 | **Pêcheurs de Nuages** | Pêche + RNG + bestiaire | 3 | 4 | 6 sem. |
| 5 | **Nuits du Phare** | Survie coop à nuits | 4 | 2 | 10 sem. et plus |

---

## 1. Lance-Graines (prioritaire)

**Pitch :** tu lances des graines le plus loin possible. Là où elles tombent, une plante magique pousse dans le biome atteint. Tu récoltes la plante, tu la replantes dans ton jardin, elle rapporte des pièces chaque seconde. Plus tu lances loin, plus les biomes et les plantes sont rares.

- **Boucle 30 s :** charger le lancer → la graine vole (caméra qui suit) → pousse en accéléré avec particules → ramasser → planter → pièces qui pleuvent.
- **Progression :** force de lancer (entraînement + améliorations), 8 biomes au lancement, raretés Commune à Mythique, mutations météo (doré, géant, arc-en-ciel, givré).
- **Différenciation :** météo dynamique toutes les 10 min qui mute les plantes de tout le serveur (moment collectif), revenu hors-ligne, trading de plantes dès la semaine 5.
- **Pourquoi n°1 :** colle à la vague la plus forte du moment, très gratifiant visuellement, code simple (physique de projectile + parcelles + DataStore).

## 2. Aspi-Bestioles

**Pitch :** équipé d'un aspirateur dorsal, tu aspires des petites bêtes qui courent dans des zones de plus en plus folles, puis tu les relâches dans ton vivarium où elles produisent de la monnaie.

- **Boucle :** aspirer (rayon + puissance) → sac plein → vider au vivarium → améliorer sac / rayon.
- **Twist social :** « invasion » : une fois par heure, tu peux aspirer 1 bestiole dans le vivarium d'un autre joueur (il est prévenu et peut la récupérer). Tension du vol sans la frustration.
- **Risque :** proche de nombreux simulateurs existants : il faut une vraie identité visuelle.

## 3. Foreuse Infinie

**Pitch :** tu pilotes une foreuse qui creuse vers le bas. Chaque couche est un biome (terre, cristal, lave, ruines, noyau). Les minerais remontent seuls par tapis roulant même quand tu es déconnecté.

- **Boucle :** creuser → collecter → améliorer la foreuse → atteindre la couche suivante ; rebirth « Nouveau forage » avec multiplicateur.
- **Force :** idle pur, excellent pour le revenu hors-ligne et les sessions courtes répétées.
- **Faiblesse :** moins de moments viraux à filmer ; tendance moins « chaude » que les animaux.

## 4. Pêcheurs de Nuages

**Pitch :** sur des îles flottantes, tu pêches des créatures dans les nuages. Mini-jeu de timing, raretés, bestiaire, tempêtes qui font apparaître des espèces secrètes.

- **Force :** le format pêche tient dans la durée (Fisch, Fish It!).
- **Faiblesse :** marché déjà bien servi, potentiel viral plus faible.

## 5. Nuits du Phare

**Pitch :** 4 à 6 joueurs gardent un phare sur une île pendant 30 nuits ; le jour ils récoltent, la nuit ils défendent la lumière.

- **Force :** le format « survivre X nuits » a fait des pics à 2 M+ (99 Nights).
- **Faiblesse :** IA d'ennemis, équilibrage coop, contenu narratif : trop lourd pour un premier jeu. À garder pour plus tard.

---

## Recommandation

Commencer par **Lance-Graines** et viser une sortie avant fin janvier 2027. En parallèle, garder la **Foreuse Infinie** comme deuxième jeu : elle réutilise 60 % du code (parcelle, revenu passif, DataStore, boutique, récompenses quotidiennes). Construire dès le départ un « kit » de modules réutilisables pour sortir un jeu par mois ensuite.
