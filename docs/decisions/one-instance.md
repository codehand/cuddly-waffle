# Only one copy of the app runs

Date: 2026-12-29

## Context

macOS does not open an app twice, but it does open two copies of it in
different places, such as Downloads and Applications. The app keeps its
records in memory and writes them whole, so each copy would overwrite what the
other had stored.

## Decision

- **A lock decides, not a question about running apps**
  (`macos/Runner/OneInstance.swift`). Of two opened at the same moment, each
  would see the other, and both would quit. The lock is on
  `~/Library/Application Support/<id>.lock` and is held until the process
  ends; macOS lets go of it then, also after a crash.
- **Without a lock the app opens.** That happens when the file cannot be made
  or its disk knows no locks. Two copies are rare, and an app that never opens
  is worse.
- **The same version: the open one comes to the front**, and the later one
  quits, but only after an answer. One that is just quitting does not answer.
  Then the later one waits for the lock and opens in its place.
- **Another version: the user chooses.** The later one is usually the one just
  downloaded. If it went away in silence, they would go on with the old one
  and not know. The other one is asked to quit and stores its records; it is
  never killed. In a focus session there is no choice, because quitting would
  break it off. Return is for the newer version.
- **Before the data move.** Only the copy that stays moves the data of 1.0.0.
  A later one asks for its window instead of waiting for the move. While
  the first is busy copying it cannot answer; after ten seconds the later one
  says so and offers to try again. The lock of the move stays, for when this
  one cannot be had. It is on another file and always comes second, so the
  two never wait for each other.
- **Debug and Profile take no part.** They have [an id of their
  own](bundle-id.md), and data of their own in a container.

## Good to know

1.0.0 knows no lock and has another id. Opened beside the new version, it runs
and records into its own old data. Nothing of the new version is overwritten,
and what 1.0.0 records then is not copied later.

The lock file has the process, version and place of the copy that runs, and no
records. Do not delete it while the app is open: the next copy would make a
new file and lock that one.

A copy that may only read the file cannot write its number there, and an old
one stays. macOS gives numbers out again, so a number counts only when that
process has our bundle ID.

Each account has its own Library, so the accounts of a Mac do not affect each
other.

`macos/one_instance_check/check.sh` tries this with real processes, also in
CI. `guards.py` beside it takes each guard out and shows that a case notices.
