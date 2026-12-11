# TEMPS MORT

> « Chaque mouvement coûte du temps. »

FPS solo pour navigateur : le temps du monde n'avance que lorsque tu bouges.
Godot 4.8 · GDScript · WebGL 2 (renderer Compatibility) · export web mono-thread.

**État :** phase 0 (fondations) terminée. Voir [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Lancer le jeu (build web)

```bash
./tools/export_web.sh
python3 -m http.server 8000 --directory build/web
```
Puis ouvrir http://localhost:8000 dans Chrome ou Firefox. Aucun en-tête serveur particulier n'est requis
(build mono-thread).

## Développer

```bash
godot --path . -e          # ouvrir l'éditeur
./tools/verify.sh          # analyse + tests + export web + test navigateur
```

## Installer l'environnement (Linux x86_64)

```bash
V=4.8-stable; B=https://github.com/godotengine/godot/releases/download/$V
curl -LO $B/Godot_v${V}_linux.x86_64.zip && curl -LO $B/Godot_v${V}_export_templates.tpz
unzip Godot_v${V}_linux.x86_64.zip && sudo mv Godot_v${V}_linux.x86_64 /usr/local/bin/godot
mkdir -p ~/.local/share/godot/export_templates/4.8.stable
unzip Godot_v${V}_export_templates.tpz && mv templates/* ~/.local/share/godot/export_templates/4.8.stable/
```
Sous Windows/macOS : Éditeur → *Gérer les modèles d'export* → *Télécharger et installer*.
Le test navigateur nécessite Node 18+ et `npm i -g playwright && npx playwright install chromium`.

## Publication

Guide itch.io : à venir (phase 8).

## Licence et crédits

Voir [`CREDITS.md`](CREDITS.md).
