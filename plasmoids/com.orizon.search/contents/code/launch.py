#!/usr/bin/env python3
"""Starts an application from its .desktop file: the launcher of the ORIZON start menus and of the search.

    launch.py <file.desktop> [desktop-id]

It reads the Exec line of the file itself and starts the program (detached, in its own session): nothing between the click and
the program can fail silently. Before, "kioclient5 exec ..." was used alone, and on some systems it returned at once without
starting anything ("the application does not open from the menu, but opens from the taskbar"). If the program cannot be
started or ends within a second with an error, the other ways are tried one after another (gtk-launch, kioclient5, gio).
What happened is written to ~/.cache/orizon/launch.log (send it when an application does not open).
"""
import os, re, shlex, shutil, subprocess, sys, time

LOGDIR = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "orizon")
LOG = os.path.join(LOGDIR, "launch.log")


def log(msg):
    try:
        os.makedirs(LOGDIR, exist_ok=True)
        if os.path.exists(LOG) and os.path.getsize(LOG) > 400000:
            os.replace(LOG, LOG + ".old")
        with open(LOG, "a", encoding="utf-8") as f:
            f.write("%s  %s\n" % (time.strftime("%F %T"), msg))
    except OSError:
        pass


def read_entry(path):
    """The keys of the [Desktop Entry] group (the unlocalized ones)."""
    entry, inside = {}, False
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for raw in f:
                line = raw.strip()
                if not line or line.startswith("#"):
                    continue
                if line.startswith("["):
                    inside = (line == "[Desktop Entry]")
                    continue
                if inside and "=" in line:
                    k, v = line.split("=", 1)
                    k = k.strip()
                    if "[" not in k:
                        entry[k] = v.strip()
    except OSError as e:
        log("cannot read %s: %s" % (path, e))
    return entry


def build_command(entry, path):
    """Exec= without the field codes (%f %U ...), as a list of arguments."""
    line = entry.get("Exec", "")
    if not line:
        return []
    try:
        tokens = shlex.split(line)
    except ValueError:
        tokens = line.split()
    out = []
    for t in tokens:
        if t in ("%f", "%F", "%u", "%U", "%d", "%D", "%n", "%N", "%v", "%m"):
            continue
        if t == "%i":
            if entry.get("Icon"):
                out += ["--icon", entry["Icon"]]
            continue
        t = t.replace("%c", entry.get("Name", "")).replace("%k", path).replace("%%", "\0")
        t = re.sub(r"%[fFuUdDnNvm]", "", t).replace("\0", "%")
        out.append(t)
    return out


def in_terminal(cmd):
    for term, flag in (("konsole", "-e"), ("x-terminal-emulator", "-e"), ("xterm", "-e"), ("gnome-terminal", "--")):
        if shutil.which(term):
            return [term, flag] + cmd
    return cmd


def fallbacks(path, ident):
    steps = []
    if shutil.which("gtk-launch") and ident:
        steps.append(["gtk-launch", ident])
    if shutil.which("kioclient5"):
        steps.append(["kioclient5", "exec", path])
    if shutil.which("gio"):
        steps.append(["gio", "launch", path])
    for cmd in steps:
        try:
            r = subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=20)
            log("fallback %s -> %s %s" % (" ".join(cmd), r.returncode, (r.stderr or "").strip()[:200]))
            if r.returncode == 0:
                return True
        except (OSError, subprocess.SubprocessError) as e:
            log("fallback %s failed: %s" % (" ".join(cmd), e))
    return False


def main():
    if len(sys.argv) < 2:
        return 2
    path = sys.argv[1]
    ident = sys.argv[2] if len(sys.argv) > 2 else os.path.basename(path)
    entry = read_entry(path)
    cmd = build_command(entry, path)
    if not cmd or entry.get("DBusActivatable", "").lower() == "true" and not entry.get("Exec"):
        log("%s: no Exec line, using the other launchers" % path)
        return 0 if fallbacks(path, ident) else 1
    if entry.get("Terminal", "").lower() == "true":
        cmd = in_terminal(cmd)
    cwd = entry.get("Path") if entry.get("Path") and os.path.isdir(entry.get("Path", "")) else None
    env = dict(os.environ)
    env.setdefault("XDG_CURRENT_DESKTOP", "KDE")
    try:
        os.makedirs(LOGDIR, exist_ok=True)
        err = open(os.path.join(LOGDIR, "launch-app.err"), "ab")
    except OSError:
        err = subprocess.DEVNULL
    try:
        proc = subprocess.Popen(cmd, cwd=cwd, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=err,
                                start_new_session=True, close_fds=True)
    except OSError as e:
        log("%s: cannot start %s (%s): trying the other launchers" % (ident, cmd[0], e))
        return 0 if fallbacks(path, ident) else 1
    time.sleep(0.9)
    rc = proc.poll()
    if rc is not None and rc != 0:
        log("%s: %s ended at once with code %s: trying the other launchers" % (ident, " ".join(cmd), rc))
        return 0 if fallbacks(path, ident) else 1
    log("%s: started (%s)" % (ident, " ".join(cmd)[:160]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
