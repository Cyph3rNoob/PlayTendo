#!/usr/bin/env python3
"""Skins livrés avec PlayTendo (iPhone, iPad) : ouvre les archives de `skins-integres/` dans le dossier donné.

Appelé par la phase « Embed cores » du projet Xcode avec `<Resources de l'app>/Skins`. Les skins ne sont pas dans le
dépôt (`skins-integres/` est ignoré par git) : sans ce dossier, l'app est compilée sans skin intégré.

Pour chaque `.deltaskin` / `.manicskin` :
- seuls `info.json` et les images (pdf, png, jpg) sont gardés, à plat ou dans l'unique dossier de l'archive ; chemins
  avec « .. », absolus ou cachés refusés ; 300 fichiers et 64 Mo par fichier au plus (comme l'import de l'app) ;
- rangé dans `<dossier>/<identifiant>/` ;
- `.apercu-playtendo.png` : aperçu de la liste (Réglages › Skins), fait par `sips` ;
- `.credit-playtendo.json` : nom affiché et auteur, lus dans `skins-integres/auteurs.json`
  (`{"<archive>": {"nom": "…", "auteur": "…"}}`) — leurs licences exigent de créditer l'auteur.

Version App Store (PLAYTENDO_APPSTORE dans SWIFT_ACTIVE_COMPILATION_CONDITIONS, donné par Xcode à la phase) : les
skins qui portent une marque (Nintendo, Game Boy, Sony, PSP… : règle 5.2.1 d'Apple) sont laissés de côté
(`APPSTORE_EXCLUDED`, vérifiés à l'œil le 2026-12-22 sur toutes leurs images).
"""
from __future__ import annotations

import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "skins-integres"
IMAGES = {".pdf", ".png", ".jpg", ".jpeg"}
MAX_FILES = 300
MAX_SIZE = 64 * 1024 * 1024
# Skins avec un logo ou un nom de marque dessiné dessus : jamais dans la version App Store.
APPSTORE_EXCLUDED = {
    "R3BEL [CRT PORTABLE] [NES] [iPhone].deltaskin",   # « NINTENDO ENTERTAINMENT SYSTEM »
    "R3BEL [OG PRETENDO] [NF] [GB] [v1.0].deltaskin",  # « GAME BOY », logo Nintendo
    "psp-higloss-pianoblack.manicskin",                # logo SONY (version sans SONY : …-sanslogo.manicskin)
}


def safe_name(identifier: str) -> str:
    return "".join(c if c.isalnum() or c in "._-" else "_" for c in identifier)[:100]


def read_json(raw: bytes):
    text = raw.decode("utf-8-sig")
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        # Virgule en trop avant } ou ] (vue dans des skins publiés) : tolérée, comme dans l'app.
        return json.loads(re.sub(r",(\s*[}\]])", r"\1", text))


def preview_image(info: dict) -> str | None:
    """Image de la disposition portrait iPhone bord à bord de préférence (même ordre que l'app)."""
    ranked = []
    for device, displays in (info.get("representations") or {}).items():
        if not isinstance(displays, dict):
            continue
        for display, orientations in displays.items():
            if not isinstance(orientations, dict):
                continue
            for orientation, body in orientations.items():
                assets = (body or {}).get("assets") or {}
                image = next((assets[k] for k in ("resizable", "large", "medium", "small")
                              if isinstance(assets.get(k), str) and assets[k]), None)
                if not image:
                    continue
                rank = (0 if orientation == "portrait" else 10) + (4 if device == "ipad" else 0) \
                    + (0 if display == "edgeToEdge" else 1)
                ranked.append((rank, image))
    return min(ranked)[1] if ranked else None


def extract(archive: pathlib.Path, destination: pathlib.Path, credits: dict) -> str:
    with zipfile.ZipFile(archive) as zipped:
        members = []
        for item in zipped.infolist():
            if item.is_dir():
                continue
            parts = pathlib.PurePosixPath(item.filename).parts
            if not parts or item.filename.startswith("/") or ".." in parts or parts[0] == "__MACOSX" \
                    or any(p.startswith(".") for p in parts):
                continue
            if parts[-1] != "info.json" and pathlib.PurePosixPath(parts[-1]).suffix.lower() not in IMAGES:
                continue
            if item.file_size > MAX_SIZE:
                raise ValueError(f"{item.filename} dépasse 64 Mo")
            members.append((parts, item))
        if len(members) > MAX_FILES:
            raise ValueError("plus de 300 fichiers")
        infos = [parts for parts, _ in members if parts[-1] == "info.json" and len(parts) <= 2]
        if len(infos) != 1:
            raise ValueError("info.json introuvable (à la racine ou dans l'unique dossier)")
        prefix = infos[0][:-1]
        info = read_json(zipped.read("/".join(infos[0])))
        identifier = info.get("identifier")
        if not isinstance(identifier, str) or not identifier.strip():
            raise ValueError("identifiant absent")
        folder = destination / safe_name(identifier)
        if folder.exists():
            raise ValueError(f"identifiant en double ({identifier})")
        folder.mkdir(parents=True)
        for parts, item in members:
            if tuple(parts[:len(prefix)]) != prefix or len(parts) != len(prefix) + 1:
                continue
            (folder / parts[-1]).write_bytes(zipped.read(item))

    image = preview_image(info)
    if image and (folder / image).is_file() and "/" not in image:
        subprocess.run(["sips", "-s", "format", "png", "-Z", "480", str(folder / image),
                        "--out", str(folder / ".apercu-playtendo.png")],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    credit = credits.get(archive.name)
    if isinstance(credit, dict):
        (folder / ".credit-playtendo.json").write_text(
            json.dumps({"nom": str(credit.get("nom", "")), "auteur": str(credit.get("auteur", ""))},
                       ensure_ascii=False))
    else:
        print(f"warning: skin « {archive.name} » sans auteur dans skins-integres/auteurs.json", file=sys.stderr)
    return identifier


def main() -> int:
    if len(sys.argv) != 2:
        print("usage : prepare_skins.py <dossier Skins de l'app>", file=sys.stderr)
        return 2
    destination = pathlib.Path(sys.argv[1])
    if destination.name != "Skins":
        print("le dossier de destination doit s'appeler Skins", file=sys.stderr)
        return 2
    if destination.exists():
        shutil.rmtree(destination)
    archives = sorted(p for p in SOURCE.glob("*") if p.suffix.lower() in {".deltaskin", ".manicskin"}) \
        if SOURCE.is_dir() else []
    if not archives:
        print("Skins intégrés : aucun (dossier skins-integres absent ou vide)")
        return 0
    conditions = os.environ.get("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "").split()
    if "PLAYTENDO_APPSTORE" in conditions:
        excluded = [a for a in archives if a.name in APPSTORE_EXCLUDED]
        archives = [a for a in archives if a.name not in APPSTORE_EXCLUDED]
        if excluded:
            print(f"Skins intégrés : version App Store, {len(excluded)} skin(s) avec une marque écarté(s)")
    credits_file = SOURCE / "auteurs.json"
    credits = json.loads(credits_file.read_text(encoding="utf-8")) if credits_file.is_file() else {}
    destination.mkdir(parents=True)
    for archive in archives:
        try:
            extract(archive, destination, credits)
        except (ValueError, zipfile.BadZipFile, json.JSONDecodeError) as error:
            print(f"error: skin « {archive.name} » refusé : {error}", file=sys.stderr)
            return 1
    print(f"Skins intégrés : {len(archives)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
