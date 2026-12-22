"""Info.plist de la version App Store : retire ce qui ne concerne que la version complète.
python3 -I scripts/appstore_plist.py <Info.plist>
- LSApplicationQueriesSchemes (StikDebug, mode turbo) ;
- extensions des disques GameCube / Wii et des jeux PS Vita dans le type « Jeu rétro » (com.playtendo.game)."""
import plistlib
import sys

FULL_ONLY_EXTENSIONS = {"gcm", "rvz", "wia", "wbfs", "ciso", "gcz", "vpk", "pup"}

path = sys.argv[1]
with open(path, "rb") as f:
    info = plistlib.load(f)
info.pop("LSApplicationQueriesSchemes", None)
for key in ("UTImportedTypeDeclarations", "UTExportedTypeDeclarations"):
    for declaration in info.get(key, []):
        if declaration.get("UTTypeIdentifier") != "com.playtendo.game":
            continue
        tags = declaration.get("UTTypeTagSpecification", {})
        extensions = tags.get("public.filename-extension", [])
        tags["public.filename-extension"] = [e for e in extensions if e.lower() not in FULL_ONLY_EXTENSIONS]
with open(path, "wb") as f:
    plistlib.dump(info, f, fmt=plistlib.FMT_XML)
