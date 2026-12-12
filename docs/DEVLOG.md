# DEVLOG : TEMPS MORT

Journal daté des décisions et des problèmes résolus. Le plus récent en haut.

## 2026-12-12 · V2 express : nuit, ennemis en verre, armes, acte I jouable

Demande du producteur : « termine la V2 aujourd'hui ». Réponse : la V2 complète (20 niveaux, arsenal,
replay, audio…) ne tient pas en un jour sans bâcler. Accord sur une **V2 express** livrée en ligne le
jour même, phases enchaînées sans validation intermédiaire (accord explicite du producteur).

Livré :
- **DA de nuit** sans aucune texture téléchargée : `shaders/world_surface.gdshader` (triplanaire en
  coordonnées monde, 5 motifs, flaques), `SurfaceLibrary` (14 surfaces), ciel procédural
  (`night_sky.gdshader` : dégradé, halo de la ville, deux rangées d'immeubles aux fenêtres éclairées,
  feux d'obstacle, lune), pluie en particules (elle se fige avec le temps), lampes ambrées, AgX + brillance
  + brouillard + étalonnage. Le cyan est réservé aux ennemis.
- **Ennemis en verre** (`GlassEnemy`) : recrue (fonce et frappe) et tireur ; navigation calculée au
  chargement ; télégraphie obligatoire (laser + verre qui blanchit) ; bris en 28 éclats dans un seul
  MultiMesh (`ShardField`), simulés en temps monde.
- **Armes** (`WeaponData` : pistolet, fusil à pompe, bouteille) : tir avec salve de temps, lancer
  (étourdit et désarme), ramassage avec liseré pulsé, poing (étourdit, puis brise), arme en main animée
  en temps réel.
- **Acte I, niveaux 1 à 3** générés par `tools/gen_levels.py`, victoire et enchaînement, HUD.
- **Preuves** : 76 tests GUT ; partie scriptée dans le vrai rendu (`tools/playtest_shots.gd` :
  ramasser → tirer → balle figée → bris → télégraphie → victoire, 6/6 contrôles OK) ;
  captures `docs/captures/V2x/` (avant/après, en jeu) ; test navigateur 8/8.

Mesures (Xvfb/llvmpipe et SwiftShader : FPS non significatifs) : 255 à 263 appels de rendu en jeu au
niveau 1 (contre 68 en V1), 313 au départ sous WebGL ; poids du build inchangé (wasm 9,1 Mo gzip).
**Non mesuré** : FPS sur une vraie carte graphique. À vérifier par le producteur (F3).

Limites connues : pas d'éclairage précalculé (plan B : lumières dynamiques sans ombre), pas de son,
pas de replay, modèles d'armes et d'ennemis en primitives. Piège noté : un script `--script` est
compilé avant les autoloads ; il doit charger à l'exécution tout script qui les référence.

## 2026-12-11 · CI GitHub et remise à jour des docs

- CI GitHub Actions ajoutée : Godot 4.8-stable téléchargé (mis en cache), puis `check_scripts.sh` et `run_tests.sh`,
  rapport JUnit publié. Vérifié en local sur un clone propre : 56/56 tests ; un test qui échoue ou un script non typé
  fait bien échouer l'étape. L'export web et le test navigateur restent dans `verify.sh` (local).
- README et ROADMAP réalignés sur l'état réel (V0.3 à V0.6 faits, V0.7 à V0.10 vérifiés en natif seulement).
- Retrait de `tests/unit/test_zz_probe.gd.uid`, orphelin.

## 2026-12-11 · Version 2 « La claque visuelle » : démarrage de la phase V0

- Prompt V2 reçu : DA nuit « béton, laiton et heure bleue », 20 niveaux uniques, arsenal élargi,
  animations pro, pipeline d'assets du producteur.
- Constat partagé avec le producteur : le prompt V2 suppose un jeu complet (armes, ennemis, niveaux 1 à 8,
  replay) qui n'existe pas encore. **Ordre fusionné validé** (voir ROADMAP) : on construit armes et
  ennemis directement en version V2.
- Rendu réel vérifié : `xvfb-run godot --rendering-driver opengl3` donne OpenGL 4.5 Core, renderer
  Compatibility, périphérique llvmpipe (rendu logiciel). Les captures sont donc possibles dans le conteneur ;
  les FPS, eux, restent sans valeur.
- Réseau : Poly Haven, ambientCG, Kenney, Quaternius et Google Fonts sont refusés par le proxy du conteneur
  (HTTP 403). Question Q6 ouverte dans le GDD.

## 2026-12-11 · Phase 1 : le cœur (joueur + temps)

**Décisions**
- **Jolt Physics** activé (Q1 validée par le producteur). Les vérifications du temps restent identiques.
- `TimeManager` **inactif hors niveau** (`active`) : menus et tests à vitesse normale. Le niveau appelle `begin_level()`.
- Lissage à deux vitesses : montée rapide (14/s, le monde répond tout de suite), descente plus douce (7/s, le monde
  « se fige » avec grâce). Le jeu TrickShot Cars du producteur utilise les mêmes ordres de grandeur (14/6) : cohérent.
- Salves **non cumulatives** (max des durées restantes) : tirer en rafale ne « stocke » pas de temps.
- Joueur : toute la cinématique est en unités réelles (`real_velocity`), convertie avant `move_and_slide()` puis
  reconvertie après (pour récupérer les collisions). Gravité 20 m/s² pour un saut d'1 m sec et lisible (0,63 s en l'air).
- Balles : un rayon par tick couvre le segment parcouru → aucune traversée possible, même à 600 m/s (testé).
  Pas de corps physique pour l'instant ; la collision balle contre balle (phase 2) demandera une forme de détection.
- Tonemap **Filmic** (AgX ternissait les tons papier ; linéaire brûlait les blancs). Provisoire jusqu'à la planche de DA.

**Bugs trouvés et corrigés**
- *Salves en suspens* : hors niveau, une salve n'était jamais décomptée. Désormais ignorée hors niveau. (Trouvé par un test.)
- *Soleil à l'envers* : j'écrivais les bases de transformation en colonnes ; le format texte de Godot est **en lignes**.
  Le soleil éclairait par le dessous (scène plate, sans ombres). Repéré sur les captures du navigateur.
- *Erreur console à chaque redémarrage* : `set_input_as_handled()` appelé après `reload_current_scene()`, quand le nœud
  n'est plus dans l'arbre. Repéré uniquement par le test navigateur.
- *Mode banc d'essai inactif sur le web* : `JavaScriptBridge.eval()` renvoie un booléen JS sous forme d'**entier** (1).
- *Lissage trop lent sous 10 FPS* : le pas réel était borné à 0,1 s. Relevé à 0,25 s.
- *Réticule invisible* : `set_anchors_preset()` ne recalcule pas les marges ; utiliser `set_anchors_and_offsets_preset()`.

**Pièges de test documentés**
- En headless, `wait_physics_frames(n)` peut laisser passer **plus de n ticks** (2 par attente observés). Toute mesure de
  durée se fait avec `Engine.get_physics_frames()`. Ce piège m'a d'abord fait croire à un bug de télégraphie (0,22 s au
  lieu de 0,4 s) : la tourelle était correcte, la mesure fausse.
- `--check-only` compile chaque script isolément, sans autoloads → faux positifs. Remplacé par `tools/check_scripts.gd`.

**Mesures (Chromium headless, SwiftShader)**
- Mécanique du temps : ×0,030 immobile, ×1,000 en marchant (W/Z), ×0,030 deux secondes après l'arrêt.
- Redémarrage : 7 à 16 ms. Chargement jusqu'au niveau : ~1,1 s en local.
- Rendu : 65 à 80 draw calls, ~3 500 primitives. FPS non représentatifs (rendu logiciel).

## 2026-12-11 · Phase 0 : fondations

**Environnement**
- Godot absent du conteneur. Dernière version stable trouvée dans les tags git du dépôt officiel : **4.8-stable**.
  L'éditeur Linux et les modèles d'export ont été téléchargés depuis les releases GitHub officielles, et
  leurs sommes **SHA-512 vérifiées** avant installation. Les modèles `web_nothreads_*` sont présents.
- GUT 9.7.1 (dernier tag) installé dans `addons/gut/`.

**Décisions**
- **Renderer Compatibility** pour le bureau et le mobile (WebGL 2). Vérifié au lancement web : `gl_compatibility / opengl3`.
- **Export mono-thread, sans PWA et sans en-têtes d'isolation** (`ensure_cross_origin_isolation_headers=false`) :
  le test navigateur sert le build avec un serveur sans COOP/COEP, comme itch.io ou GitHub Pages, et ça démarre.
- **Typage imposé par le compilateur** : `untyped_declaration = Error`. Plus robuste qu'une convention écrite.
- **Map d'inputs générée par script** (`tools/setup_input_map.gd`) plutôt qu'écrite à la main : Godot sérialise
  lui-même le format, et la définition reste lisible et versionnée.
- **Moteur physique : non tranché** (question Q1 du GDD). Laissé au défaut du projet en attendant ta décision.

**Problèmes résolus**
- Dans Godot 4.8, un `InputEventKey` créé par script a `device = 16` par défaut, alors que l'éditeur utilise `-1`
  (tous les périphériques). Forcé à `-1` pour éviter toute surprise de filtrage par périphérique.
- `ProjectSettings.save()` n'écrit pas les réglages laissés à leur valeur par défaut (60 ticks/s, 8 pas max) :
  leur disparition de `project.godot` est normale. Documenté dans CLAUDE.md.
- GUT ne crée pas le dossier du rapport JUnit : `run_tests.sh` le crée.

**Vérification de `Engine.time_scale` (règle de l'évidence)** : `tests/spikes/test_time_scale_semantics.gd`

| Hypothèse | Mesure (Godot 4.8, 60 ticks/s, échelle 0,03) | Verdict |
|---|---|---|
| H1 delta physique mis à l'échelle | (1/60) × 0,03 | ✅ |
| H2 projectile vitesse × delta | 0,3875 m sur 31 ticks, ratio **0,0300** | ✅ |
| H3 RigidBody3D (serveur physique) | ratio **0,0310** (décalage d'un tick), identique GodotPhysics / Jolt | ✅ |
| H4 joueur compensé par 1/time_scale | 2,5833 m en 31 ticks = vitesse réelle **exacte** | ✅ |
| H5 Tween / Timer / create_timer ignorant l'échelle | API présentes | ✅ |

Conclusion : le modèle `Engine.time_scale` + compensation du joueur est validé pour la phase 1.
Point d'attention pour la suite : à 0,03, le joueur compensé envoie à `move_and_slide()` une vitesse
33 fois plus grande, mais avec un delta 33 fois plus petit. Le déplacement par tick reste donc normal ;
à revérifier contre les murs et les pentes en phase 1.

**Mesures**
- Build web : 31 Mo bruts (moteur wasm 30,5 Mo ; ~9,1 Mo en gzip -9), pck de 18 Ko.
- Démarrage jusqu'à la ligne repère : ~0,9 s (serveur local, Chromium headless avec SwiftShader).

### 2026-12-11 : build jouable publiée (artefact privé)

- L'hébergeur d'artefacts refuse l'extension `.pck`. `tools/package_artifact.py` encode le pack en
  base64 dans `index.pck.js` et démarre le moteur via `engine.init()` + `engine.preloadFile()` + `--main-pack`.
  Le build standard `build/web/` (itch.io, serveur statique) n'est pas touché.
- Test navigateur relancé sur `build/artifact/` : 8/8 vérifications OK, sans erreur console.
- Non vérifié : le comportement dans le cadre (iframe) de claude.ai (capture du pointeur, audio).
