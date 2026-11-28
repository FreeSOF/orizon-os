#!/usr/bin/env python3
# ============================================================
#  matrix — ORIZON easter egg: digital rain in your terminal
#
#      matrix                 intro + falling code (any key quits)
#      matrix --no-intro      straight to the rain
#      matrix -c red          colour: green (default), red, blue
#      matrix -s 1.5          speed multiplier (default 1.0)
#      matrix -a              ASCII-only symbols (no katakana)
#
#  Knock, knock, Neo.
# ============================================================
import argparse
import curses
import locale
import random
import sys
import time

# Colour ramps (xterm-256): head, bright, mid-bright, mid, dim, faint
RAMPS = {
    "green": [231, 46, 40, 34, 28, 22],
    "red":   [231, 210, 196, 160, 124, 88],
    "blue":  [231, 117, 45, 33, 27, 18],
}
# Fallback for 8-colour terminals
BASIC = {"green": curses.COLOR_GREEN, "red": curses.COLOR_RED, "blue": curses.COLOR_BLUE}

KANA = [chr(c) for c in range(0xFF66, 0xFF9E)]       # half-width katakana (1 cell wide)
ASCII = list("0123456789:.=*+-<>|")
INTRO = ["Wake up, Neo...", "The Matrix has you...", "Follow the white rabbit."]


class Rain:
    def __init__(self, stdscr, glyphs, speed):
        self.scr = stdscr
        self.glyphs = glyphs
        self.speed = speed
        self.resize()

    def resize(self):
        self.h, self.w = self.scr.getmaxyx()
        self.grid = [[random.choice(self.glyphs) for _ in range(self.w)] for _ in range(self.h)]
        self.cols = [self.new_drop(initial=True) for _ in range(self.w)]

    def new_drop(self, initial=False):
        length = random.randint(max(4, self.h // 4), max(8, int(self.h * 0.9)))
        start = random.randint(-self.h, 0) if initial else random.randint(-self.h // 2, 0)
        return {
            "head": start,
            "len": length,
            "speed": random.uniform(0.25, 1.0) * self.speed,
            "acc": 0.0,
        }

    def step(self):
        for x, d in enumerate(self.cols):
            d["acc"] += d["speed"]
            while d["acc"] >= 1.0:
                d["acc"] -= 1.0
                d["head"] += 1
                if 0 <= d["head"] < self.h:
                    self.grid[d["head"]][x] = random.choice(self.glyphs)
            if d["head"] - d["len"] >= self.h:
                self.cols[x] = self.new_drop()
        # shimmer: random glyphs flicker as they fall
        for _ in range(max(1, self.w * self.h // 120)):
            y = random.randrange(self.h)
            x = random.randrange(self.w)
            self.grid[y][x] = random.choice(self.glyphs)

    def draw(self, attrs):
        self.scr.erase()
        for x, d in enumerate(self.cols):
            head, length = d["head"], d["len"]
            top = max(0, head - length + 1)
            bottom = min(self.h - 1, head)
            for y in range(top, bottom + 1):
                dist = head - y
                frac = dist / length
                if dist == 0:
                    a = attrs[0]
                elif frac < 0.12:
                    a = attrs[1]
                elif frac < 0.35:
                    a = attrs[2]
                elif frac < 0.6:
                    a = attrs[3]
                elif frac < 0.85:
                    a = attrs[4]
                else:
                    a = attrs[5]
                try:
                    self.scr.addstr(y, x, self.grid[y][x], a)
                except curses.error:
                    pass          # bottom-right cell can't be written
        self.scr.refresh()


def setup_colors(name):
    curses.start_color()
    try:
        curses.use_default_colors()
    except curses.error:
        pass
    attrs = []
    if curses.COLORS >= 256:
        for i, c in enumerate(RAMPS[name]):
            curses.init_pair(i + 1, c, -1)
            attrs.append(curses.color_pair(i + 1) | (curses.A_BOLD if i == 0 else 0))
    else:
        base = BASIC[name]
        curses.init_pair(1, curses.COLOR_WHITE, -1)
        curses.init_pair(2, base, -1)
        attrs = [curses.color_pair(1) | curses.A_BOLD,
                 curses.color_pair(2) | curses.A_BOLD,
                 curses.color_pair(2) | curses.A_BOLD,
                 curses.color_pair(2),
                 curses.color_pair(2),
                 curses.color_pair(2) | curses.A_DIM]
    return attrs


def key_pressed(scr):
    """True if a real key was pressed (resize events don't count)."""
    k = scr.getch()
    return k != -1 and k != curses.KEY_RESIZE


def intro(scr, attrs):
    """Typewriter intro. Returns False if the user skipped it."""
    scr.timeout(0)
    for line in INTRO:
        h, w = scr.getmaxyx()
        y, x0 = h // 2, max(0, (w - len(line)) // 2)
        scr.erase()
        for i, ch in enumerate(line):
            try:
                scr.addstr(y, x0 + i, ch, attrs[2] | curses.A_BOLD)
            except curses.error:
                pass
            scr.refresh()
            for _ in range(7):                       # ~70 ms per letter, key-skippable
                if key_pressed(scr):
                    return False
                time.sleep(0.01)
        for _ in range(130):                         # hold ~1.3 s
            if key_pressed(scr):
                return False
            time.sleep(0.01)
    scr.erase()
    scr.refresh()
    return True


def run(scr, args):
    try:
        curses.curs_set(0)
    except curses.error:
        pass
    attrs = setup_colors(args.color)
    scr.bkgd(" ")
    if not args.no_intro:
        intro(scr, attrs)

    enc = (locale.getpreferredencoding(False) or "").lower()
    glyphs = ASCII if (args.ascii or "utf" not in enc) else KANA + ASCII[:10]
    rain = Rain(scr, glyphs, args.speed)

    scr.timeout(40)                                  # ~25 fps
    while True:
        k = scr.getch()
        if k == curses.KEY_RESIZE:
            curses.update_lines_cols()
            rain.resize()
        elif k != -1:
            break
        rain.step()
        rain.draw(attrs)


def main():
    p = argparse.ArgumentParser(prog="matrix", description="Digital rain. Any key quits.")
    p.add_argument("-n", "--no-intro", action="store_true", help="skip the intro")
    p.add_argument("-a", "--ascii", action="store_true", help="ASCII symbols only")
    p.add_argument("-c", "--color", choices=sorted(RAMPS), default="green")
    p.add_argument("-s", "--speed", type=float, default=1.0, help="speed multiplier (default 1.0)")
    args = p.parse_args()
    args.speed = min(5.0, max(0.2, args.speed))

    if not sys.stdout.isatty():
        print("matrix: needs an interactive terminal", file=sys.stderr)
        sys.exit(1)

    locale.setlocale(locale.LC_ALL, "")
    try:
        curses.wrapper(run, args)
    except KeyboardInterrupt:
        pass
    print("You took the red pill. Welcome to the real world.")


if __name__ == "__main__":
    main()
