#!/usr/bin/env python3
"""Takes each guard out of OneInstance.swift, one at a time, and shows that the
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
source = (runner / "OneInstance.swift").read_text()

# What the guard is for, its code, what stands there without it, and the case.
GUARDS = [
    ("only one runs", "while flock(lock, LOCK_EX | LOCK_NB) != 0 {", "while false {", "two at the same moment"),
    ("the lock stays until the process ends", "    held = lock\n", "    close(lock)\n", "opened later"),
    ("a program that it started does not keep the lock",
     "O_RDWR | O_CREAT | O_CLOEXEC", "O_RDWR | O_CREAT", "with a program of its own"),
    ("without a lock the app opens", "guard lock >= 0 else { return .noLock }",
     "guard lock >= 0 else { return .taken(nil) }", "no lock can be had"),
    ("a file that may only be read is locked too",
     "if lock < 0 { lock = open(file, O_RDONLY | O_CLOEXEC) }", "", "may only be read"),
    ("a shorter text leaves nothing of a longer one", "ftruncate(lock, off_t(data.count))", "", "damaged words"),
    ("what a dead one wrote is not taken for the running one",
     "from: data),\n      isThisApp(copy.pid)", "from: data)", "a file about a dead one"),
    ("another app with that number is left alone", "from: data),\n      isThisApp(copy.pid)",
     "from: data)", "that of another app"),
    ("also when it got the number meanwhile", "if !isThisApp(other.pid) { continue }", "", "the number is lost"),
    ("one that is not known yet is waited for", "wait(for: nil, 2)", "wait(for: nil, 0)", "not known yet"),
    ("it hears before it has the lock", "    listen()\n    // Who",
     "    defer { usleep(200_000); listen() }\n    // Who", "two at the same moment"),
    ("one that quits does not answer", "self.isAnswering, ", "", "while it is quitting"),
    ("only the one that is meant answers", "text.hasPrefix(mine)", "true", "not meant"),
    ("the later one waits for an answer", "guard answered == .met else { return answered }",
     "", "while it is quitting"),
    ("waiting ends", "if -start.timeIntervalSinceNow >= seconds {",
     "if -start.timeIntervalSinceNow >= seconds + 9 {", "the same version hangs"),
    ("waiting notices that the other one is gone",
     "guard case .taken(let now) = take() else { return .changed }",
     "guard case .taken(let now) = Turn.taken(running()) else { return .changed }", "while another one waits"),
    ("another version is not left in silence", "if other.isSameVersion(as: me) {", "if true {", "the open one stays"),
    ("the build counts as well", "version == other.version && build == other.build",
     "version == other.version", "which version is newer"),
    ("a focus session is not broken off", "if hasSession(other) {\n        _ =", "if false {\n        _ =",
     "in a focus session"),
    ("nor one that began meanwhile", "== .changed || hasSession(other) {", "== .changed {", "begins while the question"),
    ("a session from before does not count", ">= other.started", ">= 0", "a session from before"),
    ("a paused session counts", '["active", "paused"]', '["active"]', "in a focus session"),
    ("one that ended by itself leaves its place",
     "if bringForward(other) != .changed { return .quit }",
     "_ = bringForward(other); return .quit", "ends by itself"),
    ("trying again does not ask the first question again", "other.pid == leaving || ", "", "does not quit"),
]


def without(guard):
    what, code, instead, case = guard
    if source.count(code) != 1:
        return False, f"{what}: its code is there {source.count(code)} times, not once"
    with tempfile.TemporaryDirectory() as folder:
        for name in ("OneInstanceAtStart.swift", "DataMove.swift", "DataMoveAtStart.swift", "MenuBarPanelView.swift"):
            shutil.copy(runner / name, folder)
        Path(folder, "OneInstance.swift").write_text(source.replace(code, instead))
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
