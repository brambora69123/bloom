#!/usr/bin/env python3
"""Bloom's translations.

    i18n.py extract              collect the strings in the code into i18n/template.json
    i18n.py check [-v] [CODE…]   report missing, unused and broken translations; exit 1 if a
                                 translation is broken (placeholders differ, wrong plural forms)
                                 or the template is out of date
    i18n.py strings-js CODE PART FILE
                                 write Strings.js for PART (lockscreen, switcher): those run
                                 inside KDE, so they get their strings as a file

Marking strings: I18n.tr("text"[, "note"]) and I18n.trn("%n thing", "%n things", n[, "note"])
in QML and JS (the lock screen and Alt+Tab import their Strings.js as I18n, so the same calls
work there); tr("text") in Python scripts that use this module. Literals only, so they can be
found. The note is for translators and is shown in the template.

Catalogues: i18n/<code>.json maps the English text to its translation; a plural string is keyed
"singular|plural" and maps each plural form of that language (i18n/plural.js) to a translation:
{"%n result|%n results": {"one": "%n výsledek", "few": "%n výsledky", "other": "%n výsledků"}}.
Missing or empty entries show in English. Languages and their native names: i18n/languages.json.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
I18N = os.path.join(REPO, "i18n")
TEMPLATE = os.path.join(I18N, "template.json")
SETTINGS = os.path.join(os.environ.get("XDG_CONFIG_HOME", os.path.expanduser("~/.config")), "bloom/settings.json")

STR = r'"((?:[^"\\]|\\.)*)"'
TR = re.compile(r"\bI18n\.tr\(\s*" + STR + r"(?:\s*,\s*" + STR + r")?\s*\)")
TRN = re.compile(r"\bI18n\.trn\(\s*" + STR + r"\s*,\s*" + STR + r"\s*,(?:[^()]|\([^()]*\))*?(?:,\s*" + STR + r")?\s*\)")
PY_TR = re.compile(r"(?<![\w.])tr\(\s*" + STR + r"\s*\)")
PLACEHOLDER = re.compile(r"%(?:[1-9]|n)")
SOURCES = ("shell.qml", "modules", "components", "services", "config", "lockscreen", "switcher", "scripts")


def unescape(raw):
    return json.loads('"' + raw.replace("\\'", "'") + '"')


def languages():
    with open(os.path.join(I18N, "languages.json"), encoding="utf8") as f:
        return json.load(f)


def plural_forms(code):
    base = code.split("_")[0]
    if base in ("cs", "sk"):
        return ["one", "few", "other"]
    if base in ("pl", "ru", "uk"):
        return ["one", "few", "many"]
    if base in ("ja", "ko", "zh", "id", "vi"):
        return ["other"]
    return ["one", "other"]


# ------------------------------------------------------------------------------- extract

def scan():
    """{key: {"note", "plural", "where"}} in the order the strings appear."""
    found = {}

    def add(key, note, plural, where):
        e = found.setdefault(key, {"note": "", "plural": plural, "where": []})
        if note and not e["note"]:
            e["note"] = note
        if where not in e["where"]:
            e["where"].append(where)

    paths = []
    for top in SOURCES:
        p = os.path.join(REPO, top)
        if os.path.isfile(p):
            paths.append(p)
        for dp, dn, fn in os.walk(p):
            dn[:] = sorted(d for d in dn if d not in ("build", "__pycache__"))
            paths += [os.path.join(dp, f) for f in sorted(fn)]
    for p in paths:
        rel = os.path.relpath(p, REPO)
        if p.endswith((".qml", ".js")) and not p.endswith("Strings.js"):
            text = open(p, encoding="utf8").read()
            for m in TRN.finditer(text):
                add(unescape(m.group(1)) + "|" + unescape(m.group(2)), unescape(m.group(3) or ""), True, rel)
            for m in TR.finditer(text):
                add(unescape(m.group(1)), unescape(m.group(2) or ""), False, rel)
        elif p.endswith(".py") and os.path.basename(p) != "i18n.py":
            text = open(p, encoding="utf8").read()
            if "import i18n" in text or "from i18n import" in text:
                for m in PY_TR.finditer(text):
                    add(unescape(m.group(1)), "", False, rel)
    return found


def extract():
    found = scan()
    out = {k: ({"note": v["note"]} if v["note"] else {}) | ({"plural": True} if v["plural"] else {}) | {"where": v["where"]}
           for k, v in found.items()}
    with open(TEMPLATE + ".tmp", "w", encoding="utf8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
        f.write("\n")
    os.replace(TEMPLATE + ".tmp", TEMPLATE)
    print(f"{len(out)} strings → {os.path.relpath(TEMPLATE, REPO)}")


# --------------------------------------------------------------------------------- check

def load(code):
    try:
        with open(os.path.join(I18N, code + ".json"), encoding="utf8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def check(codes, verbose):
    template = json.load(open(TEMPLATE, encoding="utf8")) if os.path.exists(TEMPLATE) else {}
    current = scan()
    broken = False
    if set(current) != set(template):
        new, gone = set(current) - set(template), set(template) - set(current)
        print(f"template out of date ({len(new)} new, {len(gone)} gone strings): run scripts/i18n.py extract")
        broken = True
    for lang in languages():
        code = lang["code"]
        if code == "en" or (codes and code not in codes):
            continue
        cat = load(code)
        missing, problems = [], []
        for key, info in current.items():
            value = cat.get(key)
            if not value:
                missing.append(key)
                continue
            if info["plural"]:
                if not isinstance(value, dict):
                    problems.append(f"{key!r}: needs plural forms {plural_forms(code)}")
                    continue
                need = set(plural_forms(code))
                if not need <= {k for k, v in value.items() if v}:
                    problems.append(f"{key!r}: needs plural forms {sorted(need)}, has {sorted(value)}")
                texts = list(value.values())
                want = set(PLACEHOLDER.findall(key.split("|")[1]))
            else:
                if not isinstance(value, str):
                    problems.append(f"{key!r}: should be text")
                    continue
                texts = [value]
                want = set(PLACEHOLDER.findall(key))
            for t in texts:
                have = set(PLACEHOLDER.findall(t))
                # %n may be left out of a plural form ("one hour"), every %1… must stay
                if {p for p in want if p != "%n"} != {p for p in have if p != "%n"} or not have <= want:
                    problems.append(f"{key!r}: placeholders {sorted(want)} but {t!r}")
        unused = [k for k in cat if k not in current]
        state = "ok" if not (missing or problems) else f"{len(missing)} missing, {len(problems)} broken"
        print(f"{code:6} {len(current) - len(missing)}/{len(current)} {state}" + (f", {len(unused)} unused" if unused else ""))
        if verbose:
            for k in missing:
                print(f"    missing: {k!r}")
            for k in unused:
                print(f"    unused:  {k!r}")
        for p in problems:
            print(f"    broken:  {p}")
        broken = broken or bool(problems)
    return 1 if broken else 0


# ------------------------------------------------------------------- runtime (Python, JS)

def language():
    """The language Bloom shows: Bloom Settings' choice, else the system's, else English."""
    codes = [l["code"] for l in languages()]
    try:
        with open(SETTINGS, encoding="utf8") as f:
            chosen = json.load(f).get("language") or ""
    except (OSError, ValueError):
        chosen = ""
    if chosen in codes:
        return chosen
    wanted = []
    for var in ("LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"):
        wanted += [v for v in os.environ.get(var, "").split(":") if v]
    for w in wanted:
        code = w.split(".")[0].split("@")[0].replace("-", "_")
        base = code.split("_")[0]
        if code in codes:
            return code
        if base == "zh":
            return "zh_TW" if re.search(r"TW|HK|MO|Hant", code) else "zh_CN"
        for c in codes:
            if c.split("_")[0] == base:
                return c
    return "en"


_catalog = None


def tr(text):
    global _catalog
    if _catalog is None:
        _catalog = load(language())
    t = _catalog.get(text)
    return t if isinstance(t, str) and t else text


def strings_js(code, part, path):
    """Strings.js for a package that runs inside KDE (part: its folder, e.g. "lockscreen")."""
    cat = load(code) if code != "en" else {}
    keys = [k for k, v in scan().items() if any(w.startswith(part + "/") for w in v["where"])]
    strings = {k: cat[k] for k in keys if cat.get(k)}
    plural = open(os.path.join(I18N, "plural.js"), encoding="utf8").read().replace(".pragma library\n", "")
    js = (".pragma library\n"
          f"// Generated by Bloom (scripts/i18n.py) from i18n/{code}.json. The copy in Bloom's\n"
          "// repository is the English one; Bloom writes the translated one where KDE loads it.\n"
          f"var language = {json.dumps(code)};\n"
          f"var strings = {json.dumps(strings, ensure_ascii=False, indent=1)};\n"
          + plural +
          "\nfunction tr(text, comment) {\n"
          "    var t = strings[text];\n"
          "    return typeof t === \"string\" && t.length > 0 ? t : text;\n"
          "}\n\n"
          "function trn(singular, plural, n, comment) {\n"
          "    var forms = strings[singular + \"|\" + plural];\n"
          "    var t = forms ? (forms[category(language, n)] || forms.other || \"\") : \"\";\n"
          "    return (t || (n === 1 ? singular : plural)).replace(/%n/g, String(n));\n"
          "}\n\n"
          "// Day and month names in the same language.\n"
          "function locale() {\n"
          "    return Qt.locale(language === \"en\" ? \"en_GB\" : language);\n"
          "}\n")
    with open(path + ".tmp", "w", encoding="utf8") as f:
        f.write(js)
    os.replace(path + ".tmp", path)


def main(argv):
    if len(argv) >= 2 and argv[1] == "extract":
        extract()
        return 0
    if len(argv) >= 2 and argv[1] == "check":
        rest = argv[2:]
        return check([a for a in rest if not a.startswith("-")], "-v" in rest)
    if len(argv) == 5 and argv[1] == "strings-js":
        strings_js(argv[2], argv[3], argv[4])
        return 0
    if len(argv) == 2 and argv[1] == "language":
        print(language())
        return 0
    print(__doc__.strip())
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
