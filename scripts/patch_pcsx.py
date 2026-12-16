#!/usr/bin/env python3
"""PCSX-ReARMed r26l : chemins de fichiers jusqu'à 1024 caractères au lieu de 256.

include/config.h fixe MAXPATHLEN à 256. Les pistes citées par un .cue sont ouvertes avec un chemin complet tronqué à
255 caractères : au simulateur (dossiers très longs), « Resident Evil 2 (France) (Disc 1) (Track 1).bin » dans son
dossier fait 260 caractères et le disque était refusé (« could not open », « unsupported/invalid CD image »).
Sur iPhone, un jeu au nom long rangé dans un dossier au nom long pouvait faire de même. 1024 = PATH_MAX d'Apple.
Ces tampons ne vivent qu'en mémoire (jamais dans une sauvegarde rapide) : les anciennes sauvegardes restent lisibles.

Usage : python3 scripts/patch_pcsx.py <sources/pcsx_rearmed>  (sans effet si déjà fait)
"""
import pathlib
import sys

config = pathlib.Path(sys.argv[1]) / "include" / "config.h"
OLD = "#define MAXPATHLEN 256\n"
NEW = "/* PlayTendo : chemins longs (pistes d'un .cue au simulateur, noms longs). */\n#define MAXPATHLEN 1024\n"

text = config.read_text(encoding="utf-8")
if NEW in text:
    print("PCSX-ReARMed : chemins longs déjà acceptés")
elif text.count(OLD) == 1:
    config.write_text(text.replace(OLD, NEW), encoding="utf-8")
    print("PCSX-ReARMed : chemins jusqu'à 1024 caractères")
else:
    raise SystemExit("PCSX-ReARMed : retouche impossible (include/config.h a changé)")
