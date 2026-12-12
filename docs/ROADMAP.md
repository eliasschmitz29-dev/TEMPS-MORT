# ROADMAP : TEMPS MORT

Légende : ✅ fait et vérifié · 🔄 en cours · ⬜ à faire · ⏸ en attente de validation · ⭐ stretch goal (après la checklist finale)

Chaque tâche est atomique (moins d'une heure). Une phase n'est « finie » que lorsque sa checklist
de fin est entièrement cochée **et** validée par le producteur.

---

## Phase 0 : cadrage et fondations ✅ (validée par le producteur)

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
- [ ] S'ouvre dans **Firefox** sans erreur : **non testable dans ce conteneur**, à faire par le producteur (toujours ouvert)
- [x] Analyse des scripts sans erreur, tests GUT verts (12/12)
- [x] Documents de projet rédigés

---

## Phase 1 : le cœur (joueur + temps) ✅ (clôturée au passage en V2, le 2026-12-11)

> Restent ouverts et suivis en V2 : le ressenti (1.19) et les 60 FPS sur iGPU, qui attendent le playtest du producteur.

| # | Tâche | Statut |
|---|---|---|
| 1.1 | Décision Q1 : **Jolt Physics** (validée par le producteur) | ✅ |
| 1.2 | `TimeManager` : autoload, paramètres exportés | ✅ |
| 1.3 | Échelle cible (mouvement, rotation, en l'air) via `report_player_state()` | ✅ |
| 1.4 | Lissage exponentiel exact en temps réel (montée 14/s, descente 7/s) | ✅ |
| 1.5 | Salves (max, pas de cumul), coupure nette à la mort | ✅ |
| 1.6 | `real_delta()`, `world_to_real_factor()`, bornes (ε = 0,001, pas réel ≤ 0,25 s) | ✅ |
| 1.7 | 22 tests du `TimeManager` | ✅ |
| 1.8 | Contrôleur FPS : capsule de 1,8 m, visée souris (`screen_relative`) et manette | ✅ |
| 1.9 | Déplacement compensé, accél./décél. réelles, gravité 20 m/s², saut de 1 m | ✅ |
| 1.10 | Capture du pointeur au clic, pause sur perte de capture / perte de focus | ✅ (pointer lock réel : à valider par le producteur) |
| 1.11 | Tests : vitesse réelle 5,000 m/s et saut identiques à ×0,03 / ×0,5 / ×1 | ✅ |
| 1.12 | Greybox `level_test` (quadrillage métrique, couvertures, marches, 3 tourelles) | ✅ |
| 1.13 | Balle physique : temps monde, détection continue par rayon, pool | ✅ |
| 1.14 | Traînée en ruban orientée caméra | ✅ |
| 1.15 | Tourelle de test avec télégraphie (laser) testée | ✅ |
| 1.16 | Mort sur impact, redémarrage mesuré (7 à 16 ms dans Chromium) | ✅ |
| 1.17 | Overlay F3 (FPS, draw calls, primitives, physique, échelle + courbe 5 s) + mode `?bench=1` | ✅ |
| 1.18 | Tests : balle à 3,00 % à ×0,03 ; pas de traversée à 600 m/s ; télégraphie ≥ 0,4 s | ✅ |
| 1.19 | Peaufinage du ressenti | 🔄 **nécessite ton playtest** (je ne peux pas ressentir le jeu) |

**Checklist de fin de phase 1**
- [x] Immobile : balles quasi figées (×0,03 mesuré dans le navigateur, capture à l'appui)
- [x] En mouvement : vitesse normale (×1,00 mesuré dans le navigateur avec la touche W/Z)
- [x] Transitions lissées, jamais de saut (testé, saut maximal < 0,25 par image)
- [x] Vitesse réelle du joueur constante (5,000 m/s aux trois échelles)
- [x] Redémarrage < 0,5 s (7 à 16 ms)
- [x] Aucune erreur console navigateur, 46 tests verts, export web OK
- [ ] **60 FPS sur iGPU : non mesurable ici** (rendu logiciel SwiftShader, ~4 FPS, sans valeur). Charge mesurée : 65 à 80 draw calls (budget 250), ~3 500 primitives (budget 150 000). À confirmer avec F3 sur ta machine.
- [ ] Ralenti « grisant » : jugement du producteur au playtest


---

# Version 2 : « LA CLAQUE VISUELLE »

Prompt V2 reçu le 2026-12-11. **Ordre fusionné validé par le producteur** : les phases 2 à 9 de la V1
(armes, ennemis, niveaux, replay, DA, UI, optimisation, polish) ne sont pas abandonnées. Elles sont
absorbées par les phases V2 correspondantes, pour ne pas construire deux fois la même chose.

| Ordre | Phase | Absorbe (ancienne V1) |
|---|---|---|
| 1 | V0 : audit, captures, tests des techniques | — |
| 2 | V1 : chaîne de rendu, salle vitrine, planche DA_V2 | 6.1, 6.4, 6.5 |
| 3 | V3 : arsenal (armes en version V2 directement) | phase 2, 6.6 à 6.8 |
| 4 | V4 : ennemis, IA, verre, bris, pipeline d'animations | phase 3, 6.2 |
| 5 | V2 : kit modulaire, tranche verticale du niveau 3 (le bar) | — |
| 6 | V5 : 20 niveaux en greybox, boucle, menus, sauvegarde, replay | phases 4, 5, 7 |
| 7 | V6 : habillage des 19 autres niveaux | 6.9 à 6.16 |
| 8 | V7 : atmosphère, destructibles, mise en scène | 4.15, 5.8 |
| 9 | V8 : optimisation web | phase 8 |
| 10 | V9 : polish final, captures « après » | phase 9 |

Boucle de chaque phase : PLANIFIER → IMPLÉMENTER → CAPTURER (avant/après) → TESTER → EXPORTER WEB →
MESURER → RAPPORTER → attendre le « OK phase suivante ».

## V2 express (2026-12-12) ✅ en ligne

Livraison accélérée demandée par le producteur, hors boucle de validation par phase (accord explicite).
Couvre une partie de V1 (DA de nuit), V3 (armes), V4 (ennemis) et V5 (niveaux 1 à 3). Détail : DEVLOG.

| Fait | Reste à faire pour la V2 complète |
|---|---|
| Matériaux, ciel, pluie, lampes, post-traitement | Éclairage précalculé, LUT, préréglages qualité, overlay lisibilité |
| Pistolet, fusil à pompe, bouteille, poing, lancer | Fusil d'assaut, lame, attrape au vol dédiée, douilles |
| Recrue, tireur, télégraphie, bris en éclats | Brute, escouade, couverture, récupération d'arme |
| Niveaux 1 à 3, victoire, enchaînement | Niveaux 4 à 20, `docs/LEVELS.md` |
| — | Replay, audio, menus, réglages |

## Phase V0 : audit, captures « avant », tests des techniques 🔄

| # | Tâche | Statut |
|---|---|---|
| V0.1 | Docs à jour pour la V2 (CLAUDE.md, GDD, ROADMAP, DEVLOG) | 🔄 |
| V0.2 | Rendu réel hors headless : Godot sous Xvfb (OpenGL 4.5, llvmpipe) | ✅ vérifié |
| V0.3 | `tools/capture_shots.gd` : points `Shot_*` → `docs/captures/<phase>/<niveau>_<shot>.png` | ✅ |
| V0.4 | 4 points de vue `Shot_*` dans `level_test` | ✅ |
| V0.5 | Page `docs/captures/<phase>/index.html` (avant/après côte à côte) | ✅ |
| V0.6 | Captures « avant » + mesures de référence | ✅ (`docs/captures/V0/`, `metrics.json`) |
| V0.7 | Spike lumière : LightmapGI (précalcul + affichage), ReflectionProbe | 🔄 vérifié en natif (précalcul 57 s, affichage OK) ; web à vérifier |
| V0.8 | Spike image : glow, tonemaps, brouillard, MSAA, FXAA, échelle 3D | 🔄 sonde native faite (`probes_native.json`) ; web à vérifier |
| V0.9 | Spike shaders/décor : texture d'écran, Decal, MultiMesh, compression VRAM web | 🔄 sonde native faite ; web à vérifier |
| V0.10 | Spike chargement d'un pack de ressources à la demande sur le web | 🔄 vérifié en natif (`tools/make_test_pack.gd`) ; web à vérifier |
| V0.11 | Tableau « disponible / plan B » dans le DEVLOG | ⬜ |
| V0.12 | Rapport V0 | ⬜ |
| V0.13 | CI GitHub Actions : analyse des scripts + tests GUT à chaque push | ✅ |

## Phase V1 : chaîne de rendu sur une salle vitrine ⬜

| # | Tâche |
|---|---|
| V1.1 | Textures CC0 (si les hôtes sont autorisés) ou procédurales ; bibliothèque `res://materials/` (11 matériaux) |
| V1.2 | Macro-variation anti-répétition en coordonnées monde |
| V1.3 | `level_showcase.tscn` 15 × 15 m : tous les matériaux, fenêtre sur skyline, sol mouillé, pluie dehors |
| V1.4 | Ennemi en verre et armes **provisoires** au sol (remplacés en V3/V4) |
| V1.5 | Éclairage précalculé (ou plan B), sondes de reflets ou cubemap |
| V1.6 | Shader d'écran : LUT, vignettage, grain, netteté, effets liés au temps, options d'inconfort |
| V1.7 | Bloom, tonemapping, brouillard de hauteur |
| V1.8 | Overlay : modes niveaux de gris et deutéranopie, préréglage actif, mémoire vidéo |
| V1.9 | Préréglages Bas / Moyen / Haut + détection automatique |
| V1.10 | `docs/DA_V2.md` (palette hex, matériaux, éclairage par niveau, captures) |
| V1.11 | Captures, mesures en Moyen, rapport → validation du look |

## Phase V3 : l'arsenal ⬜

| # | Tâche |
|---|---|
| V3.1 | `WeaponData` + composants `PickupComponent`, `HitboxComponent`, `HealthComponent` + tests |
| V3.2 | Vue 1re personne : caméra d'arme séparée (FOV propre, ne traverse pas les murs) |
| V3.3 | Animation procédurale à ressorts (Resource de réglage) : marche, respiration, inertie, recul, saut, inclinaison |
| V3.4 | Pistolet, revolver (perforant ×2), pistolets doubles |
| V3.5 | Fusil à pompe, pistolet-mitrailleur, fusil d'assaut |
| V3.6 | Fusil de précision, lance-grenades (onde de choc au ralenti) |
| V3.7 | Lame (coupe les balles), batte (renvoi), couteaux de lancer |
| V3.8 | Ramasser, lancer, attraper au vol, coup de poing, clic à vide, inspection |
| V3.9 | Objets improvisés : bouteille, chaise, cendrier, extincteur, plateau |
| V3.10 | Balle contre balle, munitions diégétiques |
| V3.11 | VFX par arme (3 éclairs de bouche, fumée, douilles, lumière brève) |
| V3.12 | `tools/gen_sfx.py` + `AudioManager` (couches, réverbération par lieu, pitch lié au temps) |
| V3.13 | Galerie 3D de l'arsenal |
| V3.14 | Équilibrage documenté dans le GDD, tests GUT, rapport |

## Phase V4 : ennemis visuels et pipeline d'animations ⬜

| # | Tâche |
|---|---|
| V4.1 | `EnemyData`, machine à états (IDLE → ALERT → CHASE → ATTACK → STUNNED → RECOVER_WEAPON → SHATTERED) + tests |
| V4.2 | Perception, navigation, télégraphie garantie, visée par difficulté |
| V4.3 | Types : recrue, tireur, brute, escouade, tireur d'élite, grenadier |
| V4.4 | Shader de verre : fresnel, fausse réfraction, reflet, veines, fissures progressives |
| V4.5 | Bris pré-fracturé Voronoï (25 à 40 morceaux), pool, fondu, hit stop |
| V4.6 | AnimationTree : locomotion 8 directions, masque haut du corps, animations provisoires |
| V4.7 | `docs/ASSETS_REQUEST.md`, `assets_inbox/`, `tools/import_inbox` avec rapport |
| V4.8 | Repli sans casse si une animation manque (+ avertissement F3) |
| V4.9 | Test : fichier déposé → importé → joué sans toucher au code ; rapport |

## Phase V2 : kit modulaire + tranche verticale (niveau 3, le bar) ⬜

| # | Tâche |
|---|---|
| V2.1 | Kit modulaire (grille 2 m / 0,5 m), variantes propre / abîmée / décorée, UV2, collisions simples |
| V2.2 | Niveau 3 en greybox jouable (vagues, armes, ennemis) |
| V2.3 | Habillage macro / méso / micro, 3 détails narratifs, mur de bouteilles |
| V2.4 | Éclairage, fumée, destructibles (bouteilles, verres, billard) |
| V2.5 | Ambiance sonore, intro de niveau de 3 s |
| V2.6 | Captures avant/après, 60 FPS en Moyen (à mesurer par le producteur), rapport |

## Phase V5 : conception et greybox des 20 niveaux ⬜

| # | Tâche |
|---|---|
| V5.1 | `docs/LEVELS.md` : tableau d'unicité sur 5 axes → **soumis au producteur avant construction** |
| V5.2 | `LevelData`, `GameState`, `SceneLoader`, vagues, victoire/défaite |
| V5.3 | Greybox des niveaux 1, 2, 4 à 8 |
| V5.4 | Greybox des niveaux 9 à 20 + mécaniques spéciales (chute, eau, coupures, cabines, lustre, domino) + tests |
| V5.5 | Sauvegarde, réglages, menus, sélection de niveau (20 vignettes, 4 actes) |
| V5.6 | Replay (enregistreur, lecteur, plans) pour les 20 niveaux |
| V5.7 | Parcours complet 1 → 20, rapport |

## Phase V6 : habillage des 19 autres niveaux ⬜

Un niveau par sous-tâche, chacun avec captures avant/après et mesures. Ordre : 1, 2, 4 à 8, puis 9 à 20.

## Phase V7 : atmosphère, destructibles, mise en scène ⬜

Pluie figée, poussières, éclairs, destructibles, dernier ennemi cinématique, plans du replay, écran titre 3D,
interface harmonisée, finale du niveau 20.

## Phase V8 : optimisation web ⬜

Profilage par niveau, packs de ressources, fusion, instanciation, atlas, LOD, compression, préchauffage,
détection de qualité. Budgets du §9 mesurés dans Chrome **et** Firefox.

## Phase V9 : polish final ⬜

Campagne de bugs visuels, relecture, captures « après », checklist finale V2 (§11 du prompt V2).
