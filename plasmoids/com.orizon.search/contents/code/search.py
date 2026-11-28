#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ORIZON Search — the engine behind the search window.

    python3 search.py [--engine google|yandex|yahoo|ecosia|ddg|mailru|perplexity|bing|yep|brave|qwant]
                      [--files 0|1] [--lang ru] -- "query"

prints one JSON document:  {"results": [{group, kind, title, subtitle, icon, target, extra}, ...]}

  kind    app | kcm | file | calc | url | web
  target  what to launch: desktop file / settings module id / path / calculated value / url
  extra   app: desktop file id;  file: "dir" for folders

Sources: installed applications (.desktop files, cached), System Settings modules, files
(Baloo when it is on, otherwise a quick look through the home folder), a calculator, links,
and a web search as the last line.  Needs nothing but Python 3.
"""
import ast
import json
import math
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.parse

HOME = os.path.expanduser("~")

# ── language ──────────────────────────────────────────────
def detect_lang(arg=None):
    if arg:
        return arg
    for var in ("LC_ALL", "LC_MESSAGES", "LANG", "LANGUAGE"):
        v = os.environ.get(var)
        if v and v != "C":
            return v
    return "en"

LANG = "en"
LANG_KEYS = []          # e.g. ["ru_RU", "ru"]

def set_lang(arg=None):
    global LANG, LANG_KEYS
    LANG = detect_lang(arg)
    base = re.split(r"[.@:]", LANG.split(":")[0])[0]          # ru_RU.UTF-8 -> ru_RU
    LANG_KEYS = [base] + ([base.split("_")[0]] if "_" in base else [])

def ru():
    return bool(LANG_KEYS) and LANG_KEYS[-1] == "ru"

def tr(rus, eng):
    return rus if ru() else eng

# ── .desktop parsing ──────────────────────────────────────
def parse_desktop(path):
    """[Desktop Entry] of a file as a dict; localized keys resolved to the plain key."""
    entry = {}
    localized = {}
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            inside = False
            for raw in f:
                line = raw.strip()
                if not line or line.startswith("#"):
                    continue
                if line.startswith("["):
                    if inside:
                        break
                    inside = line == "[Desktop Entry]"
                    continue
                if not inside or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                k = k.strip()
                v = v.strip()
                m = re.match(r"^([A-Za-z-]+)\[([^\]]+)\]$", k)
                if m:
                    if m.group(1) in ("Name", "GenericName", "Comment", "Keywords"):
                        localized[(m.group(1), m.group(2))] = v
                else:
                    entry[k] = v
    except OSError:
        return None
    for key in ("Name", "GenericName", "Comment", "Keywords"):
        for lk in LANG_KEYS:
            if (key, lk) in localized:
                entry[key] = localized[(key, lk)]
                break
    return entry

def truthy(v):
    return str(v).strip().lower() in ("true", "1", "yes")

def app_dirs():
    dirs = [os.path.join(HOME, ".local/share/applications")]
    for d in os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":"):
        if d:
            dirs.append(os.path.join(d, "applications"))
    dirs += ["/usr/share/applications", "/usr/local/share/applications",
             "/var/lib/flatpak/exports/share/applications",
             os.path.join(HOME, ".local/share/flatpak/exports/share/applications"),
             "/var/lib/snapd/desktop/applications"]
    seen, out = set(), []
    for d in dirs:
        if d not in seen and os.path.isdir(d):
            seen.add(d)
            out.append(d)
    return out

def exec_name(cmd):
    """the program name of an Exec line ("env FOO=1 /usr/bin/firefox %u" -> firefox)"""
    for tok in cmd.split():
        if tok == "env" or "=" in tok or tok.startswith("%"):
            continue
        return os.path.basename(tok.strip('"'))
    return ""

def in_kde(entry):
    only = [x for x in entry.get("OnlyShowIn", "").split(";") if x]
    notin = [x for x in entry.get("NotShowIn", "").split(";") if x]
    if only and "KDE" not in only:
        return False
    return "KDE" not in notin

def load_apps_and_settings():
    apps, kcms, ids = [], [], set()
    for d in app_dirs():
        try:
            names = sorted(os.listdir(d))
        except OSError:
            continue
        for fn in names:
            if not fn.endswith(".desktop"):
                continue
            path = os.path.join(d, fn)
            e = parse_desktop(path)
            if not e or e.get("Type", "Application") != "Application":
                continue
            if truthy(e.get("Hidden", "")):
                ids.add(fn)                                # a hidden entry also hides the same file of the folders after it
                continue
            ident = fn
            cmd = e.get("Exec", "")
            # System Settings modules are listed under "Settings", not twice
            m = re.search(r"(?:kcmshell5|systemsettings5?)\s+([A-Za-z0-9_.-]+)", cmd)
            if m and (truthy(e.get("NoDisplay", "")) or fn.startswith("kcm_") or "kcmshell5" in cmd):
                if ident not in ids:
                    ids.add(ident)
                    kcms.append(_item(e, path, m.group(1)))
                continue
            if truthy(e.get("NoDisplay", "")):
                ids.add(ident)                             # (this is how ORIZON hides Debian leftovers: a copy in /usr/local/share)
                continue
            if not cmd or not in_kde(e):
                continue
            if ident in ids:
                continue
            ids.add(ident)
            apps.append(_item(e, path, ident))
    # older KDE settings modules live in kservices5
    for base in ("/usr/share/kservices5", os.path.join(HOME, ".local/share/kservices5")):
        if not os.path.isdir(base):
            continue
        for fn in sorted(os.listdir(base)):
            if not fn.endswith(".desktop"):
                continue
            path = os.path.join(base, fn)
            e = parse_desktop(path)
            if not e or "KCModule" not in (e.get("X-KDE-ServiceTypes", "") + e.get("ServiceTypes", "")):
                continue
            ident = fn[:-len(".desktop")]
            if any(k["target"] == ident for k in kcms):
                continue
            kcms.append(_item(e, path, ident))
    return apps, kcms

def _item(e, path, target):
    kw = [k for k in re.split(r"[;,]", e.get("Keywords", "")) if k]
    return {
        "name": e.get("Name", ""),
        "generic": e.get("GenericName", ""),
        "comment": e.get("Comment", ""),
        "keywords": kw,
        "icon": e.get("Icon", ""),
        "exec": exec_name(e.get("Exec", "")),
        "path": path,
        "target": target,
        "id": os.path.basename(path),
    }

# ── cache (the .desktop scan is the slow part) ────────────
def cache_file():
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(HOME, ".cache")
    return os.path.join(base, "orizon-search", "index.json")

def signature():
    sig = [LANG_KEYS[0] if LANG_KEYS else "en"]
    for d in app_dirs() + ["/usr/share/kservices5", os.path.join(HOME, ".local/share/kservices5")]:
        try:
            st = os.stat(d)
            sig.append("%s:%d:%d" % (d, st.st_mtime_ns, st.st_size))
        except OSError:
            pass
    return "|".join(sig)

def load_index():
    sig = signature()
    cf = cache_file()
    try:
        with open(cf, encoding="utf-8") as f:
            data = json.load(f)
        if data.get("sig") == sig:
            return data["apps"], data["kcms"]
    except (OSError, ValueError, KeyError):
        pass
    apps, kcms = load_apps_and_settings()
    try:
        os.makedirs(os.path.dirname(cf), exist_ok=True)
        tmp = cf + ".tmp%d" % os.getpid()
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump({"sig": sig, "apps": apps, "kcms": kcms}, f, ensure_ascii=False)
        os.replace(tmp, cf)
    except OSError:
        pass
    return apps, kcms

# ── matching ──────────────────────────────────────────────
def word_start(text, tok):
    return re.search(r"(^|[\s\-_.(/])" + re.escape(tok), text) is not None

def score_item(it, tokens):
    total = 0
    name = it["name"].lower()
    generic = it["generic"].lower()
    comment = it["comment"].lower()
    kws = [k.lower() for k in it["keywords"]]
    ex = it["exec"].lower()
    ident = it["id"].lower()
    for tok in tokens:
        best = 0
        if name == tok:
            best = 100
        elif name.startswith(tok):
            best = 90
        elif word_start(name, tok):
            best = 75
        elif tok in name:
            best = 55
        elif ex == tok or ident.startswith(tok):
            best = 60
        elif any(k.startswith(tok) for k in kws) or generic.startswith(tok) or word_start(generic, tok):
            best = 45
        elif tok in ex or tok in ident or any(tok in k for k in kws) or tok in generic:
            best = 35
        elif tok in comment:
            best = 15
        if best == 0:
            return 0
        total += best
    return total / len(tokens)

STRONG = 75          # the name itself starts with / contains the typed word: a sure hit

def search_items(items, query, limit):
    """[(item, score)] best first"""
    tokens = [t for t in query.lower().split() if t]
    if not tokens:
        return []
    scored = []
    for it in items:
        if not it["name"]:
            continue
        s = score_item(it, tokens)
        if s > 0:
            scored.append((-s, it["name"].lower(), it))
    scored.sort(key=lambda x: (x[0], x[1]))
    return [(x[2], -x[0]) for x in scored[:limit]]

# ── wrong keyboard layout ("ghbdtn" <-> "привет") ─────────
_EN = "qwertyuiop[]asdfghjkl;'zxcvbnm,./`QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?~"
_RU = "йцукенгшщзхъфывапролджэячсмитьбю.ёЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,Ё"
_EN2RU = {ord(a): b for a, b in zip(_EN, _RU)}
_RU2EN = {ord(b): a for a, b in zip(_EN, _RU)}

def other_layout(q):
    if re.search(r"[а-яА-ЯёЁ]", q):
        alt = q.translate(_RU2EN)
    elif re.search(r"[a-zA-Z]", q):
        alt = q.translate(_EN2RU)
    else:
        return ""
    return alt if alt != q else ""

# ── calculator ────────────────────────────────────────────
_BIN = {ast.Add: lambda a, b: a + b, ast.Sub: lambda a, b: a - b, ast.Mult: lambda a, b: a * b,
        ast.Div: lambda a, b: a / b, ast.FloorDiv: lambda a, b: a // b, ast.Mod: lambda a, b: a % b,
        ast.Pow: lambda a, b: a ** b}
_FUNC = {"sqrt": math.sqrt, "sin": math.sin, "cos": math.cos, "tan": math.tan, "log": math.log10,
         "ln": math.log, "exp": math.exp, "abs": abs, "round": round, "floor": math.floor, "ceil": math.ceil}
_CONST = {"pi": math.pi, "e": math.e}

def _eval(node):
    if isinstance(node, ast.Expression):
        return _eval(node.body)
    if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)) and not isinstance(node.value, bool):
        return node.value
    if isinstance(node, ast.BinOp) and type(node.op) in _BIN:
        a, b = _eval(node.left), _eval(node.right)
        if isinstance(node.op, ast.Pow) and abs(b) > 1000:
            raise ValueError("exponent too large")
        return _BIN[type(node.op)](a, b)
    if isinstance(node, ast.UnaryOp) and isinstance(node.op, (ast.UAdd, ast.USub)):
        v = _eval(node.operand)
        return v if isinstance(node.op, ast.UAdd) else -v
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id in _FUNC and len(node.args) == 1 and not node.keywords:
        return _FUNC[node.func.id](_eval(node.args[0]))
    if isinstance(node, ast.Name) and node.id in _CONST:
        return _CONST[node.id]
    raise ValueError("not a calculation")

def fmt_number(x):
    if isinstance(x, int):
        return str(x)
    if math.isnan(x) or math.isinf(x):
        raise ValueError("no result")
    if abs(x - round(x)) < 1e-12 and abs(x) < 1e15:
        return str(int(round(x)))
    s = ("%.10g" % x)
    return s

def calculate(q):
    s = q.strip()
    if not re.search(r"\d", s) or not re.fullmatch(r"[0-9a-zA-Z_+\-*/^%().,\s×÷]+", s):
        return None
    if not re.search(r"[+\-*/^%×÷]|[a-zA-Z]\(", s):          # a lone number is not a calculation
        return None
    expr = s.replace("×", "*").replace("÷", "/").replace("^", "**")
    expr = re.sub(r"(?<=\d),(?=\d)", ".", expr)
    expr = re.sub(r"(\d+(?:\.\d+)?)\s*%\s*(?=$|[+\-*/)])", r"(\1/100)", expr)   # 15% -> 0.15
    try:
        tree = ast.parse(expr, mode="eval")
        return fmt_number(_eval(tree))
    except Exception:
        return None

# ── files ─────────────────────────────────────────────────
SKIP_DIRS = {"node_modules", "__pycache__", "snap", "site-packages", "venv", ".git"}

def find_files(query, limit):
    tokens = [t for t in query.lower().split() if t]
    if not tokens:
        return []
    found = []
    # Baloo (the KDE file index) when it is installed and indexing
    baloo = shutil.which("baloosearch") or shutil.which("baloosearch5")
    if baloo:
        try:
            out = subprocess.run([baloo, "-l", str(limit * 2), query], capture_output=True, text=True, timeout=1.5).stdout
            for line in out.splitlines():
                line = line.strip()
                if line.startswith("/") and os.path.exists(line):
                    found.append(line)
        except Exception:
            pass
    if len(found) < limit:
        deadline = time.time() + 0.45
        seen = set(found)
        base_depth = HOME.rstrip("/").count("/")
        for root, dirs, files in os.walk(HOME):
            if time.time() > deadline or len(found) >= limit * 3:
                break
            dirs[:] = [d for d in dirs if not d.startswith(".") and d not in SKIP_DIRS]
            if root.count("/") - base_depth >= 4:
                dirs[:] = []
            for name in files + dirs:
                low = name.lower()
                if all(t in low for t in tokens) and not name.startswith("."):
                    p = os.path.join(root, name)
                    if p not in seen:
                        seen.add(p)
                        found.append(p)
    def rank(p):
        n = os.path.basename(p).lower()
        return (0 if n.startswith(tokens[0]) else 1, p.count("/"), n)
    found.sort(key=rank)
    return found[:limit]

def file_icon(path):
    if os.path.isdir(path):
        return "folder"
    ext = os.path.splitext(path)[1].lower()
    kinds = {
        "image-x-generic": (".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg", ".bmp"),
        "video-x-generic": (".mp4", ".mkv", ".avi", ".mov", ".webm"),
        "audio-x-generic": (".mp3", ".flac", ".ogg", ".wav", ".m4a"),
        "application-pdf": (".pdf",),
        "application-x-compressed-tar": (".zip", ".tar", ".gz", ".xz", ".7z", ".rar"),
        "x-office-document": (".doc", ".docx", ".odt", ".rtf"),
        "x-office-spreadsheet": (".xls", ".xlsx", ".ods", ".csv"),
        "x-office-presentation": (".ppt", ".pptx", ".odp"),
        "text-x-script": (".sh", ".py", ".js", ".qml"),
    }
    for icon, exts in kinds.items():
        if ext in exts:
            return icon
    return "text-x-generic"

# ── web ───────────────────────────────────────────────────
ENGINES = {
    "google": ("Google", "Google", "https://www.google.com/search?q="),
    "yandex": ("Яндекс", "Yandex", "https://yandex.ru/search/?text="),
    "yahoo": ("Yahoo", "Yahoo", "https://search.yahoo.com/search?p="),
    "ecosia": ("Ecosia", "Ecosia", "https://www.ecosia.org/search?q="),
    "ddg": ("DuckDuckGo", "DuckDuckGo", "https://duckduckgo.com/?q="),
    "mailru": ("Mail.ru", "Mail.ru", "https://go.mail.ru/search?q="),
    "perplexity": ("Perplexity", "Perplexity", "https://www.perplexity.ai/search?q="),
    "bing": ("Bing", "Bing", "https://www.bing.com/search?q="),
    "yep": ("Yep", "Yep", "https://yep.com/web?q="),
    "brave": ("Brave Search", "Brave Search", "https://search.brave.com/search?q="),
    "qwant": ("Qwant", "Qwant", "https://www.qwant.com/?q="),
}

# ── main ──────────────────────────────────────────────────
def build(query, engine, want_files):
    q = query.strip()
    results = []
    if not q:
        return results
    G_CALC, G_APPS = tr("Вычисление", "Calculation"), tr("Приложения", "Applications")
    G_SET, G_FILES, G_WEB = tr("Настройки", "Settings"), tr("Файлы", "Files"), tr("Интернет", "Internet")

    val = calculate(q)
    if val is not None:
        results.append({"group": G_CALC, "kind": "calc", "title": "= " + val, "subtitle": q + "  ·  " + tr("Enter — скопировать", "Enter to copy"),
                        "icon": "accessories-calculator", "target": val, "extra": ""})

    apps, kcms = load_index()
    alt = other_layout(q)
    hit_apps = search_items(apps, q, 7)
    hit_kcms = search_items(kcms, q, 4)
    if alt and not hit_apps and not hit_kcms:
        hit_apps = search_items(apps, alt, 7)
        hit_kcms = search_items(kcms, alt, 4)
    # Enter opens the first result. An application / setting only goes first when its NAME matches what was
    # typed; any other text (a shop, a person, a question) is a web search first.
    strong = any(sc >= STRONG for _, sc in hit_apps + hit_kcms)
    app_rows = [{"group": G_APPS, "kind": "app", "title": a["name"], "subtitle": a["generic"] or a["comment"],
                 "icon": a["icon"] or "application-x-executable", "target": a["path"], "extra": a["id"]} for a, _ in hit_apps]
    kcm_rows = [{"group": G_SET, "kind": "kcm", "title": k["name"], "subtitle": k["comment"] or k["generic"],
                 "icon": k["icon"] or "preferences-system", "target": k["target"], "extra": ""} for k, _ in hit_kcms]
    file_rows = []
    # a path typed by hand
    path = os.path.expanduser(q) if q.startswith(("/", "~")) else ""
    typed_path = bool(path) and os.path.exists(path)
    if typed_path:
        file_rows.append({"group": G_FILES, "kind": "file", "title": os.path.basename(path.rstrip("/")) or path,
                          "subtitle": path, "icon": file_icon(path), "target": path,
                          "extra": "dir" if os.path.isdir(path) else ""})
    elif want_files and len(q) >= 2 and not val:
        for p in find_files(q, 6):
            shown = p.replace(HOME, "~", 1) if p.startswith(HOME) else p
            file_rows.append({"group": G_FILES, "kind": "file", "title": os.path.basename(p),
                              "subtitle": os.path.dirname(shown), "icon": file_icon(p), "target": p,
                              "extra": "dir" if os.path.isdir(p) else ""})

    # a link typed by hand: it is opened in the default browser as it is
    is_url = bool(re.match(r"^(https?://|www\.)\S+$", q, re.I)) or (
        not val and " " not in q and bool(re.match(r"^[\w-]+(\.[\w-]+)*\.(com|ru|org|net|io|dev|app|su|me|tv|info|рф|shop|store|online|site|xyz|ai|co|uk|de|fr|by|kz|ua|pro|cloud|tech|club|space|eu|us|ca|jp|cn|pl|nl|ch|cz)(/\S*)?$", q, re.I)))
    url_rows = []
    if is_url:
        url = q if re.match(r"^https?://", q, re.I) else "https://" + q
        url_rows.append({"group": G_WEB, "kind": "url", "title": tr("Открыть ссылку", "Open link"), "subtitle": url,
                         "icon": "internet-web-browser", "target": url, "extra": ""})

    eng = ENGINES.get(engine, ENGINES["google"])
    name, base = tr(eng[0], eng[1]), eng[2]
    web_row = {"group": G_WEB, "kind": "web", "title": tr("Искать в интернете: ", "Search the web for: ") + q,
               "subtitle": name, "icon": "internet-web-browser", "target": base + urllib.parse.quote_plus(q), "extra": ""}

    if url_rows:
        results += url_rows + app_rows + kcm_rows + file_rows + [web_row]
    elif strong or typed_path:
        results += app_rows + kcm_rows + file_rows + [web_row]
    else:
        results += [web_row] + app_rows + kcm_rows + file_rows
    return results

def main(argv):
    engine, want_files, lang = "google", True, None
    args = list(argv)
    query = ""
    while args:
        a = args.pop(0)
        if a == "--engine" and args:
            engine = args.pop(0)
        elif a == "--files" and args:
            want_files = args.pop(0) != "0"
        elif a == "--lang" and args:
            lang = args.pop(0)
        elif a == "--":
            query = " ".join(args)
            break
        else:
            query = (query + " " + a).strip()
    set_lang(lang)
    try:
        res = build(query, engine, want_files)
    except Exception as e:                                       # never leave the window with nothing
        res = []
        sys.stderr.write("orizon-search: %s\n" % e)
    sys.stdout.write(json.dumps({"results": res}, ensure_ascii=False))
    sys.stdout.write("\n")

if __name__ == "__main__":
    main(sys.argv[1:])
