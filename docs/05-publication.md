# Publier Lance-Graines : guide pas à pas

Ce guide part du code de la branche `feat/lance-graines` et va jusqu'au jeu public. Compte environ une soirée pour les étapes 1 à 6, puis une à deux semaines de test privé avant l'étape 9.

Coche chaque case au fur et à mesure.

---

## 1. Vérifications finales (dans le dépôt)

- [ ] **Horloge de test remise à zéro** : dans `src/shared/Logic/Config.luau`, `Config.DEBUG_TIME_OFFSET = 0`. (Elle est ignorée en ligne, mais ne publie pas avec une valeur de test.)
- [ ] **Tests verts** : `lune run tests/run` affiche `0 failed`, et `lune run scripts/check-syntax` affiche `0 erreur(s)`.
- [ ] **Dates des codes** : dans `src/shared/Logic/Codes.luau`, `LANCE` expire le 01/01/2027 et `GRAINE` le 31/01/2027. Si tu publies plus tard, repousse ces dates (horodatage unix : un site comme epochconverter.com fait la conversion).
- [ ] **Construire le place** : `rojo build -o build/lance-graines.rbxl`, puis ouvre ce fichier dans Roblox Studio. (Tu peux aussi garder `rojo serve` et le plugin Rojo connecté : le résultat est le même.)

La carte est générée par le code au lancement du serveur. Le fichier `.rbxl` paraît donc presque vide dans Studio, et c'est normal.

## 2. Première publication (Studio)

1. **File → Publish to Roblox**.
2. Choisis **Create new experience** (créer une expérience).
3. Nom : **Lance-Graines** (provisoire, modifiable plus tard).
4. Description courte :
   > Lance tes graines le plus loin possible, découvre des plantes rares et fais pousser le jardin le plus riche du serveur ! Météo surprise, mutations arc-en-ciel et cadeau chaque jour.
5. Genre : **Simulation**.
6. Appareils : coche **Ordinateur, Téléphone, Tablette et Console**.
7. Valide. L'expérience est **privée** par défaut : personne ne peut encore y jouer.

Ensuite, dans **Home → Game Settings** :

- [ ] **Security → Enable Studio Access to API Services** : à activer. Sans ça, les sauvegardes (DataStore) ne fonctionnent pas quand tu testes dans Studio.
- [ ] **Places → (le place) → Max Players : 6**. C'est réglé pour 6 parcelles : au-delà, des joueurs n'auraient pas de jardin.
- [ ] Enregistre (Save).

Teste une fois en jeu (**Play**) : la console doit afficher `Lance-Graines serveur prêt` sans erreur rouge.

## 3. Créer les gamepasses et produits (Creator Dashboard)

Va sur **create.roblox.com → Creations → Lance-Graines → Monetization**.

### 3a. Les 6 gamepasses (Monetization → Passes → Create a Pass)

Pour chaque pass : nom, description, une image carrée (512×512, même simple : la plante ou l'icône du jeu sur fond coloré), puis **Save**. Ouvre ensuite le pass, active **Item for Sale** et règle le prix.

| Clé dans Config | Nom (à recopier) | Prix | Description |
|---|---|---|---|
| `coins2x` | x2 Pièces | 99 R$ | Tes plantes rapportent deux fois plus, pour toujours. |
| `strength2x` | x2 Force | 149 R$ | Tes lancers vont deux fois plus loin. |
| `autoThrow` | Lancer auto | 199 R$ | Un lancer automatique toutes les 2 secondes (bouton Auto). |
| `slots6` | +6 cases | 249 R$ | 6 cases de jardin en plus (jusqu'à 30). |
| `vip` | VIP | 399 R$ | +20 % de chance de rareté et badge VIP. |
| `superLuck` | Super Chance | 1 199 R$ | Chance de rareté x2, pour toujours. |

### 3b. Les 9 developer products (Monetization → Developer Products → Create a Developer Product)

| Clé dans Config | Nom (à recopier) | Prix | Description |
|---|---|---|---|
| `starter` | Pack de départ | 49 R$ | Pièces, une graine épique et 30 min de chance x2. Une seule fois. |
| `luck15` | Boost chance 15 min | 39 R$ | Chance de rareté x2 pendant 15 minutes (cumulable). |
| `instantGrow` | Pousse instantanée | 19 R$ | Toutes les plantes du jardin mûrissent tout de suite. |
| `forceWeather` | Météo forcée | 99 R$ | Un orage pour tout le serveur, avec ton nom affiché. |
| `coins25` | Bourse de pièces | 25 R$ | Au moins 5 minutes de revenu. |
| `coins99` | Sac de pièces | 99 R$ | Au moins 25 minutes de revenu. |
| `coins299` | Coffre de pièces | 299 R$ | Au moins 1 h 30 de revenu. |
| `coins999` | Trésor de pièces | 999 R$ | Au moins 6 heures de revenu. |
| `mysterySeed` | Graine mystère | 29 R$ | Une graine de ta zone, tirée avec une chance x2. |

Les noms et prix sont ceux affichés dans la boutique du jeu (`src/client/UI/Labels.luau` et `Config.Monetization.Prices`). Si tu changes un prix sur le Dashboard, change-le aussi dans `Prices` : c'est le prix affiché quand Roblox ne répond pas.

### 3c. Recopier les ids dans le code

Chaque pass et produit a un **ID** (un grand nombre, visible dans sa page ou via le bouton « … → Copy Asset ID »). Ouvre `src/shared/Logic/Config.luau` et remplace les `0` :

```lua
Config.Monetization = {
	Passes = {
		coins2x = 123456789,   -- id du pass « x2 Pièces »
		strength2x = ...,
		autoThrow = ...,
		slots6 = ...,
		vip = ...,
		superLuck = ...,
	},
	Products = {
		starter = ...,
		luck15 = ...,
		-- etc. : les 9 produits
	},
```

Un id resté à `0` affiche « Bientôt » dans la boutique : rien ne casse, mais l'article ne peut pas s'acheter.

## 4. Groupe Roblox (bonus +5 %)

1. Sur roblox.com : **Communities → Create** (coût : 100 R$). Nom suggéré : « Lance-Graines Officiel ».
2. Copie l'**ID du groupe** (le nombre dans l'adresse de la page du groupe).
3. Dans `src/shared/Logic/Config.luau` : `Config.GROUP_ID = <ton id>`.

Les membres du groupe gagnent alors 5 % de pièces en plus. Mets le lien du groupe dans la description du jeu.

## 5. Republier avec les ids

1. `lune run tests/run` (toujours vert ?).
2. `rojo build -o build/lance-graines.rbxl` puis ouvre le fichier, **ou** laisse `rojo serve` synchroniser le place déjà ouvert dans Studio.
3. **File → Publish to Roblox** (cette fois, choisis l'expérience Lance-Graines existante).
4. Dans Studio, en **Play** : ouvre la Boutique. Les prix viennent de Roblox, et un achat de test (gratuit dans Studio) doit afficher « Merci ! ».

## 6. Questionnaire de maturité, icône et miniatures

### Questionnaire (obligatoire avant le passage en public)

**Creator Dashboard → Lance-Graines → Audience → Maturity & Compliance → Questionnaire.** Réponds honnêtement. Lance-Graines n'a ni violence, ni sang, ni peur, ni jeux d'argent en argent réel, ni chat vocal spécial. Le classement attendu est **« Minimal »**. Les achats Robux sont déclarés automatiquement.

### Icône (512×512)

Elle doit se lire en tout petit, sur un téléphone :
- une seule grosse graine dorée en plein vol, avec une traînée arc-en-ciel ;
- un fond ciel bleu vif et dégradé, sans texte (ou juste « LANCE-GRAINES » en gros si c'est lisible) ;
- un contour épais et des couleurs saturées. Évite les petits détails.

### Miniatures (2 × 1920×1080)

Fais des captures dans Studio (en **Play**, touche Impr. écran ou l'outil Capture), puis retouche-les dans Canva :
1. **Le lancer** : ton avatar de dos au départ du couloir, la jauge presque pleine, la graine qui part loin vers les biomes colorés. Texte : « Lance le plus loin possible ! »
2. **Le jardin** : une parcelle pleine de plantes rares (couleurs violet et doré, une plante arc-en-ciel au centre) sous une aurore, avec le compteur de pièces bien visible. Texte : « Collectionne les plantes rares ! »

Où les mettre : **Creator Dashboard → Configure → Places → Thumbnails** pour les miniatures, et **Basic Info → Icon** pour l'icône.

## 7. Test privé avec des amis (5 à 10 personnes)

1. **Creator Dashboard → Configure → Access** : garde l'expérience **Private**, et ajoute tes amis comme collaborateurs de test. Autre solution : passe en **Friends** pour qu'ils puissent la rejoindre depuis ton profil.
2. Demande-leur de jouer **au moins 2 sessions sur 2 jours différents** : c'est ainsi qu'on vérifie le cadeau du jour, le revenu hors-ligne et les quêtes.
3. Vérifie avec eux :
   - qu'un nouveau joueur comprend le lancer sans aide (flèche et main animées) ;
   - que les pièces sont bien là à la reconnexion (sauvegarde) ;
   - la lisibilité sur téléphone : boutons, bouton « Lancer » ;
   - un vrai achat d'un petit produit (Pousse instantanée, 19 R$), par toi-même.
4. Note les bugs, corrige, republie (étape 5).

## 8. Passage en public

1. **Creator Dashboard → Configure → Access → Public**. Le questionnaire de maturité doit être rempli.
2. Annonce le premier code **`LANCE`** (500 pièces), sur Discord, TikTok et dans la description du jeu : « Code : LANCE ».
3. Garde **`GRAINE`** (1 000 pièces) pour la première mise à jour.

## 9. Communauté : Discord et TikTok

- [ ] **Discord** : crée un serveur « Lance-Graines ». Salons conseillés : #annonces, #codes, #bugs, #idées, #captures. Mets le lien dans la description du jeu (Roblox autorise les liens Discord pour les plus de 13 ans via « Social Links » dans le Dashboard).
- [ ] **TikTok** : réserve un pseudo court et identique partout, par exemple `@lancegraines` (ou `@lancegraines.rbx` s'il est pris). Mets le même pseudo sur Discord et dans **Social Links**.
- [ ] À chaque mise à jour : un nouveau code, annoncé d'abord sur TikTok, puis sur Discord.

## 10. Suivre les chiffres (Analytics)

Tout est sur **create.roblox.com → Creations → Lance-Graines → Analytics** (les données apparaissent sous 24 à 48 h) :

- **Retention** : **D1** (part des joueurs qui reviennent le lendemain) et **D7** (le 7e jour). Repères pour un simulateur : D1 ≥ 20 % est correct, ≥ 30 % très bon ; D7 ≥ 8 % est correct.
- **Engagement** : temps de session moyen (objectif : plus de 10 minutes).
- **Funnels → Onboarding** : l'entonnoir d'accueil envoyé par le jeu, en 5 étapes :
  1. Arrivée
  2. Premier lancer
  3. Première récolte
  4. Première plantation
  5. Première amélioration

  Une grosse chute entre 1 et 2 veut dire que le lancer n'est pas compris. Une chute entre 3 et 4 veut dire que les joueurs ne trouvent pas le Sac.
- **Economy** : les pièces gagnées par source (Income = jardin, Quest, Daily, Code, Offline, et les achats Robux sous IAP) et dépensées (Strength, Slot). Si les pièces s'accumulent sans être dépensées, les améliorations sont trop chères.
- **Monetization** : revenus, et taux de conversion (part des joueurs qui achètent).

Regarde ces chiffres chaque semaine, et surtout dans les 3 jours qui suivent chaque campagne TikTok.

---

## Annexe : 5 idées de vidéos TikTok

Format vertical 9:16, 10 à 20 secondes, accroche dans la première seconde. Enregistre en jeu (OBS, ou l'enregistreur du téléphone), avec la musique tendance du moment.

1. **« Jusqu'où va cette graine ? »** : un lancer à pleine charge, la caméra suit la graine qui traverse tous les biomes, et le compteur de distance défile jusqu'à un chiffre énorme. Texte : « J'ai mis 2 semaines pour lancer aussi loin… ». À la fin, on voit la plante qui atterrit.
2. **La révélation mythique** : plusieurs lancers ratés (plantes communes), puis le flash rose et l'effet spécial d'une plante **Mythique**. Coupe juste avant la révélation pour la boucle. Texte : « 1 % de chance… ».
3. **La mutation aurore** : la météo passe à l'**Aurore**, le ciel change de couleur et les plantes deviennent **Arc-en-ciel** (x10). Réaction en face caméra, ou texte « QUAND L’AURORE ARRIVE ». Moment rare, idéal pour une série « attendre l'aurore ».
4. **Le jardin arc-en-ciel** : un plan lent sur une parcelle entièrement remplie de plantes arc-en-ciel, avec le compteur de pièces par seconde qui grimpe. Texte : « Mon jardin rapporte X pièces par seconde ». Termine sur le code du moment.
5. **De 0 à 1 000 000 m** : un montage accéléré de la progression, du premier lancer de quelques mètres dans la Prairie jusqu'au Ciel à 1 M de mètres, en passant par chaque biome (Verger, Désert, Marais, Montagne, Glacier, Volcan). Texte : « Jour 1 vs jour 30 ». C'est la meilleure vidéo pour une pub payante, parce qu'elle montre la promesse du jeu.

Conseils pour les pubs TikTok : teste 2 ou 3 vidéos avec un petit budget chacune, garde celle qui a le meilleur taux de clic, et vérifie dans Analytics que D1 tient avec les nouveaux joueurs qu'elle amène.
