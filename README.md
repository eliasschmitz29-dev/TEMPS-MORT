# TEMPS MORT

> « Chaque mouvement coûte du temps. »

FPS solo pour navigateur : le temps du monde n'avance que lorsque tu bouges.
Godot 4.8 · GDScript · WebGL 2 (renderer Compatibility) · export web mono-thread.

**État :** phases 0 et 1 terminées (le cœur : joueur + mécanique du temps, salle de test jouable).
Version 2 « La claque visuelle » en cours, phase V0 (audit visuel et tests des techniques de rendu).
Détail : [`docs/ROADMAP.md`](docs/ROADMAP.md).

[![CI](https://github.com/eliasschmitz29-dev/TEMPS-MORT/actions/workflows/ci.yml/badge.svg)](https://github.com/eliasschmitz29-dev/TEMPS-MORT/actions/workflows/ci.yml)

## Jouer en ligne

**https://eliasschmitz29-dev.github.io/TEMPS-MORT/** (Chrome, Edge ou Firefox).
Republié automatiquement à chaque push sur `main` par `.github/workflows/pages.yml`.

## Lancer le jeu en local (build web)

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
La CI GitHub (`.github/workflows/ci.yml`) lance l'analyse des scripts et les tests GUT à chaque push.
Le workflow `pages.yml` exporte le jeu en Web à chaque push sur `main` et le publie sur GitHub Pages
(sur une pull request, il vérifie seulement que l'export passe). Le test navigateur reste local (`verify.sh`).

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
