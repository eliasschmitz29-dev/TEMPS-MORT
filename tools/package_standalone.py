#!/usr/bin/env python3
"""Version « double-clic » de l'export web : build/standalone/, jouable en ouvrant index.html
directement depuis le disque (file://), sans serveur.

Pourquoi : en file://, les navigateurs refusent les fetch() et addModule() vers d'autres fichiers
locaux ; le moteur (.wasm), le pack (.pck) et les modules audio ne se chargent pas → écran noir.
On embarque ces fichiers dans standalone_data.js (base64 / texte) et standalone_shim.js les sert au
moteur à la place du réseau. Le moteur n'est pas modifié. Le build standard (build/web/, pour
itch.io ou un serveur) reste la version de référence.

Usage : python3 tools/package_standalone.py [build/web] [build/standalone]
"""
import base64
import json
import pathlib
import shutil
import sys

SRC = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build/web")
DST = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else "build/standalone")
BINARY = {"index.wasm": "application/wasm", "index.pck": "application/octet-stream"}
WORKLETS = ["index.audio.worklet.js", "index.audio.position.worklet.js"]
COPY = ["index.js", "index.png", "index.icon.png", "index.apple-touch-icon.png"]

SHIM = r"""// Sert au moteur les fichiers embarqués (voir tools/package_standalone.py).
(function () {
	'use strict';
	const files = window.TM_FILES;
	const decoded = {};
	function entryFor(url) {
		const name = String(url).split(/[?#]/)[0].split('/').pop();
		return Object.prototype.hasOwnProperty.call(files, name) ? name : null;
	}
	function bytesOf(name) {
		if (!decoded[name]) {
			const bin = atob(files[name].b64);
			const out = new Uint8Array(bin.length);
			for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
			decoded[name] = out;
			files[name].b64 = null; // libère la chaîne base64
		}
		return decoded[name];
	}
	const realFetch = window.fetch.bind(window);
	window.fetch = function (input, init) {
		const name = entryFor(typeof input === 'string' ? input : (input && input.url));
		if (name && files[name].b64 !== undefined) {
			return Promise.resolve(new Response(bytesOf(name), {
				status: 200, headers: { 'Content-Type': files[name].type },
			}));
		}
		return realFetch(input, init);
	};
	// En file://, les service workers n'existent pas : le moteur ne fait que vérifier qu'aucun
	// n'est installé ; on répond « aucun » au lieu de laisser le navigateur lever une erreur.
	if (location.protocol === 'file:' && navigator.serviceWorker) {
		const sw = navigator.serviceWorker;
		sw.getRegistration = () => Promise.resolve(undefined);
		sw.getRegistrations = () => Promise.resolve([]);
	}
	if (window.AudioWorklet) {
		const realAddModule = AudioWorklet.prototype.addModule;
		AudioWorklet.prototype.addModule = function (url, options) {
			const name = entryFor(url);
			if (name && files[name].text !== undefined) {
				// En file://, l'origine de la page est opaque : une URL blob: y est refusée pour un
				// worklet, une URL data: est acceptée.
				const dataUrl = 'data:text/javascript;charset=utf-8,' + encodeURIComponent(files[name].text);
				return realAddModule.call(this, dataUrl, options);
			}
			return realAddModule.call(this, url, options);
		};
	}
}());
"""


def main() -> None:
    if DST.exists():
        shutil.rmtree(DST)
    DST.mkdir(parents=True)
    for name in COPY:
        shutil.copy2(SRC / name, DST / name)
    files = {name: {"type": mime, "b64": base64.b64encode((SRC / name).read_bytes()).decode("ascii")}
             for name, mime in BINARY.items()}
    for name in WORKLETS:
        files[name] = {"text": (SRC / name).read_text(encoding="utf-8")}
    (DST / "standalone_data.js").write_text(
        "// Fichiers du jeu embarqués (moteur, données, audio) : voir tools/package_standalone.py.\n"
        f"window.TM_FILES = {json.dumps(files)};\n", encoding="utf-8")
    (DST / "standalone_shim.js").write_text(SHIM, encoding="utf-8")

    html = (SRC / "index.html").read_text(encoding="utf-8")
    tag = '<script src="index.js"></script>'
    if html.count(tag) != 1:
        sys.exit(f"Shell HTML inattendu : {tag!r} introuvable ou multiple")
    html = html.replace(tag, '<script src="standalone_data.js"></script>\n\t\t'
                             '<script src="standalone_shim.js"></script>\n\t\t' + tag)
    (DST / "index.html").write_text(html, encoding="utf-8")
    (DST / "LISEZ-MOI.txt").write_text(
        "TEMPS MORT - version a lancer sans installation\r\n\r\n"
        "1. Decompresser le zip (clic droit > Extraire tout).\r\n"
        "2. Ouvrir le dossier extrait et double-cliquer sur index.html.\r\n"
        "3. Cliquer dans la page pour jouer. Navigateur conseille : Chrome, Edge ou Firefox (ordinateur).\r\n\r\n"
        "Ne pas ouvrir index.html depuis l'interieur du zip : les autres fichiers ne seraient pas trouves.\r\n",
        encoding="utf-8")
    size = sum(p.stat().st_size for p in DST.iterdir()) / 1e6
    print(f"Version double-clic prête dans {DST}/ ({size:.1f} Mo)")


if __name__ == "__main__":
    main()
