# Count keyboard and mouse use with the system event counters

Date: 2026-12-23

## Context

The app should show, per app and day, how often each app came to the
front, how many keys were pressed and mouse clicks made, and how long the
keyboard and the mouse were in use. The app must never be able to read
which key was pressed. The existing tracker polls the front app every five
seconds through osascript, which is too coarse to attribute input to apps.

## Decision

Read `CGEventSource.counterForEventType(.hidSystemState, eventType:)` once
a second in a native sampler (macos/Runner/InputActivitySampler.swift), and
also at the moment the front app changes, so events go to the app that was
in front when they happened. The counters are running totals of events by
type and carry no content; when tried, they moved without Input Monitoring,
Accessibility or Screen Recording and without a prompt. Apple does not
document that, so "the counters never move" stays an accepted state: the
figures then show zero for today and the app otherwise works unchanged.

Dart (InputActivityService) takes the samples in batches after every
tracker poll, computes the differences — a total lower than the last one
only takes a new baseline, since the 32-bit counters can restart — and
credits them per app, day and five-minute block. A second with at least one
event counts as used time; pauses of up to three seconds between events of
the same kind in the same app count as continuous (one constant,
`maxBridgedPause`). Keyboard and mouse time overlap and are never added
together. Counting happens only while the tracker records an app: not while
locked, asleep, away or without permission. "Times opened" needs no new
recording: consecutive usage records of the same app are one turn.

Storage stays in shared_preferences, one key per day
(`input_activity_<date>`). A file per day in Application Support would make
each write smaller, but the preferences already hold the usage records and
are rewritten at every session end anyway; one storage keeps delete-all,
the 30-day clean-up, the preferences-export tool and the tests on a single
path. Days are written about once a minute and at quit, so a crash loses
about a minute, never a day; a damaged day reads as a day without data.
Days from before the feature show "no data" — never zero, which would be a
lie.

## Alternatives

- `CGEventTap` or `NSEvent.addGlobalMonitor`: see every key, need Input
  Monitoring or Accessibility. Rejected: the app must not even be able to
  read keys.
- IOHIDManager: same permission problem.
- Sampling from Dart over the channel every second: a message per second,
  rejected by design; the native sampler batches instead.
- One file per day in Application Support: smaller writes, but a second
  storage mechanism; rejected as above.

## Consequences

- macos/input_check compares the sampler with a direct reading of the same
  counters and measures its CPU use, outside the app.
- Scroll and movement get no shown count — a trackpad produces dozens of
  events per gesture — they only make seconds count as mouse time.
- The health score is unchanged.
