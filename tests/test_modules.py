#!/usr/bin/env python3
"""Tests for the separation of optional modules from the rest of the shell."""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MODULES = ROOT / "modules"
# The only files that may name what is in a module's folder.
LOADERS = [MODULES / "ShellModules.qml", MODULES / "ModuleList.js", ROOT / "lock.qml"]
SKIPPED = {"tests", "native", "browser"}


def entries(key):
    return re.findall(rf'{key}: "([\w.]+)"', (MODULES / "ModuleList.js").read_text(encoding="utf-8"))


def names():
    return entries("name")


def sources():
    for path in sorted([*ROOT.rglob("*.qml"), *ROOT.rglob("*.js")]):
        parts = path.relative_to(ROOT).parts
        if not SKIPPED.intersection(parts) and not any(part.startswith(".") for part in parts):
            yield path


class ModuleTest(unittest.TestCase):
    def test_every_folder_is_a_listed_module(self):
        folders = sorted(path.name for path in MODULES.iterdir() if path.is_dir())
        self.assertEqual(folders, sorted(names()))

    def test_modules_are_off_by_default(self):
        schema = json.loads((ROOT / "config/schema.json").read_text(encoding="utf-8"))["properties"]
        for settings in entries("settings"):
            table = schema
            for part in settings.split("."):
                table = table[part]["properties"]
            setting = table["enabled"]
            self.assertIs(setting["default"], False)
            self.assertTrue(setting["x-ui"]["page"])

    def test_nothing_outside_a_module_uses_its_types(self):
        for name in names():
            folder = MODULES / name
            files = [path for path in folder.rglob("*.*") if path.suffix in (".qml", ".js")]
            types = "|".join(sorted(path.stem for path in files if not SKIPPED.intersection(path.parts)))
            used = re.compile(rf"\b({types})\b|modules[./]{name}\b")
            for path in sources():
                if folder in path.parents or path in LOADERS:
                    continue
                found = used.search(path.read_text(encoding="utf-8"))
                self.assertIsNone(found, f"{path.relative_to(ROOT)} uses {found and found.group()}")


if __name__ == "__main__":
    unittest.main()
