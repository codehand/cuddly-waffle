# A new bundle id, and the data of the old one

Date: 2026-12-29

## Context

Version 1.0.0 was published under the id of the template,
`com.example.brainrot`. macOS keeps the preferences, the folder in Application
Support and the permissions of an app under its id. The app is signed ad hoc,
so an update may cost the permissions anyway. Once it has a certificate it
keeps them, and a change of the id would then take them away from people who
otherwise never lose them. So the id changes now, to `io.github.codehand.brainrot`.

## Decision

- **The app copies the data itself**, at its first start, in Swift and before
  Flutter runs (`macos/Runner/DataMove.swift`). Dart takes an empty store for
  a new installation and writes into it at once.
- **Copied, never moved.** Whoever goes back to 1.0.0 finds everything as it
  was. The price is a copy that "delete all data" does not reach, so that
  dialog says where it is.
- **Whole or not at all.** Files go to a folder beside the new place first and
  are compared. The preferences come last, in one call together with a mark. A
  failure takes everything back, and the app does not start without the data:
  it would look as if all were gone.
- **Own records win.** Where the new id has records that no move put there,
  nothing is copied, and the app says so once.
- **One copy of the app moves at a time.** Somebody may open the one in
  Downloads and the one in Applications together. Without a lock the failure
  of one took back what the other had just finished. The lock is on Application
  Support itself: it leaves no file behind and ends with the process. The
  second one waits up to 90 seconds, without a window, and then says that the
  other is still copying. Since [only one copy runs](one-instance.md), this
  is for the rare case that the app got no lock for that.
- **What cannot be read stops the move**, and there is no button to go on
  without it: that would be a loss nobody notices. README says how to put the
  item aside.
- **Links are followed.** Copied as links, both versions would write into the
  same files.
- **The old app is asked to quit, and never killed.** It may be storing.
- **Debug and Profile have an id of their own**, with `.debug` at the end. They
  are sandboxed, and when an app gets its first container, macOS moves the
  preferences of its id there. With the same id, the first Debug build took
  the records away from the installed app. This was tried on macOS 15 and 26.
- **Debug and Profile do not copy.** From their container they cannot reach the
  data of an installed app. They start empty.

## Good to know

Checkouts from before the `.debug` still take the records away, and those from
before the new id do it to 1.0.0. README says how to bring them back. On such a
Mac, `defaults` with an id means the container. So `scripts/install.sh` and
README give it the file, which macOS answers with the values of the installed
app.

macOS writes a new preferences file at once, but a change to one up to ten
seconds later. The app waits until the copy is really in the file; that is
short as long as the preferences come in a single call. For a damaged file
macOS answers as if there were none, and takes it away, so the file is read
first, and macOS is not asked about one that is damaged. When its language
cannot be read, the dialogs follow the Mac.

`macos/data_move_check/check.sh` tries all of this on made-up data, also in CI.
`guards.py` beside it takes each guard out and shows that a case notices.
