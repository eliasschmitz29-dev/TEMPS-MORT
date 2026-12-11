#!/usr/bin/env python3
"""Empaquette l'export web pour un hébergeur qui n'accepte pas l'extension .pck.

Pourquoi : l'hébergement d'artefacts claude.ai ne sert que certains types de
fichiers (.js, .wasm, .png…), pas le .pck de Godot. On CONVERTIT donc le pack en
un script JavaScript (base64) et on remplace le démarrage standard
`engine.startGame()` par l'API de bas niveau documentée du moteur :
    engine.init() → engine.preloadFile(ArrayBuffer, "index.pck") → engine.start()
Le moteur reçoit exactement les mêmes octets, sans requête réseau pour le pack.

Le build standard (build/web/, pour itch.io ou un serveur statique) n'est pas
modifié : ce script écrit dans build/artifact/.

Usage : python3 tools/package_artifact.py [build/web] [build/artifact]
"""
import base64
import pathlib
import shutil
import sys

SRC = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build/web")
DST = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else "build/artifact")
EXE = "index"

START_ORIGINAL = "\t\tengine.startGame({"
START_REPLACEMENT = """\t\t// Démarrage de bas niveau : le pack vient de index.pck.js (base64), pas d'une requête.
\t\tconst packBytes = Uint8Array.from(atob(window.TEMPS_MORT_PACK_B64), (c) => c.charCodeAt(0));
\t\tPromise.all([engine.init('index'), engine.preloadFile(packBytes, 'index.pck')]).then(() => engine.start({
\t\t\t'args': ['--main-pack', 'index.pck'].concat(GODOT_CONFIG.args || []),"""
END_ORIGINAL = "\t\t}).then(() => {\n\t\t\tsetStatusMode('hidden');"
END_REPLACEMENT = "\t\t})).then(() => {\n\t\t\tsetStatusMode('hidden');"


def main() -> None:
    if DST.exists():
        shutil.rmtree(DST)
    DST.mkdir(parents=True)
    for f in SRC.iterdir():
        if f.suffix == ".pck":
            continue
        shutil.copy2(f, DST / f.name)

    pack = (SRC / f"{EXE}.pck").read_bytes()
    (DST / f"{EXE}.pck.js").write_text(
        "// Pack Godot (index.pck) encodé en base64 : voir tools/package_artifact.py.\n"
        f"window.TEMPS_MORT_PACK_B64 = \"{base64.b64encode(pack).decode('ascii')}\";\n",
        encoding="utf-8",
    )

    html_path = DST / "index.html"
    html = html_path.read_text(encoding="utf-8")
    for needle in (START_ORIGINAL, END_ORIGINAL, '<script src="index.js"></script>'):
        if html.count(needle) != 1:
            sys.exit(f"Shell HTML inattendu (motif introuvable ou multiple) : {needle!r}")
    html = html.replace(START_ORIGINAL, START_REPLACEMENT)
    html = html.replace(END_ORIGINAL, END_REPLACEMENT)
    html = html.replace('<script src="index.js"></script>',
                        '<script src="index.js"></script>\n\t\t<script src="index.pck.js"></script>')
    # Le pack n'est plus téléchargé : on le retire des tailles annoncées à la barre de progression.
    html = html.replace(f'"{EXE}.pck":{len(pack)},', "")
    html_path.write_text(html, encoding="utf-8")
    print(f"Artefact prêt dans {DST}/ (pack de {len(pack)} octets converti en JS)")


if __name__ == "__main__":
    main()
