#!/usr/bin/env python3
"""Build a Roblox place file (.rbxlx) from this repository with no extra tools.

    python tools/build_place.py               -> build/ReindeerRun.rbxlx
        The file to play and to publish. It contains NO automated-test code:
        every folder named "Tests" under src/ is left out.

    python tools/build_place.py --with-tests  -> build/ReindeerRun-test.rbxlx
        The same game plus the test code. Used by tools/studio_test.py only.
        Do not publish this file.

It reads default.project.json (the same file Rojo uses) and supports the small
subset of the Rojo project format this repository needs:

  * "$className" on a node
  * "$path" pointing at a directory of scripts
  * "$properties" containing booleans, whole numbers, strings or enums written
    as {"Enum": n}

File name rules (same as Rojo):
  Name.server.luau -> Script        Name.client.luau -> LocalScript
  Name.luau        -> ModuleScript  sub-directory    -> Folder
  init.luau / init.server.luau / init.client.luau turn the directory itself
  into that script.

If Rojo is installed, `rojo build` should produce a place equivalent to the
--with-tests build (Rojo does not leave the Tests folders out); this script
exists so that the game can be opened in Studio on a machine with nothing but
Python, and so that the published file is free of test code.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent.parent
SCRIPT_SUFFIXES = (
    (".server.luau", "Script"),
    (".server.lua", "Script"),
    (".client.luau", "LocalScript"),
    (".client.lua", "LocalScript"),
    (".luau", "ModuleScript"),
    (".lua", "ModuleScript"),
)


TEST_FOLDER = "Tests"  # folders with this name hold automated-test code only


class Builder:
    def __init__(self, with_tests: bool = False) -> None:
        self.next_ref = 0
        self.script_count = 0
        self.with_tests = with_tests
        self.left_out: list[str] = []

    def ref(self) -> str:
        self.next_ref += 1
        return f"RBX{self.next_ref:08X}"

    @staticmethod
    def cdata(text: str) -> str:
        return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"

    def item(self, class_name: str, name: str, props: list[str], children: list[str]) -> str:
        lines = [f'<Item class="{escape(class_name)}" referent="{self.ref()}">', "<Properties>"]
        lines.append(f'<string name="Name">{escape(name)}</string>')
        lines.extend(props)
        lines.append("</Properties>")
        lines.extend(children)
        lines.append("</Item>")
        return "\n".join(lines)

    def script(self, class_name: str, name: str, path: Path, children: list[str]) -> str:
        source = path.read_text(encoding="utf-8")
        self.script_count += 1
        props = [f'<ProtectedString name="Source">{self.cdata(source)}</ProtectedString>']
        return self.item(class_name, name, props, children)

    @staticmethod
    def classify(path: Path):
        for suffix, class_name in SCRIPT_SUFFIXES:
            if path.name.endswith(suffix):
                return path.name[: -len(suffix)], class_name
        return None

    def from_path(self, name: str, path: Path) -> str:
        if path.is_file():
            info = self.classify(path)
            if not info:
                raise SystemExit(f"Unsupported file type: {path}")
            return self.script(info[1], name, path, [])
        if not path.is_dir():
            raise SystemExit(f"$path does not exist: {path}")

        init = None
        children: list[str] = []
        for child in sorted(path.iterdir(), key=lambda p: p.name.lower()):
            if child.is_dir():
                if child.name == TEST_FOLDER and not self.with_tests:
                    self.left_out.append(str(child.relative_to(ROOT)).replace("\\", "/"))
                    continue
                children.append(self.from_path(child.name, child))
                continue
            info = self.classify(child)
            if not info:
                continue  # ignore non-script files such as notes
            if info[0] == "init":
                init = (child, info[1])
            else:
                children.append(self.from_path(info[0], child))
        if init:
            return self.script(init[1], name, init[0], children)
        return self.item("Folder", name, [], children)

    def properties(self, props: dict) -> list[str]:
        out = []
        for key, value in props.items():
            if isinstance(value, bool):
                out.append(f'<bool name="{escape(key)}">{"true" if value else "false"}</bool>')
            elif isinstance(value, int):
                out.append(f'<int name="{escape(key)}">{value}</int>')
            elif isinstance(value, str):
                out.append(f'<string name="{escape(key)}">{escape(value)}</string>')
            elif isinstance(value, dict) and list(value) == ["Enum"] and isinstance(value["Enum"], int):
                # Rojo's explicit form for enum properties: { "Enum": <number> }
                out.append(f'<token name="{escape(key)}">{value["Enum"]}</token>')
            else:
                raise SystemExit(
                    f"Property {key}={value!r}: only booleans, whole numbers, strings and enums are supported by "
                    "tools/build_place.py. Use Rojo for anything more complex."
                )
        return out

    def node(self, name: str, node: dict, project_dir: Path) -> str:
        if "$path" in node:
            extra = [k for k in node if not k.startswith("$")]
            if extra:
                raise SystemExit(f"{name}: child nodes next to $path are not supported")
            return self.from_path(name, (project_dir / node["$path"]).resolve())
        class_name = node.get("$className", "Folder")
        props = self.properties(node.get("$properties", {}))
        children = [self.node(k, v, project_dir) for k, v in node.items() if not k.startswith("$")]
        return self.item(class_name, name, props, children)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--project", default=str(ROOT / "default.project.json"))
    parser.add_argument("--with-tests", action="store_true", help="include the automated-test code (never publish this build)")
    parser.add_argument("--output", "-o", default=None)
    parser.add_argument("--tight-streaming", action="store_true", help="test builds only: let each player's device hold only what is "
                        "very close to them (and drop the rest at once), to check that nothing in the game depends on far-away things being loaded")
    args = parser.parse_args()
    if args.tight_streaming and not args.with_tests:
        raise SystemExit("--tight-streaming is for test builds (--with-tests) only.")
    if args.output is None:
        args.output = str(ROOT / "build" / ("ReindeerRun-test.rbxlx" if args.with_tests else "ReindeerRun.rbxlx"))

    project_path = Path(args.project).resolve()
    project = json.loads(project_path.read_text(encoding="utf-8"))
    tree = project["tree"]
    if tree.get("$className") != "DataModel":
        raise SystemExit("The project tree must start with $className DataModel")

    if args.tight_streaming:
        tree["Workspace"]["$properties"].update({"StreamingMinRadius": 64, "StreamingTargetRadius": 110, "StreamOutBehavior": {"Enum": 2}})
    builder = Builder(with_tests=args.with_tests)
    services = [builder.node(k, v, project_path.parent) for k, v in tree.items() if not k.startswith("$")]
    xml = '<roblox version="4">\n' + "\n".join(services) + "\n</roblox>\n"

    output = Path(args.output).resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(xml, encoding="utf-8", newline="\n")
    kind = "TEST build (do not publish)" if args.with_tests else "play/publish build, no test code"
    print(f"Built {output} ({builder.script_count} scripts, {len(xml) // 1024} KiB) - {kind}")
    if builder.left_out:
        print("  left out: " + ", ".join(builder.left_out))
    if not args.with_tests:
        for word in ("TestRemote", "StudioTestService", "reindeerRunTest", "OnServerInvoke"):
            if word in xml:
                raise SystemExit(f"The play/publish build must not contain {word!r}, but it does. Move that code into a Tests folder.")
        # The game reads what players' own machines send in exactly one place:
        # the power buttons (Main.server.luau, "UsePower"). The only other
        # listener is the one line that throws away, unread, anything sent up
        # the server-to-client channel. Anything more needs a deliberate
        # decision, so the build stops.
        drain = "notifyEvent.OnServerEvent:Connect(function() end)"
        if xml.count("OnServerEvent") != 2 or "powerEvent.OnServerEvent" not in xml or drain not in xml:
            raise SystemExit(
                "The play/publish build must read exactly one message from players' machines "
                "(the power buttons) and discard everything else unread, but 'OnServerEvent' "
                f"appears {xml.count('OnServerEvent')} times (expected 2: the power buttons and the discard line)."
            )
    return 0


if __name__ == "__main__":
    sys.exit(main())
