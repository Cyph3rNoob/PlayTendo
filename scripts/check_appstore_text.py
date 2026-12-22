"""Version App Store : aucun texte ne doit parler de ce qu'elle n'a pas (JIT, StikDebug, PS2, GameCube, Wii, PS Vita…).
Apple a refusé la 1.1 (règle 5.6, « fonctions cachées ») : des textes de la version complète restaient dans l'app.

python3 -I scripts/check_appstore_text.py            → sources : chaînes compilées dans la version App Store (iOS)
python3 -I scripts/check_appstore_text.py <PlayTendo.app> → app compilée, utilisé par build_appstore.sh avant
    l'installation ou l'envoi : textes du programme (`strings`), Info.plist, fichiers de l'app (bases, moteurs).
    Les textes des bibliothèques tierces liées au programme (rcheevos : liste de toutes les consoles de
    RetroAchievements) ne comptent pas.

Les blocs #if / #elseif / #else sont évalués comme pour la version App Store sur iPhone : PLAYTENDO_APPSTORE et
os(iOS) vrais ; DEBUG, PLAYTENDO_VITA, os(macOS) et le simulateur faux. Code de sortie 1 si un texte interdit reste."""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP = os.path.join(ROOT, "app", "PlayTendo")

# Mots interdits dans les textes (pas dans les noms internes du code).
FORBIDDEN = re.compile(
    r"StikDebug|stikdebug|stikjit|StikJIT|LocalDevVPN|SideStore|AltStore|AltServer|\bJIT\b|[Tt]urbo|GameCube|Game ?Cube|\bWii\b|"
    r"PS ?Vita|\bVita\b|PlayStation ?2|\bPS2\b|Dolphin|ARMSX2|PCSX2|Vita3K|\.PUP\b|PSVUPDAT|"
    r"absente de cette version|version complète|full version|sideload",
)

# Textes permis tels quels : « IR JIT » est le nom de l'interpréteur de PPSSPP (option du moteur), pas un JIT.
ALLOWED = {"IR JIT"}

TRUE_FLAGS = {"PLAYTENDO_APPSTORE", "os(iOS)", "canImport(UIKit)", "true"}
FALSE_FLAGS = {"DEBUG", "PLAYTENDO_VITA", "os(macOS)", "targetEnvironment(simulator)", "false", "canImport(AppKit)"}


def evaluate(expr):
    """Évalue une condition #if simple (!, &&, ||, parenthèses)."""
    e = expr.strip()
    e = re.sub(r"//.*", "", e).strip()
    tokens = re.findall(r"!|&&|\|\||\(|\)|[A-Za-z_][A-Za-z0-9_]*\([^()]*\)|[A-Za-z_][A-Za-z0-9_]*", e)
    py = []
    for tok in tokens:
        if tok == "!":
            py.append(" not ")
        elif tok == "&&":
            py.append(" and ")
        elif tok == "||":
            py.append(" or ")
        elif tok in "()":
            py.append(tok)
        elif tok in TRUE_FLAGS:
            py.append(" True ")
        elif tok in FALSE_FLAGS:
            py.append(" False ")
        elif tok.startswith("canImport(") or tok.startswith("compiler(") or tok.startswith("swift("):
            py.append(" True ")
        elif tok.startswith("os(") or tok.startswith("targetEnvironment(") or tok.startswith("arch("):
            py.append(" True " if tok in ("arch(arm64)",) else " False ")
        else:
            py.append(" False ")   # drapeau inconnu : absent de la compilation App Store
    try:
        return bool(eval("".join(py) or "False"))
    except SyntaxError:
        return False


def active_lines(path):
    """Lignes (numéro, texte) compilées dans la version App Store."""
    stack = []  # (parent_actif, branche_prise, actif)
    active = True
    out = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for n, line in enumerate(f, 1):
            s = line.strip()
            m = re.match(r"#\s*(if|ifdef|ifndef|elseif|elif|else|endif)\b(.*)", s)
            if m:
                kind, rest = m.group(1), m.group(2)
                if path.endswith((".m", ".h", ".mm")):
                    if kind == "ifdef":
                        rest = rest.strip()
                    elif kind == "ifndef":
                        rest = "!" + rest.strip()
                    rest = rest.replace("defined", "")
                if kind in ("if", "ifdef", "ifndef"):
                    cond = evaluate(rest)
                    stack.append((active, cond, active and cond))
                    active = active and cond
                elif kind in ("elseif", "elif"):
                    parent, taken, _ = stack[-1]
                    cond = (not taken) and evaluate(rest)
                    stack[-1] = (parent, taken or cond, parent and cond)
                    active = parent and cond
                elif kind == "else":
                    parent, taken, _ = stack[-1]
                    stack[-1] = (parent, True, parent and not taken)
                    active = parent and not taken
                elif kind == "endif":
                    parent, _, _ = stack.pop()
                    active = parent
                continue
            if active:
                out.append((n, line))
    return out


STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')


def check_sources():
    problems = []
    for base, _, files in os.walk(APP):
        if "/Vendor" in base:
            continue
        for name in files:
            if not name.endswith((".swift", ".m", ".mm")):
                continue
            path = os.path.join(base, name)
            in_comment = False
            in_multiline = False  # texte Swift sur plusieurs lignes (entre deux """)
            for n, line in active_lines(path):
                code = line
                if name.endswith(".swift") and (in_multiline or '"""' in code):
                    parts = code.split('"""')
                    texts, others = (parts[0::2], parts[1::2]) if in_multiline else (parts[1::2], parts[0::2])
                    if len(parts) % 2 == 0:
                        in_multiline = not in_multiline
                    for lit in texts:
                        if FORBIDDEN.search(lit) and lit.strip() not in ALLOWED:
                            problems.append(f"{os.path.relpath(path, ROOT)}:{n}: {lit.strip()[:110]}")
                    code = " ".join(others)
                if name.endswith(".swift") or name.endswith((".m", ".mm")):
                    if in_comment:
                        if "*/" in code:
                            code = code.split("*/", 1)[1]
                            in_comment = False
                        else:
                            continue
                    if "/*" in code and "*/" not in code.split("/*", 1)[1]:
                        code = code.split("/*", 1)[0]
                        in_comment = True
                    code = re.sub(r"(?<!:)//.*", "", code)
                for lit in STRING.findall(code):
                    if FORBIDDEN.search(lit) and lit not in ALLOWED:
                        problems.append(f"{os.path.relpath(path, ROOT)}:{n}: {lit[:110]}")
    return problems


def third_party_literals():
    """Textes des bibliothèques tierces compilées dans le programme (rcheevos)."""
    found = set()
    for base, _, files in os.walk(os.path.join(APP, "Vendor")):
        for name in files:
            if name.endswith((".c", ".h", ".cpp", ".m")):
                with open(os.path.join(base, name), encoding="utf-8", errors="replace") as f:
                    found.update(STRING.findall(f.read()))
    return found


# Fichiers de l'app propres à la version complète.
FULL_ONLY_FILES = ("Frameworks/PS2Core.framework", "Frameworks/DolphinCore.framework", "Frameworks/VitaCore.framework",
                   "Bases/PS2.tsv", "Bases/GameCube.tsv", "Bases/Wii.tsv", "Bases/Vita.tsv")


def check_app(app):
    problems = []
    for relative in FULL_ONLY_FILES:
        if os.path.exists(os.path.join(app, relative)):
            problems.append(f"fichier : {relative}")
    allowed = ALLOWED | third_party_literals()
    text = subprocess.run(["strings", "-a", os.path.join(app, "PlayTendo")], capture_output=True, text=True,
                          errors="replace").stdout
    for line in sorted({s.strip() for s in text.splitlines()}):
        if FORBIDDEN.search(line) and line not in allowed and not line.startswith(("$s", "_$s", "$S")):
            problems.append(f"programme : {line[:110]}")
    info = subprocess.run(["plutil", "-convert", "xml1", "-o", "-", os.path.join(app, "Info.plist")],
                          capture_output=True, text=True).stdout
    for line in info.splitlines():
        value = re.sub(r"<[^>]+>", "", line).strip()
        if value and (FORBIDDEN.search(value) or value.lower() in ("gcm", "rvz", "wia", "wbfs", "ciso", "gcz", "vpk")):
            problems.append(f"Info.plist : {value[:110]}")
    return problems


if __name__ == "__main__":
    found = check_app(sys.argv[1]) if len(sys.argv) > 1 else check_sources()
    for p in found:
        print(p)
    print(f"{len(found)} texte(s) interdit(s) dans la version App Store", file=sys.stderr)
    sys.exit(1 if found else 0)
