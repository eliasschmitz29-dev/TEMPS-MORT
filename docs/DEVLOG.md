# DEVLOG : TEMPS MORT

Journal daté des décisions et des problèmes résolus. Le plus récent en haut.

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
