#!/usr/bin/env python3
"""Télécharge uniquement le modèle d'export Web mono-thread de Godot.

L'archive officielle des modèles (.tpz) pèse ~1,3 Go ; on n'en lit que le
répertoire central et les deux fichiers utiles, par requêtes HTTP « Range ».

Usage : fetch_web_template.py <version> <dossier_cible>
  ex.   fetch_web_template.py 4.8-stable ~/.local/share/godot/export_templates/4.8.stable
"""
import os
import sys
import urllib.request
import zipfile

FILES = ("templates/version.txt", "templates/web_nothreads_release.zip")
URL = "https://github.com/godotengine/godot/releases/download/{v}/Godot_v{v}_export_templates.tpz"


class HttpRangeFile:
    """Fichier distant en lecture seule, accès aléatoire via l'en-tête Range."""

    def __init__(self, url: str) -> None:
        head = urllib.request.urlopen(urllib.request.Request(url, method="HEAD"))
        self.url = head.geturl()  # suit la redirection une seule fois
        self.size = int(head.headers["Content-Length"])
        self.pos = 0

    def seekable(self) -> bool:
        return True

    def tell(self) -> int:
        return self.pos

    def seek(self, offset: int, whence: int = 0) -> int:
        base = {0: 0, 1: self.pos, 2: self.size}[whence]
        self.pos = base + offset
        return self.pos

    def read(self, n: int = -1) -> bytes:
        if n < 0:
            n = self.size - self.pos
        if n == 0 or self.pos >= self.size:
            return b""
        end = min(self.size, self.pos + n) - 1
        req = urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"})
        data = urllib.request.urlopen(req).read()
        self.pos += len(data)
        return data


def main() -> None:
    version, dest = sys.argv[1], os.path.expanduser(sys.argv[2])
    os.makedirs(dest, exist_ok=True)
    with zipfile.ZipFile(HttpRangeFile(URL.format(v=version))) as tpz:
        for name in FILES:
            with open(os.path.join(dest, os.path.basename(name)), "wb") as out:
                out.write(tpz.read(name))
            print(f"{name} → {dest}")


if __name__ == "__main__":
    main()
