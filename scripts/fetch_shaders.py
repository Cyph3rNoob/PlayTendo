#!/usr/bin/env python3
"""Pack de shaders slang de la communauté RetroArch (libretro/slang-shaders), livré avec PlayTendo depuis la 1.2.

Télécharge seulement les fichiers des presets choisis (PRESETS), avec tout ce qu'ils utilisent (#reference, shaderN,
textures, #include), depuis une version figée du dépôt, dans cores/assets/Shaders/libretro/ en gardant l'arborescence
du dépôt (les chemins relatifs des presets restent valables). Ce dossier n'est pas sur GitHub (.gitignore) ; la phase
« Embed cores » le copie dans l'app. Chaque fichier garde l'en-tête de licence de son auteur.

    python3 -I scripts/fetch_shaders.py

Choix : shaders légers seulement (1 à 3 passes simples), pour la batterie et les images par seconde.
"""
import pathlib
import posixpath
import re
import shutil
import sys
import urllib.request

COMMIT = "3f4b8a3570d77de3f954effe053f62e855350885"  # libretro/slang-shaders, 13 décembre 2026
BASE = f"https://raw.githubusercontent.com/libretro/slang-shaders/{COMMIT}/"

PRESETS = [
    # CRT (télé d'époque)
    "crt/zfast-crt.slangp",
    "crt/crt-geom.slangp",
    "crt/crt-easymode.slangp",
    "crt/crt-lottes-fast.slangp",
    "crt/crt-pi.slangp",
    "crt/crt-hyllian-fast.slangp",
    "crt/fakelottes.slangp",
    "crt/crt-consumer.slangp",
    # Portables
    "handheld/lcd-grid-v2.slangp",
    "handheld/zfast-lcd.slangp",
    "handheld/gameboy.slangp",
    "handheld/gameboy-color-dot-matrix.slangp",
    "handheld/gameboy-advance-dot-matrix.slangp",
    "handheld/nds-lcd-grid-v2.slangp",
    "handheld/color-mod/gba-color.slangp",
    "handheld/color-mod/nds-color.slangp",
    # Lissage des pixels
    "edge-smoothing/xbrz/xbrz-freescale.slangp",
    "edge-smoothing/xbr/xbr-lv2.slangp",
    "edge-smoothing/sabr/sabr.slangp",
    "edge-smoothing/scalefx/scalefx.slangp",
    # Signal télé NTSC
    "ntsc/ntsc-adaptive.slangp",
    "ntsc/blargg.slangp",
]

ROOT = pathlib.Path(__file__).resolve().parent.parent
DEST = ROOT / "cores" / "assets" / "Shaders" / "libretro"

PRESET_KEY = re.compile(r"^\s*(shader\d+|textures|[A-Za-z_][A-Za-z0-9_]*)\s*=\s*\"?([^\"\n]*)\"?\s*$")
REFERENCE = re.compile(r'^\s*#reference\s+"([^"]+)"', re.M)
INCLUDE = re.compile(r'^\s*#include\s+"([^"]+)"', re.M)

total = 0


def fetch(path: str) -> bytes:
    global total
    with urllib.request.urlopen(BASE + urllib.request.quote(path), timeout=30) as reply:
        data = reply.read()
    target = DEST / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
    total += len(data)
    return data


def resolve(base: str, relative: str) -> str:
    path = posixpath.normpath(posixpath.join(posixpath.dirname(base), relative))
    if path.startswith("../") or path.startswith("/"):
        raise SystemExit(f"!!! chemin hors du dépôt : {relative} (dans {base})")
    return path


done: set[str] = set()


def take(path: str) -> None:
    if path in done:
        return
    done.add(path)
    data = fetch(path)
    if path.endswith(".slangp"):
        text = data.decode("utf-8", "replace")
        for ref in REFERENCE.findall(text):
            take(resolve(path, ref))
        values = {}
        for line in text.splitlines():
            match = PRESET_KEY.match(line)
            if match:
                values[match.group(1)] = match.group(2).strip()
        for key, value in values.items():
            if re.fullmatch(r"shader\d+", key):
                take(resolve(path, value))
        for name in filter(None, values.get("textures", "").split(";")):
            if name.strip() in values:
                take(resolve(path, values[name.strip()]))
    elif path.endswith((".slang", ".inc", ".h", ".glsl")):
        for inc in INCLUDE.findall(data.decode("utf-8", "replace")):
            take(resolve(path, inc))


def main() -> None:
    if DEST.exists():
        shutil.rmtree(DEST)
    for i, preset in enumerate(PRESETS, 1):
        print(f"[{i:2}/{len(PRESETS)}] {preset}", flush=True)
        try:
            take(preset)
        except urllib.error.HTTPError as error:
            raise SystemExit(f"!!! {preset} : {error}")
    print(f"=== OK : {len(PRESETS)} presets, {len(done)} fichiers, {total / 1024:.0f} Ko dans {DEST.relative_to(ROOT)}")


if __name__ == "__main__":
    sys.exit(main())
