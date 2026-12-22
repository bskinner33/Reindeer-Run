#!/usr/bin/env python3
"""Lay out the 40 places for presents in a reindeer's territory (a design tool).

    python tools/place_presents.py            # show what each territory has now
    python tools/place_presents.py --write candy ridge woods hollow lake stage
    python tools/place_presents.py --avoid build/studio-unit.log --write ridge   # after measuring: lay it all out again
    python tools/place_presents.py --avoid build/studio-unit.log --move ridge    # after measuring: move only the bad places

From v1.0 rc3 every present belongs to the sleeping reindeer: none is near the
safe line. The walls, buildings, landmarks and hiding places of a territory are
drawn by hand in src/shared/Regions.luau; this tool then works out where the
presents go, by the same rule in every territory, and writes the `gifts` list
of each named theme back into that file:

    green  16  a ring round the reindeer's bed, 30 to 47 studs from it
    gold    4  right beside the bed (about 10 studs)
    red    14  beyond the bed, spread over the far half of the territory
    gold    6  the treasure at the far end

Every place is at least GIFT_MIN_HOME_STUDS from the safe line, clear of walls,
buildings, landmarks and hiding places, and they are spread out so that both
sides of a territory have their share. Comet's meadow was laid out by hand and
is only measured, never rewritten, unless it is named.

It only writes data. Whether the result is fair is for the rule tests
(`unit --only "world"`), the map check (`map`) and the pretend players'
tables to say - and whether it is fun, for people.

Measuring comes back in: `python tools/studio_test.py unit --only zzzz --reports
placement` has pretend players take every present and run home, and lists the
places where the reindeer never gave chase ("trivial") or nobody got home
("impossible"). `--avoid <that log>` adds those places to the theme's `avoid`
list in Regions.luau, and the next layout keeps clear of them. `--move` is the
gentler way: every place that measured well stays exactly where it is, and only
the listed ones go somewhere else of the same kind (a place nobody got home from
moves nearer the middle and nearer home; a place with no chase moves to where
the reindeer can see it from her bed).
"""

from __future__ import annotations

import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REGIONS = ROOT / "src" / "shared" / "Regions.luau"
CONFIG = ROOT / "src" / "shared" / "Config.luau"

WANT = {"green": 16, "red": 14, "gold": 10}
GOLD_BESIDE = 4


# --- reading the Lua tables -----------------------------------------------------------

def strip_comments(text: str) -> str:
    return re.sub(r"--[^\n]*", "", text)


def parse_value(text: str, i: int):
    """A number, a string or a table from Lua source. Returns (value, next index)."""
    while text[i] in " \t\r\n,":
        i += 1
    c = text[i]
    if c == "{":
        items, named = [], {}
        i += 1
        while True:
            while text[i] in " \t\r\n,":
                i += 1
            if text[i] == "}":
                i += 1
                break
            m = re.match(r"([A-Za-z_]\w*)\s*=\s*", text[i:])
            if m:
                value, i = parse_value(text, i + m.end())
                named[m.group(1)] = value
            else:
                value, i = parse_value(text, i)
                items.append(value)
        return (named if named and not items else (items if not named else {"_": items, **named})), i
    if c == '"':
        j = text.index('"', i + 1)
        return text[i + 1:j], j + 1
    m = re.match(r"-?\d+(\.\d+)?", text[i:])
    if not m:
        raise ValueError("cannot read Lua near: " + text[i:i + 40])
    return float(m.group(0)), i + m.end()


def theme_span(source: str, name: str):
    """Where a theme's table starts and ends in the file."""
    m = re.search(r"\n\t" + name + r" = \{\n", source)
    if not m:
        raise SystemExit(f"no theme named {name!r} in {REGIONS}")
    start = m.end() - 2
    depth, i = 0, start
    while True:
        if source[i] == "{":
            depth += 1
        elif source[i] == "}":
            depth -= 1
            if depth == 0:
                return start, i + 1
        elif source.startswith("--", i):
            i = source.index("\n", i)
        i += 1


# --- the shape of a territory (the same sums as src/shared/Layout.luau) -----------------

class Region:
    def __init__(self, theme: dict, depth: float, config: dict):
        self.theme, self.depth = theme, depth
        self.R0 = config["VILLAGE_RADIUS"]
        self.border = config["REGION_BORDER"]
        self.tan = math.tan(math.pi / config["LEVELS"])
        self.den = self.at(*theme["den"])
        self.den_out = self.from_line(*self.den)
        halves = config["WALL_HALF"]
        self.rects = []  # (cx, cz, half length, half thickness, dx, dz)
        for wall in theme.get("walls", []):
            ax, az = self.at(wall[0], wall[1], True)
            bx, bz = self.at(wall[2], wall[3], True)
            self.add_rect(ax, az, bx, bz, halves.get(wall[4], 1.5))
        for block in theme.get("blocks", []):
            bx, bz = self.at(block[0], block[1])
            turn = math.radians(block[4] if len(block) > 4 else 0)
            dx, dz, half = math.cos(turn), math.sin(turn), block[2] / 2
            self.add_rect(bx - dx * half, bz - dz * half, bx + dx * half, bz + dz * half, block[3] / 2)
        self.circles = []  # (x, z, radius to keep clear)
        for mark in theme.get("marks", []):
            x, z = self.at(mark[0], mark[1])
            self.circles.append((x, z, (mark[3] if len(mark) > 3 else 5) + 5))
        for hide in theme.get("hides", []):
            x, z = self.at(hide[0], hide[1])
            self.circles.append((x, z, config["HIDE_RADIUS"] + 5))
        # places that were measured and found to be no chase, or no way home
        self.avoid = [self.at(a[0], a[1]) for a in theme.get("avoid", [])]

    def half_width(self, lz: float) -> float:
        return (self.R0 - lz) * self.tan

    def at(self, u: float, v: float, to_border: bool = False):
        lz = -v * self.depth
        half = self.half_width(lz)
        return (u * (half + 1), lz) if to_border else (u * (half - self.border) * 0.9, lz)

    def uv(self, x: float, lz: float):
        return x / ((self.half_width(lz) - self.border) * 0.9), -lz / self.depth

    def from_line(self, x: float, lz: float) -> float:
        return math.hypot(x, self.R0 - lz) - self.R0

    def from_den(self, x: float, lz: float) -> float:
        return math.hypot(x - self.den[0], lz - self.den[1])

    def add_rect(self, x1, z1, x2, z2, half):
        length = math.hypot(x2 - x1, z2 - z1)
        if length > 0.5:
            self.rects.append(((x1 + x2) / 2, (z1 + z2) / 2, length / 2, half, (x2 - x1) / length, (z2 - z1) / length))

    def clear(self, x: float, lz: float, room: float = 5.0) -> bool:
        """Open ground with room round it: not in or beside a wall, a building, a landmark or a hiding place."""
        if lz < -self.depth + 9 or abs(x) > self.half_width(lz) - self.border - 7:
            return False
        for cx, cz, hl, ht, dx, dz in self.rects:
            ox, oz = x - cx, lz - cz
            along, across = ox * dx + oz * dz, -ox * dz + oz * dx
            if abs(along) < hl + room and abs(across) < ht + room:
                return False
        for cx, cz, r in self.circles:
            if math.hypot(x - cx, lz - cz) < r:
                return False
        for ax, az in self.avoid:
            if room >= 5 and math.hypot(x - ax, lz - az) < 13:
                return False
        return True

    def sees_bed(self, x: float, lz: float) -> bool:
        """Nothing solid between this place and the reindeer's bed: she guards it from where she lies."""
        steps = max(2, int(self.from_den(x, lz) / 1.5))
        for i in range(1, steps):
            t = i / steps
            px, pz = x + (self.den[0] - x) * t, lz + (self.den[1] - lz) * t
            for cx, cz, hl, ht, dx, dz in self.rects:
                ox, oz = px - cx, pz - cz
                if abs(ox * dx + oz * dz) < hl and abs(-ox * dz + oz * dx) < ht:
                    return False
        return True


def spread(candidates, count, taken, apart, first=None):
    """Pick `count` places as far from each other (and from `taken`) as can be."""
    chosen = []
    pool = list(candidates)
    while len(chosen) < count and pool:
        others = taken + chosen
        if not others:
            best = first(pool) if first else pool[0]
        else:
            best = max(pool, key=lambda c: min(math.hypot(c[0] - o[0], c[1] - o[1]) for o in others))
            if min(math.hypot(best[0] - o[0], best[1] - o[1]) for o in others) < apart:
                break
        chosen.append(best)
        pool.remove(best)
    return chosen


def lay_out(region: Region, min_home: float):
    step = 3.0
    grid = []
    z = -step
    while z > -region.depth:
        half = region.half_width(z)
        x = -math.floor(half / step) * step
        while x <= half:
            if region.clear(x, z) and region.from_line(x, z) >= min_home + 2:
                grid.append((x, z))
            x += step
        z -= step

    in_sight = {c for c in grid if region.from_den(*c) <= 50 and region.sees_bed(*c)}

    def ring(lo, hi, bins, target, turn=0.0, apart=10.0):
        """One place in each slice of a ring round the bed, where there is room for one."""
        picks = []
        for b in range(bins):
            best = None
            for c in grid:
                d = region.from_den(*c)
                if lo <= d <= hi and c in in_sight and all(math.hypot(c[0] - o[0], c[1] - o[1]) >= apart for o in picks):
                    angle = (math.degrees(math.atan2(c[1] - region.den[1], c[0] - region.den[0])) - turn) % 360
                    if int(angle // (360 / bins)) == b:
                        want = target[b % len(target)]
                        centre = (b + 0.5) * 360 / bins
                        score = abs(d - want) + abs(angle - centre) * 0.15
                        if best is None or score < best[0]:
                            best = (score, c)
            if best:
                picks.append(best[1])
        return picks

    beside = ring(8.5, 13.5, GOLD_BESIDE, [10.5], 45)
    beside += spread([c for c in grid if 8.5 <= region.from_den(*c) <= 15 and c not in beside], GOLD_BESIDE - len(beside), beside, 6)
    green = ring(30, 47, WANT["green"], [34, 44])
    green += spread([c for c in in_sight if 28 <= region.from_den(*c) <= 49 and c not in green], WANT["green"] - len(green), green + beside, 11)
    green += spread([c for c in grid if 28 <= region.from_den(*c) <= 49 and c not in green], WANT["green"] - len(green), green + beside, 11)
    # the far end: the last fifth of the territory, and well beyond the bed
    far_line = max(region.den_out + 45, region.depth * 0.8)
    far_zone = [c for c in grid if region.from_line(*c) >= far_line]
    far = spread(far_zone, WANT["gold"] - GOLD_BESIDE, [], 26, first=lambda pool: max(pool, key=lambda c: region.from_line(*c) - abs(c[0]) * 0.2))
    beyond = [c for c in grid if region.from_den(*c) >= 54 and region.from_line(*c) >= region.den_out + 6]
    red = spread(beyond, WANT["red"], far + green, 17)
    if len(red) < WANT["red"]:
        red += spread([c for c in beyond if c not in red], WANT["red"] - len(red), far + green + red, 10)
    return {"green": green, "red": red, "gold": beside + far}


def move_bad(region: Region, gifts, bad, min_home: float):
    """New places for the measured bad ones. `gifts` is [(x, z, tier)], `bad` is [(x, z, kind)]."""
    step = 3.0
    grid = []
    z = -step
    while z > -region.depth:
        half = region.half_width(z)
        x = -math.floor(half / step) * step
        while x <= half:
            if region.clear(x, z) and region.from_line(x, z) >= min_home + 2:
                grid.append((x, z))
            x += step
        z -= step
    far_line = max(region.den_out + 45, region.depth * 0.8)
    gifts = list(gifts)
    moved = []
    for bx, bz, kind in bad:
        at = next((i for i, g in enumerate(gifts) if math.hypot(g[0] - bx, g[1] - bz) < 1.0), None)
        if at is None:
            continue
        tier = gifts[at][2]
        others = [g for i, g in enumerate(gifts) if i != at]
        beside = tier == "gold" and region.from_den(bx, bz) <= 18
        if beside:
            continue

        def middle(c):
            return abs(region.uv(*c)[0])

        if tier == "green":
            zone = [c for c in grid if 28 <= region.from_den(*c) <= 49]
            apart = 11
        elif tier == "red":
            zone = [c for c in grid if region.from_den(*c) >= 54 and region.from_line(*c) >= region.den_out + 6]
            apart = 14
        else:
            zone = [c for c in grid if region.from_line(*c) >= far_line] or [c for c in grid if region.from_line(*c) >= region.depth * 0.7]
            if kind != "trivial":
                # treasure nobody can bring home is no treasure: it comes in from the far end, but stays well beyond the bed
                zone = [c for c in grid if region.from_line(*c) >= max(region.den_out + 45, region.depth * 0.6)]
            apart = 20
        if kind == "trivial":
            # where she can see it from her bed, and as near her as its kind allows
            seen = [c for c in zone if region.sees_bed(*c)]
            zone = seen or zone
            score = lambda c: region.from_den(*c)  # noqa: E731
        else:
            # away from the side walls and the far corners, and no deeper than its kind needs
            inner = [c for c in zone if middle(c) <= 0.7]
            zone = inner or zone
            if tier == "green":
                seen = [c for c in zone if region.sees_bed(*c) and region.from_line(*c) <= region.den_out]
                zone = seen or zone
            score = lambda c: region.from_line(*c) + abs(c[0]) * 0.5  # noqa: E731
        best = None
        while best is None and apart >= 8:
            free = [c for c in zone if all(math.hypot(c[0] - o[0], c[1] - o[1]) >= apart for o in others)]
            if free:
                best = min(free, key=score)
            apart -= 2
        if best is None:
            continue
        moved.append((at, gifts[at], best))
        gifts[at] = (best[0], best[1], tier)
    return gifts, moved


def measure(region: Region, gifts, min_home: float) -> str:
    left = sum(1 for x, z, _ in gifts if x < 0)
    count = {t: sum(1 for g in gifts if g[2] == t) for t in WANT}
    nearest = min(region.from_line(x, z) for x, z, _ in gifts)
    blocked = sum(1 for x, z, _ in gifts if not region.clear(x, z, 2.5))
    closest = min(math.hypot(a[0] - b[0], a[1] - b[1]) for i, a in enumerate(gifts) for b in gifts[:i])
    beside = sum(1 for x, z, t in gifts if t == "gold" and region.from_den(x, z) <= 18)
    far = sum(1 for x, z, t in gifts if t == "gold" and region.from_line(x, z) >= region.den_out + 40)
    green_near = min((region.from_den(x, z) for x, z, t in gifts if t == "green"), default=0)
    front = sum(1 for x, z, _ in gifts if region.from_den(x, z) > 50 and region.from_line(x, z) < region.den_out - 5)
    return (f"{len(gifts)} places ({count['green']} green, {count['red']} red, {count['gold']} gold: {beside} beside the bed, {far} far); "
            f"bed {region.den_out:.0f} studs out; nearest present {nearest:.0f} from the safe line (at least {min_home:.0f}); "
            f"nearest green {green_near:.0f} from the bed; {left} left / {len(gifts) - left} right; "
            f"{front} in front of the bed's ring; {blocked} too close to something solid; closest two {closest:.0f} apart")


def main() -> int:
    source = REGIONS.read_text(encoding="utf-8")
    config_text = CONFIG.read_text(encoding="utf-8")

    def number(name):
        return float(re.search(r"Config\." + name + r"\s*=\s*([\d.]+)", config_text).group(1))

    depths = dict(re.findall(r'theme = "(\w+)",\s*\n\s*depth = (\d+)', config_text))
    halves = {k: float(v) for k, v in re.findall(r"\t(\w+) = ([\d.]+),", source[source.index("Regions.WALL_HALF"):source.index("Regions.THEMES")])}
    config = {"VILLAGE_RADIUS": number("VILLAGE_RADIUS"), "REGION_BORDER": number("REGION_BORDER"), "HIDE_RADIUS": number("HIDE_RADIUS"),
              "LEVELS": len(depths), "WALL_HALF": halves}
    min_home = number("GIFT_MIN_HOME_STUDS")

    args = sys.argv[1:]
    avoid_log = None
    if "--avoid" in args:
        avoid_log = args[args.index("--avoid") + 1]
        del args[args.index("--avoid"):args.index("--avoid") + 2]
    write = [a for a in args if not a.startswith("--")] if "--write" in args else []
    moving = [a for a in args if not a.startswith("--")] if "--move" in args else []
    bad: dict[str, list] = {}
    if avoid_log:
        # PLACEMENT-AVOID <theme> <u> <v> lines from the measuring run: remembered in the theme's `avoid` list
        found: dict[str, list[str]] = {}
        for line in Path(avoid_log).read_text(encoding="utf-8", errors="replace").splitlines():
            m = re.search(r"PLACEMENT-AVOID (\w+) (-?[\d.]+) (-?[\d.]+)(?: (\w+))?", line)
            if m:
                found.setdefault(m.group(1), []).append(f"{{ {float(m.group(2)):.3f}, {float(m.group(3)):.3f} }}")
                bad.setdefault(m.group(1), []).append((float(m.group(2)), float(m.group(3)), m.group(4) or "impossible"))
        for name, places in found.items():
            if name not in write and name not in moving:
                continue
            start, end = theme_span(source, name)
            block = source[start:end]
            m = re.search(r"\t\tavoid = \{(.*?)\},\n", block, re.S)
            if m:
                old = [x.strip() for x in re.findall(r"\{[^{}]*\}", m.group(1))]
                block = block[:m.start()] + block[m.end():]
            else:
                old = []
            merged = old + [x for x in places if x not in old]
            text = "\t\tavoid = { " + ", ".join(merged) + " },\n"
            at = block.index("\t\tgifts = {")
            block = block[:at] + text + block[at:]
            source = source[:start] + block + source[end:]
            print(f"{name}: {len(places)} measured place(s) to keep clear of ({len(merged)} in all)")
    for name, depth in depths.items():
        start, end = theme_span(source, name)
        theme, _ = parse_value(strip_comments(source[start:end]), 0)
        region = Region(theme, float(depth), config)
        if name in write:
            plan = lay_out(region, min_home)
            lines = ["\t\tgifts = {", "\t\t\t-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)"]
            notes = {"green": "green: a ring round the sleeping reindeer", "red": "red: beyond the bed, out to the far end", "gold": "gold: right beside the bed, and the treasure at the far end"}
            gifts = []
            for tier in ("green", "red", "gold"):
                lines.append("\t\t\t-- " + notes[tier])
                for x, z in plan[tier]:
                    u, v = region.uv(x, z)
                    lines.append(f'\t\t\t{{ {u:.3f}, {v:.3f}, "{tier}" }},'.replace("0.000", "0").replace("-0,", "0,"))
                    gifts.append((x, z, tier))
            lines.append("\t\t},")
            block = source[start:end]
            m = re.search(r"\t\tgifts = \{.*?\n\t\t\},", block, re.S)
            source = source[:start] + block[:m.start()] + "\n".join(lines) + block[m.end():] + source[end:]
            print(f"{name}: WROTE  " + measure(region, gifts, min_home))
        elif name in moving:
            gifts = [(*region.at(g[0], g[1]), g[2]) for g in theme["gifts"]]
            wanted = [(*region.at(u, v), kind) for u, v, kind in bad.get(name, [])]
            gifts, moved = move_bad(region, gifts, wanted, min_home)
            block = source[start:end]
            m = re.search(r"\t\tgifts = \{.*?\n\t\t\},", block, re.S)
            lines = block[m.start():m.end()].split("\n")
            for at, old, new in moved:
                # the line of the present that moves: found by its numbers
                for n, line in enumerate(lines):
                    g = re.match(r'\s*\{\s*(-?[\d.]+),\s*(-?[\d.]+),\s*"(\w+)"\s*\},', line)
                    if g:
                        gx, gz = region.at(float(g.group(1)), float(g.group(2)))
                        if math.hypot(gx - old[0], gz - old[1]) < 0.6 and g.group(3) == old[2]:
                            u, v = region.uv(*new)
                            lines[n] = f'\t\t\t{{ {u:.3f}, {v:.3f}, "{old[2]}" }},'.replace("0.000", "0").replace("-0,", "0,")
                            ou, ov = region.uv(old[0], old[1])
                            print(f"{name}: {old[2]} present {at + 1} moves from {ou:.3f}, {ov:.3f} to {u:.3f}, {v:.3f} "
                                  f"({region.from_line(*new):.0f} from the safe line, {region.from_den(*new):.0f} from the bed)")
                            break
                    else:
                        continue
                else:
                    raise SystemExit(f"{name}: could not find the line of present {at + 1}")
            source = source[:start] + block[:m.start()] + "\n".join(lines) + block[m.end():] + source[end:]
            print(f"{name}: MOVED {len(moved)} of {len(wanted)}  " + measure(region, gifts, min_home))
        else:
            gifts = [(*region.at(g[0], g[1]), g[2]) for g in theme["gifts"]]
            print(f"{name}: " + measure(region, gifts, min_home))
    if write or moving:
        REGIONS.write_text(source, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
