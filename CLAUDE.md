# CLAUDE.md : mémoire du projet TEMPS MORT

FPS solo pour navigateur (WebGL 2) où **le temps du monde n'avance que quand le joueur bouge**.
**Version en cours : V2 « La claque visuelle »** (DA nuit, 20 niveaux, arsenal élargi). Ordre des phases : `docs/ROADMAP.md`.
Moteur : **Godot 4.8 stable** · GDScript typé · renderer **Compatibility** · export Web **mono-thread**.

Docs vivantes : `docs/GDD.md` (design), `docs/ROADMAP.md` (tâches/statut), `docs/DEVLOG.md` (journal).

## Règles de travail (non négociables)

- Boucle par phase : PLANIFIER → IMPLÉMENTER → TESTER → EXPORTER WEB → MESURER → RAPPORTER → **attendre le « OK phase suivante »**.
- Ne jamais affirmer qu'une chose marche sans l'avoir testée. Ce qui n'a pas pu être testé est signalé comme tel.
- Demander avant toute décision structurante : architecture du temps, nouvelle dépendance, abandon de fonctionnalité, moteur physique.
- Un commit par tâche, messages en français : `feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `chore:`.
- Code et identifiants en anglais, commentaires et docs en français, UI en français.
- Identité 100 % originale : aucun nom, texte, asset ni direction artistique d'une œuvre existante. Aucune marque réelle dans le décor.
- Toute amélioration visuelle est prouvée par des captures avant/après (`docs/captures/<phase>/`).
- Tout effet visuel ou sonore suit l'échelle de temps du monde ; le joueur et l'UI, non.

## Commandes

```bash
./tools/verify.sh            # TOUT : analyse des scripts + tests + export web + test navigateur
./tools/check_scripts.sh     # analyse statique de tous les .gd (hors addons), autoloads compris
./tools/run_tests.sh         # suite GUT headless (args GUT acceptés, ex. -gselect=test_time)
./tools/export_web.sh        # export release Web → build/web/ + poids
node tools/web_smoke_test.cjs   # (NODE_PATH=$(npm root -g)) ouvre build/web dans Chromium, vérifie la console
python3 -m http.server 8000 --directory build/web   # test manuel → http://localhost:8000
godot --headless --path . --script res://tools/setup_input_map.gd   # régénère la map d'inputs
./tools/capture.sh <phase>   # captures réelles (Xvfb + OpenGL) → docs/captures/<phase>/ + index.html
python3 tools/gen_levels.py  # régénère les niveaux de la campagne (scenes/levels/level_0X_*.tscn)
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tools/playtest_shots.gd
                             # partie scriptée dans le vrai rendu → docs/captures/V2x/play/ (PLAYTEST_DONE ok=true)
```

CI GitHub (`.github/workflows/ci.yml`) : analyse des scripts + tests GUT à chaque push.
Publication (`.github/workflows/pages.yml`) : export Web à chaque push sur `main` → GitHub Pages
(https://eliasschmitz29-dev.github.io/TEMPS-MORT/). Modèle Web récupéré seul via `tools/fetch_web_template.py`.
Test navigateur : en local.

Installation de l'outillage (conteneur Linux) : voir `README.md` § « Installer l'environnement ».

## Conventions GDScript

- **Typage statique obligatoire, imposé par le projet** : `debug/gdscript/warnings/untyped_declaration = Error`.
  Une variable, un paramètre ou un retour non typé **ne compile pas**. `:=` (inférence) est autorisé.
  Les accès non sûrs (`unsafe_*`) sont en avertissement.
- Pas de nombres magiques : `const` nommées ou `@export`, données de gameplay dans des `Resource` (`data/*.tres`).
- Composition plutôt qu'héritage (`HealthComponent`, `HitboxComponent`, `PickupComponent`…).
- Signaux pour découpler (ex. `shattered` émis par l'ennemi, écouté par le niveau, l'audio, le replay).
- Pooling pour projectiles, éclats, douilles, VFX.
- Groupes : `enemies`, `pickups`, `projectiles`, `breakables`.
- Fichiers en `snake_case`, classes en `PascalCase`, signaux au passé (`shattered`, `weapon_dropped`).
- Limite connue de l'analyse statique : un membre inexistant appelé sur un autoload
  (`TimeManager.inexistant`) n'est détecté qu'à l'exécution → couvrir par les tests.
- Godot n'écrit pas dans `project.godot` les réglages laissés à leur valeur par défaut (ex. 60 ticks
  physiques/s, 8 pas max par image). Leur absence dans le fichier est normale.

## Architecture du temps (décision clé, voir GDD §3.3)

- `TimeManager.active` est faux hors niveau (menus : temps normal). Le niveau appelle
  `begin_level()` (fige le temps) et `end_level()`. Les tests créent leur propre instance
  avec `drives_engine = false`.
- API joueur : `report_player_state(move_intensity, look_speed, airborne)` à chaque tick ;
  actions : `burst(duree_reelle, echelle)` ; mort : `cut_on_death()`.

- Autoload `TimeManager` = **unique source de vérité** ; il pilote `Engine.time_scale`.
- Le monde (physique, RigidBody3D, animations, particules) ralentit automatiquement.
- Le joueur échappe au ralenti : vitesse × `1 / Engine.time_scale` avant `move_and_slide()`.
- UI, tweens et timers du joueur : `ignore_time_scale = true`.
- **Vérifié en phase 0 sur Godot 4.8** (`tests/spikes/test_time_scale_semantics.gd`) :
  à `time_scale = 0,03`, delta physique = (1/60) × 0,03 ; un projectile parcourt 3,00 % de la
  distance ; un RigidBody3D 3,1 % (décalage d'un tick) ; le joueur compensé garde exactement sa
  vitesse réelle. Résultat identique avec GodotPhysics3D et Jolt.
- Le nombre de ticks physiques par seconde réelle ne change pas avec `time_scale` : seul le delta
  rétrécit. Au ralenti, la physique du monde devient donc *plus* stable, pas moins.

## Pièges connus (Godot 4.8 / web)

- **Mesurer le temps en ticks** (`Engine.get_physics_frames()`), jamais en nombre d'attentes :
  en headless, `wait_physics_frames(1)` peut laisser passer 2 ticks.
- Format texte `.tscn` : `Transform3D(...)` liste la base **par lignes**, puis l'origine.
- `JavaScriptBridge.eval()` renvoie les booléens JS comme des entiers : convertir avec `bool()`.
- Appeler `set_input_as_handled()` **avant** `reload_current_scene()`.
- Contrôles créés en code : `set_anchors_and_offsets_preset()`, pas `set_anchors_preset()`.
- Racine de niveau en `PROCESS_MODE_ALWAYS` : forcer les enfants en `PAUSABLE` (sinon tout tourne en pause).
- Un script lancé par `--script` est compilé **avant** les autoloads : toute référence à `TimeManager`
  (même indirecte, via `Player`…) casse la compilation. Charger ces scripts à l'exécution (`load()`).
- Test navigateur : `?bench=1` désactive l'écran de départ et la capture, et imprime `TM_STAT` chaque seconde.
  Les FPS sous SwiftShader (~4) ne veulent rien dire ; seuls draw calls et primitives sont exploitables.

## Couches de collision

| # | Nom | Contenu |
|---|-----|---------|
| 1 | `world` | Géométrie statique |
| 2 | `player` | CharacterBody3D du joueur |
| 3 | `enemies` | Corps des ennemis |
| 4 | `player_projectiles` | Balles tirées par le joueur |
| 5 | `enemy_projectiles` | Balles tirées par les ennemis |
| 6 | `pickups` | Armes et objets (au sol ou lancés) |
| 7 | `debris` | Éclats, douilles |
| 8 | `interaction` | Zones (Area3D) de ramassage / attrape / déclencheurs |

### Matrice (ligne = l'objet, colonnes = ce que son *mask* détecte)

| Objet ↓ / détecte → | 1 world | 2 player | 3 enemies | 4 p_proj | 5 e_proj | 6 pickups | 7 debris | 8 interact |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| Joueur (2) | ✔ | | ✔ | | | | | |
| Ennemi (3) | ✔ | ✔ | ✔ | | | | | |
| Balle joueur (4) | ✔ | | ✔ | | ✔ | | | |

Note phase 1 : les balles sont des rayons (pas de corps). Leur masque de *détection* est celui du tableau ;
la tourelle de test tire avec le masque monde + joueur.
| Balle ennemie (5) | ✔ | ✔ | ✔ ¹ | ✔ | | | | |
| Arme/objet (6) | ✔ | | ✔ | | | ✔ | | |
| Éclat/douille (7) | ✔ | | | | | | | |
| Zone d'interaction du joueur (8) | | | | | | ✔ | | |

¹ Tir ami des ennemis : **provisoire**, à confirmer en phase 3 (question ouverte dans le GDD).
Le joueur ne bloque pas les objets au sol : il les ramasse via sa zone d'interaction.
Les éclats ne touchent que le monde, pour rester bon marché.

## Export Web

- Préréglage `Web` dans `export_presets.cfg` : `variant/thread_support=false`, sans PWA,
  `ensure_cross_origin_isolation_headers=false` → hébergeable sans en-têtes COOP/COEP.
- Exclus de l'export : `tests/*`, `tools/*`, `docs/*`, `addons/gut/*`, `*.md`.
- Le moteur seul pèse ~30,5 Mo (wasm), ~9,1 Mo une fois compressé en gzip.

## Outillage installé (phase 0)

- Godot 4.8.stable.official.6b1d9928d (+ modèles d'export 4.8.stable, dont `web_nothreads_*`).
- GUT 9.7.1 (MIT) dans `addons/gut/`.
- Python 3.13, Node 22 + Playwright (Chromium) pour le test navigateur.
