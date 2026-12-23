#!/usr/bin/env python3
"""Run Reindeer Run's automated tests inside a locally installed Roblox Studio.

    python tools/studio_test.py unit    # pure rule tests in Studio's Luau VM
    python tools/studio_test.py play    # real play session: 1 server + 2 clients
    python tools/studio_test.py levels  # balance probe: one bot plays every level
    python tools/studio_test.py balance # tuning table: pretend players with different bags of toys
    python tools/studio_test.py slice   # the whole experience once through: headquarters, a present, its toy, the next reindeer
    python tools/studio_test.py rivals1 # one person and five AI racers: a whole race and the rematch
    python tools/studio_test.py rivals3 # three people, with AI racers making way and filling in
    python tools/studio_test.py rivals6 # six people: no AI racers until somebody leaves
    python tools/studio_test.py soakai  # races in a row with two people and four AI racers
    python tools/studio_test.py crowd6  # a full server: 1 server + 6 clients
    python tools/studio_test.py soak6   # twelve races in a row with 6 clients
    python tools/studio_test.py all     # the regression suites
    python tools/studio_test.py rc      # release candidate: `all`, then rivals6, crowd6 and soak6
    python tools/studio_test.py unit --only "sledge run"   # a quick partial run of the rule tests
    python tools/studio_test.py map     # every region as a map of letters, with plan mistakes listed
    python tools/studio_test.py levels --shots   # also save pictures of the test windows to build/shots/

How it works: the place is rebuilt with tools/build_place.py, then Studio is
started with its documented command line
(`--task RunScript --localPlaceFile ... --runScriptFile ... --quitAfterExecution`)
which runs one of the scripts in tools/studio/ and exits. A separate Studio
window opens for a short while; any Studio window you already have open is
left alone. Windows only. Studio must be installed and signed in.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / "build"


def find_studio() -> Path:
    override = os.environ.get("ROBLOX_STUDIO_EXE")
    if override:
        return Path(override)
    versions = Path(os.environ.get("LOCALAPPDATA", "")) / "Roblox" / "Versions"
    candidates = sorted(versions.glob("*/RobloxStudioBeta.exe"), key=lambda p: p.stat().st_mtime, reverse=True)
    if not candidates:
        raise SystemExit("Roblox Studio was not found. Install it or set ROBLOX_STUDIO_EXE.")
    return candidates[0]


TEST_PLACE = BUILD / "ReindeerRun-test.rbxlx"   # the game plus the test code
PLAY_PLACE = BUILD / "ReindeerRun.rbxlx"        # the file that is played and published


def run(name: str, script: Path, timeout: int, shots: bool = False, place: Path = TEST_PLACE) -> bool:
    out = BUILD / f"studio-{name}.log"
    if out.exists():
        out.unlink()
    command = [
        str(find_studio()),
        "--task", "RunScript",
        "--localPlaceFile", str(place),
        "--runScriptFile", str(script),
        "--outputFile", str(out),
        "--quitAfterExecution",
    ]
    print(f"[{name}] starting Studio (timeout {timeout}s) ...", flush=True)
    started = time.time()
    shooter = None
    if shots:
        from window_shots import Shooter
        # the photo session wants large, frequent pictures; test runs want small, occasional ones
        shooter = (Shooter(BUILD / "shots", name, every=1.0, big=(2240, 1360)) if name.startswith("photo")
                   else Shooter(BUILD / "shots", name)).start()
    process = subprocess.Popen(command)
    try:
        process.wait(timeout=timeout)
    except subprocess.TimeoutExpired:
        process.kill()  # only the Studio process this script started
        print(f"[{name}] TIMED OUT after {timeout}s; Studio process stopped.")
    print(f"[{name}] Studio exited after {time.time() - started:.0f}s")
    if shooter:
        print(f"[{name}] saved {shooter.stop()} pictures in {BUILD / 'shots'}")
    if not out.exists():
        print(f"[{name}] no output file was produced: {out}")
        return False

    result = None
    for line in out.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("RR_LINE "):
            print("  " + line[len("RR_LINE "):])
        elif line.startswith("RR_RESULT "):
            try:
                result = json.loads(line[len("RR_RESULT "):])
            except json.JSONDecodeError:
                print("  could not parse: " + line)
    if result is None:
        print(f"[{name}] no result line found. Raw output is in {out}")
        return False
    print(f"[{name}] passed {result.get('passed')}  failed {result.get('failed')}")
    return result.get("failed") == 0 and (result.get("passed") or 0) > 0


SIMULATOR_KEY = r"Software\Roblox\RobloxStudio\emulationDevices"
SIMULATOR_VALUE = "preferredDeviceId"
# Device ids of Studio's Device Simulator (Studio 0.751). --device accepts any of them.
DEVICES = [
    "samsung_galaxy_a06", "samsung_galaxy_a16", "samsung_galaxy_s22_ultra", "samsung_galaxy_s25_ultra",
    "iphone_7", "iphone_6_Plus", "iphone_XR", "iphone_11", "iphone_13", "iphone_13_pro_max", "iphone_14",
    "iphone_16", "iphone_16_pro_max", "iphone_17_pro",
    "samsung_galaxy_tab_a8", "samsung_galaxy_tab_a9", "samsung_galaxy_tab_S11",
    "ipad_6th_generation", "ipad_9th_generation", "ipad_10th_generation", "ipad_a16",
    "ipad_air_5th_generation", "ipad_pro_M4_11in", "ipad_pro_M5_13in",
]


class SimulatedDevice:
    """Run the test clients inside Studio's Device Simulator.

    Studio remembers the simulator's device in one registry value, and the
    client windows of a test session start in that device, with its screen
    size, notch and touch controls. This sets the value for the run and puts
    it back exactly as it was afterwards (removing it if it was not there).
    """

    def __init__(self, device: str | None):
        self.device = device
        self.before: str | None = None
        self.had_key = False

    def __enter__(self):
        if not self.device:
            return self
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, SIMULATOR_KEY) as key:
                self.had_key = True
                try:
                    self.before = winreg.QueryValueEx(key, SIMULATOR_VALUE)[0]
                except FileNotFoundError:
                    self.before = None
        except FileNotFoundError:
            self.had_key = False
        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, SIMULATOR_KEY) as key:
            winreg.SetValueEx(key, SIMULATOR_VALUE, 0, winreg.REG_SZ, self.device)
        return self

    def __exit__(self, *_):
        if not self.device:
            return False
        import winreg
        if self.before is not None:
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, SIMULATOR_KEY) as key:
                winreg.SetValueEx(key, SIMULATOR_VALUE, 0, winreg.REG_SZ, self.before)
        else:
            try:
                with winreg.OpenKey(winreg.HKEY_CURRENT_USER, SIMULATOR_KEY, 0, winreg.KEY_SET_VALUE) as key:
                    winreg.DeleteValue(key, SIMULATOR_VALUE)
            except FileNotFoundError:
                pass
            if not self.had_key:
                try:
                    winreg.DeleteKey(winreg.HKEY_CURRENT_USER, SIMULATOR_KEY)
                except OSError:
                    pass
        return False


# name -> (script in tools/studio/, default timeout in seconds, place file)
SUITES = {
    "unit": ("unit.luau", 3600, TEST_PLACE),
    "play": ("play.luau", 1700, TEST_PLACE),
    "levels": ("levels.luau", 1700, TEST_PLACE),
    "release": ("release.luau", 360, PLAY_PLACE),
    "hud": ("hud.luau", 640, TEST_PLACE),
    "crowd4": ("crowd4.luau", 1440, TEST_PLACE),
    "crowd3": ("crowd3.luau", 1440, TEST_PLACE),
    "soak": ("soak.luau", 960, TEST_PLACE),
    "balance": ("balance.luau", 2700, TEST_PLACE),
    "crowd6": ("crowd6.luau", 1680, TEST_PLACE),
    "soak6": ("soak6.luau", 1900, TEST_PLACE),
    # the AI racers in real sessions: one person and five of them (a whole race), three people
    # with AI racers making way and filling in, six people and none, and repeated races with both
    # one person's first few minutes, step by step: headquarters, READY, a present, OPEN, the first magic toy
    "slice": ("slice.luau", 900, TEST_PLACE),
    "powers": ("powers.luau", 900, TEST_PLACE),
    # the owner's Studio-only review tools (jump to any level, every magic toy): do they work,
    # and are they on only where they should be
    "review": ("review.luau", 900, TEST_PLACE),
    "boss": ("boss.luau", 900, TEST_PLACE),
    "rivals1": ("rivals1.luau", 2500, TEST_PLACE),
    "rivals3": ("rivals3.luau", 1900, TEST_PLACE),
    "rivals6": ("rivals6.luau", 1300, TEST_PLACE),
    "soakai": ("soakai.luau", 960, TEST_PLACE),
    # not a test: stages scenes for the pictures on the game's page (use with --shots --plain-avatars)
    "photo": ("photo.luau", 900, TEST_PLACE),
    # not a test: prints every region as a map made of letters, and the first difficulty table
    "map": ("map.luau", 1500, TEST_PLACE),
}
# `all` = the regression suites. `map` measures every place a present can be
# (no trivial pickups, no impossible green ones) and `slice` walks one person
# through their first minutes, from headquarters to the second reindeer. The
# older sessions (play, crowd, soak) run with the AI racers switched off: they
# are the game with people only. slice, hud, the rivals suites and soakai run
# with them on. Not in `all`: the solo balance
# probe (`levels`), the tuning table (`balance`), and the release-candidate runs
# with a full server of six (`rivals6`, `crowd6`, and `soak6`: twelve races in a
# row) - `rc` runs `all` plus those three.
ALL = ["unit", "map", "release", "slice", "powers", "boss", "play", "hud", "rivals1", "rivals3", "crowd4", "crowd3", "soak", "soakai"]
RC = ALL + ["rivals6", "crowd6", "soak6"]


def main() -> int:
    # (the game's words have pictures in them that a Windows console cannot always print)
    try:
        sys.stdout.reconfigure(errors="replace")
    except (AttributeError, ValueError):
        pass
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("suite", choices=list(SUITES) + ["all", "rc"])
    parser.add_argument("--timeout", type=int, default=0, help="seconds (default depends on the suite)")
    parser.add_argument("--no-build", action="store_true")
    parser.add_argument("--shots", action="store_true", help="save pictures of the test windows to build/shots/")
    parser.add_argument("--plain-avatars", action="store_true", help="dress the test players as plain coloured figures instead of the avatar "
                        "of the account signed in to Studio (use with --shots for pictures that will be shared)")
    parser.add_argument("--tight-streaming", action="store_true", help="build the test place so that each player's device holds only what is "
                        "very close to them: checks that the game does not depend on far-away things being loaded")
    parser.add_argument("--device", default="", help="run the test clients inside Studio's Device Simulator as these devices "
                        "(comma separated, e.g. iphone_7,ipad_air_5th_generation). Known ids: " + ", ".join(DEVICES))
    parser.add_argument("--only", default="", help="unit suite: run only the tests whose name contains this text, and no reports "
                        "(a quick partial run while working - never a substitute for the whole suite)")
    parser.add_argument("--reports", default="", choices=["", "all", "balance", "rivals", "placement", "none"], help="unit suite: which of the tuning "
                        "tables to print (default: all, or none with --only)")
    parser.add_argument("--levels", default="", help="unit suite with --reports placement: measure these levels only (e.g. 6,7)")
    args = parser.parse_args()
    devices = [d.strip() for d in args.device.split(",") if d.strip()]

    with OneAtATime():
        return run_suites(args, devices)


class OneAtATime:
    """One suite at a time on this PC, and no build while one is running (the
    suites read the files in build/). A second run waits here for the first.
    The lock is for the whole PC, not for one checkout: a second copy of the
    repository (a git worktree) waits its turn for Studio like any other run."""

    LOCK = Path(tempfile.gettempdir()) / "reindeer-run-suite.lock"

    @staticmethod
    def alive(pid: int) -> bool:
        if os.name != "nt":
            try:
                os.kill(pid, 0)
            except OSError:
                return False
            return True
        out = subprocess.run(["tasklist", "/FI", f"PID eq {pid}", "/NH"], capture_output=True, text=True).stdout
        return str(pid) in out

    def __enter__(self):
        BUILD.mkdir(exist_ok=True)
        told = False
        while True:
            try:
                handle = os.open(self.LOCK, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
                os.write(handle, str(os.getpid()).encode())
                os.close(handle)
                return self
            except FileExistsError:
                try:
                    owner = int(self.LOCK.read_text().strip() or "0")
                except (OSError, ValueError):
                    owner = 0
                if owner and not self.alive(owner):
                    self.LOCK.unlink(missing_ok=True)
                    continue
                if not told:
                    print(f"another suite is running (process {owner}); waiting for it ...", flush=True)
                    told = True
                time.sleep(10)

    def __exit__(self, *_):
        self.LOCK.unlink(missing_ok=True)


def run_suites(args, devices) -> int:
    if not args.no_build:
        subprocess.check_call([sys.executable, str(ROOT / "tools" / "build_place.py")])
        subprocess.check_call([sys.executable, str(ROOT / "tools" / "build_place.py"), "--with-tests"]
                              + (["--tight-streaming"] if args.tight_streaming else []))

    ok = True
    results = []
    for name in (ALL if args.suite == "all" else RC if args.suite == "rc" else [args.suite]):
        script_name, timeout, place = SUITES[name]
        script = ROOT / "tools" / "studio" / script_name
        for device in (devices or [None]):
            label = name if not device else f"{name}-{device}"
            text = script.read_text(encoding="utf-8")
            if device and name == "hud":
                # on a simulated device the device itself is the screen under test
                extra = ", stateSeconds = 6" if args.shots else ""
                text = text.replace("realOnly = false", "realOnly = true" + extra)
            if name == "unit" and args.levels:
                text = text.replace("local LEVELS = nil", "local LEVELS = { %s }" % ", ".join(str(int(x)) for x in args.levels.split(",")), 1)
            if name == "unit" and (args.only or args.reports):
                if args.only:
                    text = text.replace("local ONLY = nil", "local ONLY = " + json.dumps(args.only), 1)
                text = text.replace('local REPORTS = "all"', 'local REPORTS = "%s"' % (args.reports or ("none" if args.only else "all")), 1)
            if args.plain_avatars:
                text = text.replace("reindeerRunTest = true,", "reindeerRunTest = true,\n\tplainAvatars = true,", 1)
            if args.tight_streaming:
                # the session is told, because a device then holds only what is near its player
                text = text.replace("reindeerRunTest = true,", "reindeerRunTest = true,\n\ttightStreaming = true,", 1)
            use = script
            if text != script.read_text(encoding="utf-8"):
                use = BUILD / ("run-" + script_name)
                use.write_text(text, encoding="utf-8")
            with SimulatedDevice(device):
                good = run(label, use, args.timeout or timeout, args.shots, place)
            results.append(f"{label}: {'PASS' if good else 'FAIL'}")
            ok = good and ok
    print("RESULT: " + ("PASS" if ok else "FAIL") + "   (" + ", ".join(results) + ")")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
