# ROADMAP : TEMPS MORT

Légende : ✅ fait et vérifié · 🔄 en cours · ⬜ à faire · ⏸ en attente de validation · ⭐ stretch goal (après la checklist finale)

Chaque tâche est atomique (moins d'une heure). Une phase n'est « finie » que lorsque sa checklist
de fin est entièrement cochée **et** validée par le producteur.

---

## Phase 0 : cadrage et fondations ⏸ (en attente de validation)

| # | Tâche | Statut |
|---|---|---|
| 0.1 | Vérifier l'outillage : Godot (version), modèles d'export web, Python, Node/Playwright | ✅ |
| 0.2 | Installer Godot 4.8 stable + modèles d'export (sommes SHA-512 vérifiées) | ✅ |
| 0.3 | Initialiser git, `.gitignore`, `.gitattributes`, `.editorconfig` | ✅ |
| 0.4 | `project.godot` : renderer Compatibility (bureau + mobile), fenêtre, couleur de fond | ✅ |
| 0.5 | Couches de collision nommées (8) | ✅ |
| 0.6 | Map d'inputs en touches physiques, générée par `tools/setup_input_map.gd` | ✅ |
| 0.7 | Bus audio Master / Music / SFX / UI | ✅ |
| 0.8 | Typage statique imposé (déclaration non typée = erreur de compilation) | ✅ |
| 0.9 | Arborescence `res://` du §4.1 | ✅ |
| 0.10 | Scène de démarrage provisoire avec ligne repère pour les tests | ✅ |
| 0.11 | Préréglage d'export Web mono-thread, sans COOP/COEP | ✅ |
| 0.12 | Installer GUT 9.7.1, configuration headless et JUnit | ✅ |
| 0.13 | Tests de configuration (renderer, inputs, couches, bus) | ✅ |
| 0.14 | Vérification de `Engine.time_scale` dans Godot 4.8 (règle de l'évidence) | ✅ |
| 0.15 | Scripts : `check_scripts.sh`, `run_tests.sh`, `export_web.sh`, `web_smoke_test.cjs`, `verify.sh` | ✅ |
| 0.16 | Rédiger `CLAUDE.md`, `GDD.md`, `ROADMAP.md`, `DEVLOG.md`, `CREDITS.md`, `README.md` | ✅ |

**Checklist de fin de phase 0**
- [x] La scène vide s'exporte en web (release, mono-thread)
- [x] S'ouvre dans Chromium sans aucune erreur ni avertissement console (test automatisé)
- [ ] S'ouvre dans **Firefox** sans erreur : **non testable dans ce conteneur**, à faire par le producteur
- [x] Analyse des scripts sans erreur, tests GUT verts (12/12)
- [x] Documents de projet rédigés

---

## Phase 1 : le cœur (joueur + temps) ⬜

| # | Tâche |
|---|---|
| 1.1 | Décision Q1 (moteur physique) avec le producteur ; régler `physics/3d/physics_engine` |
| 1.2 | `TimeManager` : squelette autoload, constantes exportées (MIN_SCALE, LOOK_MAX_SCALE, vitesses de lissage) |
| 1.3 | `TimeManager` : calcul de l'échelle cible (mouvement, rotation, en l'air) via une API d'« intentions » envoyées par le joueur |
| 1.4 | `TimeManager` : lissage exponentiel indépendant du framerate (calculé en temps réel) |
| 1.5 | `TimeManager` : salves de temps (empilement = max, pas de somme), coupure nette à la mort |
| 1.6 | `TimeManager` : utilitaires `real_delta()`, `world_to_real()`, protection des très petites valeurs |
| 1.7 | Tests GUT du `TimeManager` : bornes, monotonie, convergence, salves, indépendance au framerate |
| 1.8 | Contrôleur FPS : capsule de 1,8 m, caméra, visée souris dans `_unhandled_input`, sensibilité |
| 1.9 | Contrôleur FPS : déplacement compensé, accélération/décélération réelles, gravité compensée, saut d'environ 1 m |
| 1.10 | Capture du pointeur au clic ; perte de capture (Échap navigateur) ou `FOCUS_OUT` → pause provisoire |
| 1.11 | Test GUT : le joueur garde sa vitesse réelle quel que soit `time_scale` (0,03 / 0,5 / 1,0) |
| 1.12 | Greybox `level_test` : sol, murs, couverture, repères métriques, éclairage de base |
| 1.13 | Projectile physique de base (vitesse en temps monde, détection continue, en pool) |
| 1.14 | Traînée de balle (ruban de mesh) lisible à l'arrêt |
| 1.15 | Tourelle de test qui tire en continu sur le joueur, avec télégraphie minimale |
| 1.16 | Mort du joueur sur impact, recommencer en moins de 0,5 s (R) |
| 1.17 | Overlay debug F3 : FPS, draw calls, objets physiques, time_scale (+ courbe sur 5 s) |
| 1.18 | Test GUT : projectile à 3 % de sa distance à 0,03 (dans la vraie scène) |
| 1.19 | Peaufinage du ressenti : réglage des courbes, export web, mesures FPS, rapport + script de playtest |

**Critère :** immobile, balles quasi figées ; en mouvement, vitesse normale ; transitions fluides ;
vitesse réelle du joueur constante ; 60 FPS dans le navigateur.

## Phase 2 : armes et interactions ⬜

| # | Tâche |
|---|---|
| 2.1 | Resource `WeaponData` (munitions, cadence, dispersion, vitesse, recul, salve, sons, mesh) |
| 2.2 | Composants `PickupComponent`, `HitboxComponent`, `HealthComponent` + tests |
| 2.3 | Arme tenue : viewmodel, point de sortie, munitions, tir → salve de temps |
| 2.4 | Pistolet (données + mesh primitif) |
| 2.5 | Fusil à pompe : 6 plombs en cône |
| 2.6 | Fusil d'assaut : rafale de 3 |
| 2.7 | Ramasser (E / clic mains vides) : détection par la zone d'interaction, priorité au plus visé |
| 2.8 | Lancer : arme ou objet en RigidBody3D, rotation, salve |
| 2.9 | Objets lançables : bouteille, chaise, cendrier (données) |
| 2.10 | Attraper au vol : cône de visée et rayon généreux, retour visuel et sonore |
| 2.11 | Coup de poing mains vides (étourdir, puis détruire) |
| 2.12 | Collision balle contre balle (destruction mutuelle + VFX) |
| 2.13 | Munitions diégétiques sur l'arme |
| 2.14 | Recul caméra, éclair de tir, douilles en pool, trauma de base |
| 2.15 | Tests GUT : munitions, cadence, ramassage, lancer, balle contre balle |
| 2.16 | Export, mesures, rapport |

## Phase 3 : ennemis et IA ⬜

| # | Tâche |
|---|---|
| 3.1 | Resource `EnemyData` (vitesse, réaction, dispersion, anticipation, arme) |
| 3.2 | Machine à états explicite (classe dédiée) + tests de toutes les transitions |
| 3.3 | Perception : champ de vision, ligne de vue, mémoire de la dernière position |
| 3.4 | Navigation : NavigationRegion3D précalculée, NavigationAgent3D, évitement |
| 3.5 | Télégraphie : lever d'arme + laser de visée, durée minimale garantie (test) |
| 3.6 | Visée : dispersion, anticipation partielle, réglage par difficulté |
| 3.7 | STUNNED : désarmement, arme éjectée avec impulsion |
| 3.8 | RECOVER_WEAPON : chercher l'arme libre la plus proche, sinon corps à corps |
| 3.9 | Recrue (mêlée) |
| 3.10 | Tireur (couverture) |
| 3.11 | Brute (fusil à pompe, lente) |
| 3.12 | Escouade (vagues, suppression) |
| 3.13 | Bris : génération procédurale de 20 à 30 prismes, pool de RigidBody3D, fondu |
| 3.14 | Hit stop de 2 à 4 images au bris, flash sur l'ennemi touché |
| 3.15 | Budget : 6 ennemis + 3 bris simultanés < 80 corps actifs, mesure des FPS |
| 3.16 | Export, mesures, rapport |

## Phase 4 : niveaux et boucle ⬜

| # | Tâche |
|---|---|
| 4.1 | Resource `LevelData` (nom, temps de référence, vagues, musique) |
| 4.2 | `GameState` : niveau courant, chrono (temps réel et temps monde), morts, précision |
| 4.3 | `SceneLoader` : recommencer en moins de 0,5 s (réinitialisation en place plutôt que rechargement si nécessaire, à mesurer) |
| 4.4 | Système de vagues d'apparition |
| 4.5 | Victoire / défaite (gestion de la mort et de la victoire dans la même image) |
| 4.6 à 4.13 | Greybox des niveaux 1 à 8 (une tâche par niveau, chacun avec son idée claire) |
| 4.14 | Enchaînement des niveaux, sélection de niveau provisoire |
| 4.15 | Ralenti « cinématique » sur le dernier ennemi |
| 4.16 | Parcours complet en greybox, export, rapport |

## Phase 5 : replay ⬜

| # | Tâche |
|---|---|
| 5.1 | Format d'enregistrement : pistes par entité, tampon circulaire, quantification |
| 5.2 | Enregistreur : transformations par tick + événements horodatés en temps monde |
| 5.3 | Tests : fidélité, mémoire sur 90 s, entités créées et détruites en cours de route |
| 5.4 | Lecteur : reconstruction des proxies visuels, interpolation, vitesse réelle |
| 5.5 | Caméra 1re personne du replay |
| 5.6 | Texte final original, passer (clic) ou revoir |
| 5.7 | Mesure mémoire et performances, rapport |
| 5.8 ⭐ | Plans cinématiques |

## Phase 6 : DA, VFX, audio, juice ⬜

| # | Tâche |
|---|---|
| 6.1 | **Planche de DA** (palette, matériaux, typo, captures) → validation du producteur |
| 6.2 | Shader verre des ennemis (fresnel + reflet, compatible GL Compatibility) |
| 6.3 | Matériau graphite + liseré des objets interactifs |
| 6.4 | Shader d'écran au ralenti (vignettage, aberration, désaturation), désactivable |
| 6.5 | Éclairage des niveaux (baked lightmaps si le budget le permet, à mesurer) |
| 6.6 | `tools/gen_sfx.py` : synthèse des WAV (tir, impact, verre, lancer, attrape, pas, poing) |
| 6.7 | `AudioManager` : pitch lié au temps, spatialisation, nappe |
| 6.8 | Respiration et balancement de l'arme, tremblement dosé |
| 6.9 à 6.16 | Habillage des niveaux 1 à 8 |
| 6.17 | Captures avant/après, budgets vérifiés, rapport |

## Phase 7 : UI, menus, options, sauvegarde ⬜

| # | Tâche |
|---|---|
| 7.1 | `Settings` + `SaveSystem` (user://, IndexedDB sur le web) + tests |
| 7.2 | Écran titre « Cliquer pour commencer » (déverrouillage audio et pointeur) |
| 7.3 | Menu principal, sélection de niveau, crédits |
| 7.4 | Menu pause complet |
| 7.5 | Options : sensibilité, inversion Y, FOV, volumes, qualité, réduction des effets |
| 7.6 | Remappage des touches (persistant) |
| 7.7 | Écran de victoire et meilleurs scores |
| 7.8 | Navigation manette des menus (bonus) |
| 7.9 | Test : réglages persistants après rechargement de la page (Playwright), rapport |

## Phase 8 : optimisation et publication ⬜

| # | Tâche |
|---|---|
| 8.1 | Profilage par niveau (draw calls, triangles, corps actifs) |
| 8.2 | Fusion de la géométrie statique, MultiMesh, LOD/visibilité |
| 8.3 | Préchauffage des shaders et particules pendant le chargement |
| 8.4 | Shell HTML personnalisé + écran de chargement |
| 8.5 | Réduction du poids (filtres d'export, compression, éventuel modèle web allégé) |
| 8.6 | Tableau des budgets du §2.5 mesurés, chiffres à l'appui |
| 8.7 | Guide de publication itch.io dans le README |

## Phase 9 : polish et QA ⬜

| # | Tâche |
|---|---|
| 9.1 | Campagne de cas limites (mort et victoire dans la même image, arme coincée, focus perdu pendant un replay…) |
| 9.2 | Équilibrage de la difficulté |
| 9.3 | Relecture de tous les textes |
| 9.4 | Checklist finale du §6 |
