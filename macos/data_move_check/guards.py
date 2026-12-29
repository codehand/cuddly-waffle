#!/usr/bin/env python3
"""Takes each guard out of DataMove.swift, one at a time, and shows that the
named case of main.swift then goes wrong. Changes nothing in the project.

    python3 -I guards.py
"""
import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

here = Path(__file__).resolve().parent
runner = here.parent / "Runner"
source = (runner / "DataMove.swift").read_text()

# What the guard is for, its code, what stands there without it, and the case.
GUARDS = [
    ("two copies of the app take turns",
     "while flock(folder, LOCK_EX | LOCK_NB) != 0 {", "while false {", "opened at once"),
    ("the turn comes before the mark is read",
     "while flock(folder, LOCK_EX | LOCK_NB) != 0 {", "while false {", "one fails while the other waits"),
    ("waiting for the other one ends",
     "timeIntervalSinceNow > patienceForOther {", "timeIntervalSinceNow > patienceForOther + 5 {", "the other one gives up"),
    ("somebody new needs no Application Support",
     "guard folder >= 0 else { return nil }", "guard folder >= 0 else { throw Failure.busy }", "without an Application Support"),
    ("macOS is not asked for old preferences that are damaged",
     "isOldReadable ? self.values(of: oldID) : [:]", "self.values(of: oldID)", "leaves the bad preferences"),
    ("without a readable language, that of the Mac",
     "guard isOldReadable else { return unknown }", "", "the language when"),
    ("nothing is moved twice",
     "if values(of: newID)[Self.markKey] != nil {", "if false {", "an ordinary move"),
    ("own preferences are not overwritten",
     '$0.hasPrefix("flutter.") }) {\n      return true', '$0.hasPrefix("flutter.") }) {\n      return false',
     "own records without a mark: preferences"),
    ("an own folder is not overwritten",
     "return try hasContent(newFolder)", "return false", "own records without a mark: a file"),
    ("a folder that broke off is not taken for an own one",
     "if !brokeOff, try hasOwnRecords()", "if try hasOwnRecords()", "broken off after renamed"),
    ("what broke off is replaced",
     "if try Self.kind(copy) != nil { try files.removeItem(atPath: copy) }", "", "broken off after copied"),
    ("a folder of a broken off move is replaced",
     "guard rename(copy, newFolder) == 0", "guard rename(copy, newFolder + \"x\") == 0", "broken off after renamed"),
    ("values that the old app deleted since are taken away",
     '($0.hasPrefix("flutter.") || $0 == Self.markKey', "($0 == Self.markKey", "with half of the new"),
    ("somebody new is marked",
     "set([:], .nothing)", "", "somebody who never had"),
    ("nothing is written while the old app is open",
     "if !quitOldApp() {", "if !quitOldApp(), false {", "the old app does not quit"),
    ("the copy is compared",
     "try compare(oldFolder, copy)", "", "a copy that is not equal"),
    ("a failure is undone: folder",
     "try files.removeItem(atPath: newFolder)\n      }\n      try files", "}\n      try files", "preferences that do not reach"),
    ("a failure is undone: preferences",
     "set([:], nil)", "", "preferences that do not reach"),
    ("a failure is undone: half a copy",
     "undo()\n        throw error", "throw error", "a full disk"),
    ("a damaged file is not taken for an empty one",
     "guard let file = Self.dictionary(at: oldPreferences) else {\n          throw Failure.cannotRead(oldPreferences)\n        }",
     "let file = Self.dictionary(at: oldPreferences) ?? [:]", "old preferences that are damaged"),
    ("the same for one that may not be read",
     "guard let file = Self.dictionary(at: oldPreferences) else {\n          throw Failure.cannotRead(oldPreferences)\n        }",
     "let file = Self.dictionary(at: oldPreferences) ?? [:]", "may not be read"),
    ("what macOS does not give is noticed",
     "if !values.isEmpty || !isInFile {", "if true {", "that macOS does not give"),
    ("the preferences are really on the disk",
     "try waitForDisk(old)", "", "preferences that do not reach"),
    ("and the mark",
     "file[Self.markKey] != nil,", "", "only the mark"),
    ("and they are the right ones",
     "Self.equal(file.filter { values[$0.key] != nil }, values)", "true", "a value that is not equal"),
    ("the old app did not store in between",
     "guard Self.equal(try readOldPreferences(), old) else {", "guard true else {", "something in the middle"),
    ("links are followed",
     "if stat(path, &info) == 0 {", "if lstat(path, &info) == 0 {", "links in the old folder"),
    ("the old folder may be a link",
     "if stat(path, &info) == 0 {", "if lstat(path, &info) == 0 {", "is itself a link"),
    ("a link in a circle ends",
     "if inside.contains(folder) {", "if false {", "a link to the folder around it"),
    ("a file of the Finder is no record",
     '$0 != ".DS_Store"', "$0 != nil", "nothing of the app in it"),
    ("a pipe is left out",
     "case .other: break", "case .other: throw Failure.cannotRead(old)", "a pipe in the old folder"),
    ("a full disk is told apart",
     "throw errno == ENOSPC || errno == EDQUOT", "throw false", "a full disk"),
    ("a file that cannot be read stops the move",
     "guard source >= 0 else { throw Self.reading(from) }", "guard source >= 0 else { return }", "a file that cannot be read"),
    ("and a folder",
     "      throw Failure.cannotRead(folder)\n    }\n  }", "      return []\n    }\n  }", "a folder that cannot be read"),
]


def without(guard):
    what, code, instead, case = guard
    if source.count(code) != 1:
        return False, f"{what}: its code is there {source.count(code)} times, not once"
    with tempfile.TemporaryDirectory() as folder:
        for name in ("DataMoveAtStart.swift", "MenuBarPanelView.swift"):
            shutil.copy(runner / name, folder)
        Path(folder, "DataMove.swift").write_text(source.replace(code, instead))
        try:
            run = subprocess.run(
                [here / "check.sh", folder], env={**os.environ, "CHECK_ONLY": case},
                capture_output=True, text=True, timeout=120)
        except subprocess.TimeoutExpired:
            return True, f"{what}: noticed, it never ends"
    wrong = [line.strip() for line in run.stdout.splitlines() if "WRONG:" in line]
    if wrong:
        return True, f"{what}: noticed, {len(wrong)} wrong in \"{case}\""
    return False, f"{what}: NOT NOTICED {run.stderr.strip()[-600:]}"


with ThreadPoolExecutor(2) as pool:
    results = list(pool.map(without, GUARDS))
for right, line in results:
    print(line)
sys.exit(0 if all(right for right, _ in results) else 1)
