# TEMPS MORT : Game Design Document (vivant)

> Version 0.1 · phase 0 · document de référence ; toute décision de design qui change est datée ici et dans `DEVLOG.md`.

## 1. Concept

**Pitch :** « Chaque mouvement coûte du temps. »
Un FPS solo court et intense, jouable dans le navigateur. Le temps du monde n'avance que lorsque le
joueur bouge. Chaque niveau est un puzzle d'action au ralenti : on lit la scène, on chorégraphie,
puis on revoit sa performance en temps réel, comme une séquence de film d'action.

**Inspiration assumée :** une *mécanique* (le temps lié au mouvement), jamais une œuvre. Nom, textes,
assets et direction artistique sont originaux.

### Piliers (filtre de chaque décision)

1. **Lisibilité totale** : à l'arrêt, toute la scène se lit d'un coup d'œil : menaces, trajectoires, armes.
2. **Chorégraphie** : on récompense l'enchaînement créatif (lancer, attraper au vol, tirer).
3. **Échec instantané, retour instantané** : une balle = la mort ; recommencer prend moins de 0,5 s.

## 2. Boucle de jeu

```
Entrer → Lire (temps quasi figé) → Planifier → Agir (le temps avance)
   → Mort : recommencer immédiatement
   → Tous les ennemis détruits : replay en temps réel → score → niveau suivant
```

## 3. Le temps (cœur du jeu)

Autoload `TimeManager`, unique source de vérité de l'échelle de temps du monde.

| Situation | Échelle cible | Paramètre (valeur de départ) |
|---|---|---|
| Immobile | `MIN_SCALE` | 0,03 |
| Déplacement | ↗ 1,0, proportionnel à l'intensité de l'input | — |
| Rotation caméra | ↗ `LOOK_MAX_SCALE`, proportionnel à la vitesse angulaire | 0,15 |
| Action ponctuelle | salve à 1,0 | 0,15 à 0,3 s selon l'action |
| En l'air | le temps continue de couler | — |
| Mort | coupure nette (seule exception au lissage) | — |

- Transitions : interpolation exponentielle réglable, jamais de saut brutal.
- **Implémentation validée par un test en phase 0** : `Engine.time_scale` + compensation du joueur
  (vitesse × 1/time_scale). Détails et mesures dans `CLAUDE.md`.
- Retours : hauteur des sons du monde liée à l'échelle, nappe grave à l'arrêt ; effet d'écran au
  ralenti (vignettage, aberration discrète, désaturation légère), désactivable ; traînées de balles.

## 4. Le joueur

- 1re personne, `CharacterBody3D`, capsule de 1,8 m, 5 m/s, saut d'environ 1 m, **pas de sprint** (le temps est la ressource).
- 1 point de vie.
- Contrôles par **touches physiques** (WASD en QWERTY = ZQSD en AZERTY), remappables.

| Action | Clavier/souris | Manette |
|---|---|---|
| Se déplacer | ZQSD / WASD | Stick gauche |
| Viser | Souris | Stick droit |
| Tirer / frapper | Clic gauche | RT |
| Lancer | Clic droit | LT |
| Ramasser / attraper | E (ou clic gauche mains vides) | X |
| Sauter | Espace | A |
| Recommencer | R | Select |
| Pause | Échap | Start |
| Debug | F3 | — |

## 5. Armes et interactions

Pas de rechargement : une arme vide se lance. Données dans `WeaponData` (`data/weapons/*.tres`).

| Arme | Munitions | Comportement |
|---|---|---|
| Pistolet | 6 | Précis, cadence moyenne |
| Fusil à pompe | 2 | 6 plombs en cône, courte portée |
| Fusil d'assaut | 12 | Rafales de 3 |
| Lame | ∞ | Mêlée, un coup ; coupe une balle (stretch goal) |
| Lançables | — | Bouteille, chaise, cendrier : étourdissent et désarment |

- Objet lancé sur un ennemi : il est étourdi, son arme part en l'air.
- Attraper au vol : fenêtre **généreuse** (c'est un moment héroïque).
- Poing : 1er coup = étourdi et désarmé, 2e coup = détruit.
- Balles physiques visibles, ~25 m/s en temps monde, jamais de hitscan ; collision balle contre balle.
- Juice : recul, éclair, douille, tremblement, son puissant.

## 6. Ennemis

Machine à états : `IDLE → ALERT → CHASE → ATTACK → (STUNNED) → (RECOVER_WEAPON) → SHATTERED`.
NavigationAgent3D, réaction de 0,4 à 0,8 s (temps monde), **télégraphie obligatoire** avant chaque tir,
visée imparfaite et réglable. Bris en 20 à 30 éclats, en pool, au ralenti, avec fondu.

| Type | Arme | Comportement |
|---|---|---|
| Recrue | Mains nues | Fonce, frappe |
| Tireur | Pistolet | Garde ses distances, se couvre |
| Brute | Fusil à pompe | Avance lentement, létal de près |
| Escouade | Fusil d'assaut | Vagues, tir de suppression |

## 7. Niveaux (30 à 90 s chacun)

1. Couloir (tutoriel, textes dans le décor) · 2. Ascenseur · 3. Bar · 4. Open space ·
5. Parking souterrain · 6. Rame de métro · 7. Toit (vagues) · 8. Galerie d'art (final).

Chaque niveau : une scène et une `LevelData`. Victoire : tous les ennemis détruits. Défaite : une balle.
Pas de point de sauvegarde.

## 8. Replay en temps réel

Enregistrement à chaque tick physique (joueur, ennemis, projectiles, armes, événements), horodaté en
temps monde, tampon circulaire. Relecture à vitesse réelle, puis texte final original (« TEMPS. MORT. »).
On peut le passer ou le revoir.

## 9. Direction artistique (originale)

- Monde : architecture minimaliste, béton clair, tons papier et gris chauds, lumière douce et contrastée.
- Ennemis : silhouettes humanoïdes stylisées en **verre cyan électrique** semi-translucide (fresnel).
- Armes et objets : **graphite mat** avec un liseré lumineux discret, pour signaler « ça se ramasse ».
- Dangers : projectiles avec une **traînée orange vif**.
- Trois catégories, trois codes (forme + couleur + matériau), lisibles par les daltoniens.
- Palette de travail (phase 0, à valider en phase 6) : papier `#EDE8DE`, encre `#292624`, danger `#FF6A1A`.

## 10. Audio

SFX générés par script (tir, impact, verre, lancer, attrape, pas, poing), nappe liée au temps.
Bus : Master, Music, SFX, UI (créés en phase 0).

## 11. Interface

Titre « Cliquer pour commencer » · menu (Jouer, Niveaux, Options, Crédits) · HUD minimal (réticule,
munitions diégétiques) · pause · options (sensibilité, inversion Y, FOV 70 à 110, volumes, qualité,
réduction des effets, remappage) · écran de victoire (chrono, référence, précision, morts, record).

## 12. Questions ouvertes

| # | Question | Proposition | Statut |
|---|---|---|---|
| Q1 | Moteur physique : GodotPhysics3D ou Jolt ? | Jolt (défaut des projets Godot ≥ 4.6, plus stable sur les empilements et les rigidbodies rapides). Les deux passent le test du temps. À mesurer en phase 1 dans le navigateur. | À décider (producteur) |
| Q2 | Les balles ennemies touchent-elles les autres ennemis ? | Oui : faire tirer un ennemi sur un autre est une chorégraphie gratifiante. | À valider en phase 3 |
| Q3 | La rotation de la caméra fait-elle avancer le temps de façon audible ou visible ? | Oui, faiblement (jusqu'à 0,15), pour garder le lien de cause à effet. | Phase 1 |
| Q4 | Typo du titre et de l'UI (OFL) | À choisir avec la planche de DA. | Phase 6 |
