#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
ORIZON Start menu — the list of applications.

    python3 apps.py [--lang ru]

prints one JSON document:
  apps      [{id, name, generic, comment, icon, path, keywords, cat, catName, letter}]  (all menu entries)
  folders   [{id, name, icon, path}]                                                  (the user's standard folders)
  defaults  [id, ...]                                                                  (what to pin as tiles at the first start)
"""
import json
import os
import re
import sys

HOME = os.path.expanduser("~")

def detect_lang(arg=None):
    if arg:
        return arg
    for var in ("LC_ALL", "LC_MESSAGES", "LANG", "LANGUAGE"):
        v = os.environ.get(var)
        if v and v != "C":
            return v
    return "en"

LANG = "en"

LANG_KEYS = []

def set_lang(arg=None):
    global LANG, LANG_KEYS
    LANG = detect_lang(arg)
    base = re.split(r"[.@:]", LANG.split(":")[0])[0]          # ru_RU.UTF-8 -> ru_RU
    LANG_KEYS = [base] + ([base.split("_")[0]] if "_" in base else [])

def ru():
    return bool(LANG_KEYS) and LANG_KEYS[-1] == "ru"

def tr(rus, eng):
    return rus if ru() else eng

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

# ── categories: one main group per application, like the Windows 10 list ──
CATS = [
    # id, Russian, English, freedesktop categories (first group that matches wins)
    ("games", "Игры", "Games", ["Game"]),
    ("office", "Офис", "Office", ["Office", "WordProcessor", "Spreadsheet", "Presentation", "Calendar", "ContactManagement", "Finance", "Dictionary", "Database"]),
    ("dev", "Разработка", "Development", ["Development", "IDE", "Debugger", "Profiling", "RevisionControl", "GUIDesigner"]),
    ("graphics", "Графика", "Graphics", ["Graphics", "2DGraphics", "3DGraphics", "RasterGraphics", "VectorGraphics", "Photography", "Scanning", "OCR", "Viewer"]),
    ("edu", "Наука и образование", "Education and science", ["Education", "Science", "Math", "Astronomy", "Chemistry", "Physics", "Geography", "Languages"]),
    ("media", "Мультимедиа", "Multimedia", ["AudioVideo", "Audio", "Video", "Player", "Music", "Recorder", "Midi", "Mixer", "Sequencer", "Tuner", "TV"]),
    ("net", "Интернет", "Internet", ["Network", "WebBrowser", "Email", "InstantMessaging", "Chat", "IRCClient", "FileTransfer", "P2P", "News", "RemoteAccess", "Telephony", "VideoConference"]),
    ("system", "Система", "System", ["System", "Settings", "Monitor", "Security", "PackageManager", "TerminalEmulator", "FileManager", "Emulator", "HardwareSettings", "DesktopSettings"]),
    ("utils", "Стандартные", "Utilities", ["Utility", "Accessibility", "Archiving", "Compression", "TextEditor", "Calculator", "Clock", "FileTools", "Documentation"]),
]

def category_of(cats):
    have = set(c for c in cats.split(";") if c)
    for order, (cid, rus, eng, members) in enumerate(CATS):
        if have & set(members):
            return cid, tr(rus, eng), order
    return "other", tr("Прочее", "Other"), len(CATS)

def letter_of(name):
    ch = name.strip()[:1].upper()
    return ch if ch.isalpha() else "#"

def load_apps():
    apps, ids = [], set()
    for d in app_dirs():
        try:
            names = sorted(os.listdir(d))
        except OSError:
            continue
        for fn in names:
            if not fn.endswith(".desktop") or fn in ids:
                continue
            path = os.path.join(d, fn)
            e = parse_desktop(path)
            if not e or e.get("Type", "Application") != "Application":
                continue
            if truthy(e.get("Hidden", "")) or truthy(e.get("NoDisplay", "")):
                ids.add(fn)                                # a hidden entry also hides the same file of the folders after it
                continue
            if not e.get("Exec") or not in_kde(e):
                continue
            if re.search(r"kcmshell5|systemsettings5?\s+kcm_", e.get("Exec", "")):
                continue                                   # single settings pages are not applications
            ids.add(fn)
            cid, cname, corder = category_of(e.get("Categories", ""))
            name = e.get("Name", "") or fn[:-len(".desktop")]
            apps.append({
                "id": fn, "name": name, "generic": e.get("GenericName", ""), "comment": e.get("Comment", ""),
                "icon": e.get("Icon", "") or "application-x-executable", "path": path,
                "keywords": [k for k in re.split(r"[;,]", e.get("Keywords", "")) if k],
                "cat": cid, "catName": cname, "catOrder": corder, "letter": letter_of(name),
            })
    apps.sort(key=lambda a: a["name"].lower())
    seen, unique = set(), []
    for a in apps:                                   # the same name with the same icon is the same program twice
        key = (a["name"].lower(), a["icon"])
        if key not in seen:
            seen.add(key)
            unique.append(a)
    return unique

def recent_files(limit=8):
    """the newest documents that GTK / Qt applications report in recently-used.xbel"""
    import time, urllib.parse
    import xml.etree.ElementTree as ET
    from datetime import datetime, timezone
    path = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "recently-used.xbel")
    out = []
    try:
        root = ET.parse(path).getroot()
    except Exception:
        return out
    for bm in root.iter("bookmark"):
        href = bm.get("href", "")
        if not href.startswith("file://"):
            continue
        p = urllib.parse.unquote(href[7:])
        if not os.path.isfile(p):
            continue
        stamp = bm.get("modified") or bm.get("visited") or bm.get("added") or ""
        try:
            t = datetime.strptime(stamp[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc).timestamp()
        except ValueError:
            t = 0
        out.append({"name": os.path.basename(p), "path": p, "time": int(t)})
    out.sort(key=lambda x: x["time"], reverse=True)
    seen, res = set(), []
    for f in out:
        if f["path"] not in seen:
            seen.add(f["path"])
            res.append(f)
    return res[:limit]

def load_folders():
    home = os.path.expanduser("~")
    dirs = {}
    try:
        with open(os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.join(home, ".config"), "user-dirs.dirs"), encoding="utf-8") as f:
            for line in f:
                m = re.match(r'^XDG_(\w+)_DIR="?([^"\n]*)"?', line.strip())
                if m:
                    dirs[m.group(1)] = m.group(2).replace("$HOME", home)
    except OSError:
        pass
    def p(key, default):
        return dirs.get(key) or os.path.join(home, default)
    return [
        {"id": "home", "name": tr("Личная папка", "Home"), "icon": "user-home", "path": home},
        {"id": "documents", "name": tr("Документы", "Documents"), "icon": "folder-documents", "path": p("DOCUMENTS", "Documents")},
        {"id": "downloads", "name": tr("Загрузки", "Downloads"), "icon": "folder-download", "path": p("DOWNLOAD", "Downloads")},
        {"id": "music", "name": tr("Музыка", "Music"), "icon": "folder-music", "path": p("MUSIC", "Music")},
        {"id": "pictures", "name": tr("Изображения", "Pictures"), "icon": "folder-pictures", "path": p("PICTURES", "Pictures")},
        {"id": "videos", "name": tr("Видео", "Videos"), "icon": "folder-videos", "path": p("VIDEOS", "Videos")},
        {"id": "desktop", "name": tr("Рабочий стол", "Desktop"), "icon": "user-desktop", "path": p("DESKTOP", "Desktop")},
    ]

# the first existing one of each group is pinned as a tile at the first start
DEFAULT_GROUPS = [
    # whatever browser the person has: Debian calls Firefox "firefox-esr"; nothing is installed for this, a browser that
    # is not there is simply not pinned
    ["firefox-esr.desktop", "firefox.desktop", "org.mozilla.firefox.desktop", "librewolf.desktop", "io.gitlab.librewolf-community.desktop",
     "google-chrome.desktop", "chromium.desktop", "chromium-browser.desktop", "brave-browser.desktop", "vivaldi-stable.desktop",
     "microsoft-edge.desktop", "opera.desktop", "yandex-browser.desktop", "org.kde.falkon.desktop", "epiphany.desktop", "org.gnome.Epiphany.desktop"],
    ["org.kde.dolphin.desktop"],
    ["systemsettings.desktop", "org.kde.systemsettings.desktop"],
    ["org.kde.konsole.desktop"],
    ["io.github.kolunmi.Bazaar.desktop", "org.kde.discover.desktop"],
    ["org.kde.kate.desktop", "org.kde.kwrite.desktop"],
    ["org.kde.gwenview.desktop"],
    ["org.kde.kcalc.desktop"],
    ["org.kde.ark.desktop"],
]

def default_tiles(apps):
    have = set(a["id"] for a in apps)
    out = []
    for group in DEFAULT_GROUPS:
        for cand in group:
            if cand in have:
                out.append(cand)
                break
    return out

def user_name():
    try:
        import pwd
        pw = pwd.getpwuid(os.getuid())
        return (pw.pw_gecos.split(",")[0] or pw.pw_name).strip() or pw.pw_name
    except Exception:
        return os.environ.get("USER", "")

def main(argv):
    lang = None
    if "--lang" in argv and argv.index("--lang") + 1 < len(argv):
        lang = argv[argv.index("--lang") + 1]
    set_lang(lang)
    apps = load_apps()
    sys.stdout.write(json.dumps({"apps": apps, "folders": load_folders(), "defaults": default_tiles(apps), "user": user_name(), "recentFiles": recent_files()}, ensure_ascii=False))
    sys.stdout.write("\n")

if __name__ == "__main__":
    main(sys.argv[1:])
