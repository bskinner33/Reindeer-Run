#!/usr/bin/env python3
"""Run Reindeer Run's automated tests inside a locally installed Roblox Studio.

    python tools/studio_test.py unit    # pure rule tests in Studio's Luau VM
    python tools/studio_test.py play    # real play session: 1 server + 2 clients
    python tools/studio_test.py levels  # balance probe: one bot plays every level
    python tools/studio_test.py all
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


def run(name: str, script: Path, timeout: int, shots: bool = False) -> bool:
    place = BUILD / "ReindeerRun.rbxlx"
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
        shooter = Shooter(BUILD / "shots", name).start()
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


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("suite", choices=["unit", "play", "levels", "all"])
    parser.add_argument("--timeout", type=int, default=0, help="seconds (default: 180 unit, 600 play)")
    parser.add_argument("--no-build", action="store_true")
    parser.add_argument("--shots", action="store_true", help="save pictures of the test windows to build/shots/")
    args = parser.parse_args()

    if not args.no_build:
        subprocess.check_call([sys.executable, str(ROOT / "tools" / "build_place.py")])

    ok = True
    if args.suite in ("unit", "all"):
        ok = run("unit", ROOT / "tools" / "studio" / "unit.luau", args.timeout or 180, args.shots) and ok
    if args.suite in ("play", "all"):
        ok = run("play", ROOT / "tools" / "studio" / "play.luau", args.timeout or 600, args.shots) and ok
    if args.suite == "levels":
        ok = run("levels", ROOT / "tools" / "studio" / "levels.luau", args.timeout or 600, args.shots) and ok
    print("RESULT: " + ("PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
