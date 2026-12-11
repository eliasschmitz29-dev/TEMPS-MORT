#!/usr/bin/env python3
"""Génère docs/captures/<phase>/index.html : galerie de la phase, avec avant/après côte à côte.

Usage : python3 tools/make_capture_page.py <phase> [--before <phase_avant>]
Une image est appariée à celle de même nom dans le dossier de la phase « avant ».
La page n'utilise que des chemins relatifs : elle s'ouvre directement depuis le disque.
"""
import argparse
import html
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent / "docs" / "captures"

CSS = """
body{margin:0;background:#14161b;color:#e9e4da;font:15px/1.5 system-ui,sans-serif}
header{padding:24px 32px;border-bottom:1px solid #2a2d35}
h1{margin:0;font-size:22px;letter-spacing:.04em} header p{margin:4px 0 0;color:#9a978f}
section{padding:24px 32px;border-bottom:1px solid #22252c}
h2{margin:0 0 12px;font-size:16px;font-weight:600}
.pair{display:grid;grid-template-columns:repeat(auto-fit,minmax(420px,1fr));gap:16px}
figure{margin:0} figure img{width:100%;display:block;border-radius:4px;background:#000}
figcaption{margin-top:6px;color:#9a978f;font-size:13px}
.missing{aspect-ratio:16/9;display:grid;place-items:center;border:1px dashed #3a3d45;border-radius:4px;color:#6b6962}
"""


def load_metrics(directory: pathlib.Path) -> dict:
    path = directory / "metrics.json"
    return json.loads(path.read_text(encoding="utf-8")).get("shots", {}) if path.exists() else {}


def stats_text(m: dict | None) -> str:
    if not m:
        return ""
    return (f" · {m['draw_calls']} draw calls · {m['primitives']:,} triangles · "
            f"{m['objects']} objets · VRAM {m['video_mem_mb']} Mo").replace(",", "\u202f")


def figure(src: str | None, caption: str) -> str:
    if src is None:
        body = '<div class="missing">pas de capture</div>'
    else:
        body = f'<a href="{html.escape(src)}"><img src="{html.escape(src)}" alt="{html.escape(caption)}" loading="lazy"></a>'
    return f"<figure>{body}<figcaption>{html.escape(caption)}</figcaption></figure>"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("phase")
    parser.add_argument("--before")
    args = parser.parse_args()

    phase_dir = ROOT / args.phase
    if not phase_dir.is_dir():
        raise SystemExit(f"Dossier introuvable : {phase_dir} (lancer d'abord tools/capture.sh)")
    shots = sorted(p.name for p in phase_dir.glob("*.png"))
    before = sorted(p.name for p in (ROOT / args.before).glob("*.png")) if args.before else []
    names = sorted(set(shots) | set(before))
    metrics = load_metrics(phase_dir)
    before_metrics = load_metrics(ROOT / args.before) if args.before else {}

    sections = []
    for name in names:
        title = name.removesuffix(".png").replace("_", " · ", 1)
        figs = []
        if args.before:
            figs.append(figure(f"../{args.before}/{name}" if name in before else None, f"Avant ({args.before})" + stats_text(before_metrics.get(name))))
        figs.append(figure(name if name in shots else None, (f"Après ({args.phase})" if args.before else args.phase) + stats_text(metrics.get(name))))
        sections.append(f'<section><h2>{html.escape(title)}</h2><div class="pair">{"".join(figs)}</div></section>')

    subtitle = f"Avant : {args.before} · Après : {args.phase}" if args.before else "Captures de référence"
    page = (f'<!DOCTYPE html><html lang="fr"><head><meta charset="utf-8"><title>TEMPS MORT · captures {html.escape(args.phase)}</title>'
            f'<meta name="viewport" content="width=device-width,initial-scale=1"><style>{CSS}</style></head><body>'
            f'<header><h1>TEMPS MORT · captures {html.escape(args.phase)}</h1><p>{html.escape(subtitle)} · {len(names)} vues</p></header>'
            f'{"".join(sections)}</body></html>\n')
    (phase_dir / "index.html").write_text(page, encoding="utf-8")
    print(f"Page écrite : {phase_dir / 'index.html'} ({len(names)} vues)")


if __name__ == "__main__":
    main()
