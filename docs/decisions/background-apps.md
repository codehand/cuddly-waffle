# Watching the apps that run in the background

## Context

The app should show which apps are running although nobody is using them — a
container tool, a messenger, a VPN client, an updater — for how long each
day, and what that costs in CPU and memory. The interesting processes are
exactly the ones that are hard to see: helpers and virtual machines inside
app bundles, and system extensions owned by root. The app is not sandboxed
and runs as the user, without administrator rights.

## Decision

Sample the process list about once a minute and group processes by app in
Dart.

- One `sysctl KERN_PROC_ALL` lists every process with pid, owner and start
  time; `proc_pidpath` gives the path of each. `proc_pid_rusage` gives
  exact CPU time and the memory footprint for the user's own processes; for
  those of root and other users, ~340 when measured, it is refused, and one
  `/bin/ps` run fills CPU time and resident size, marked approximate
  because the resident size is a rougher measure than the footprint. A
  sample costs about 0.01 s of CPU and 0.1 s of waiting, almost all of it
  in ps.
- Grouping: a process belongs to the outermost `.app` bundle in its path; a
  system extension to the app whose bundle id it extends, then to the app
  signed by the same team, and failing both it stands alone under its own
  bundle's name — so the agent of an app shows as itself and never pretends
  that the app is running. Processes without a bundle group by executable
  name under one row, and so does a bundle inside a framework, such as
  Python.app inside Python.framework; macOS's own processes are left out,
  and the view says how many. An Apple app under /System/Applications —
  also when it runs from the App cryptex, as Safari does — counts as an app
  only while its own executable runs: its widgets work for macOS, and
  Weather must not look like something the user left running. An app of
  others whose own executable does not run keeps its row, marked "Chỉ có
  tiến trình phụ"; that an app looks closed and still works is exactly what
  the view is there to reveal. Rows join the usage records by bundle path
  first and by name only as a fallback, because the records may call an app
  otherwise than its bundle does.
- CPU time per day is the growth of each process between samples, a process
  being pid plus start time because pids are reused. The first sight of a
  process is a baseline: what it used before brainrot watched is never
  counted, and the view says since when it counts. Gaps between samples are
  capped so sleep is not running time, and split at midnight.
- Days are stored as one small JSON file each under Application
  Support/<bundle id>/background_apps, kept 30 days like the usage records.
  A damaged file counts as no data and is written over. "Xoá toàn bộ dữ
  liệu" deletes the folder's files; the keys in `RecordedData.keys` do not
  cover it because this data never lives in the preferences.
- Background time is only shown. It never counts as screen time and never
  changes the health score, the groups or the day strip.
- With every sample the service also asks how hot the Mac is, and the view
  shows it above the table. That has a note of its own, temperature.md.
- The place "Chạy ngầm" has no header button; the one line under "App đã
  dùng" in the Day view opens it. The header is full at 700 px, and a
  header button would have redrawn every golden image for a side feature.
- That line is the only way to the place, and to the Volume tab in it, so
  every day has it. It used to be missing where there was nothing to say:
  on a day without records, which has no list of apps to stand under, so
  right after midnight and on the first day after installing; and on a
  day whose background was never stored (issue #8). There it now says
  only where it leads, "App chạy ngầm và Volume". A day without records
  has it below what the day says about itself.

## Alternatives

- `NSWorkspace.runningApplications`: misses helpers, virtual machines and
  system extensions — the very things this is about — and lists noise such as
  "npm exec ...".
- Endpoint Security or a privileged helper: exact process lifetimes, but
  needs an entitlement or an administrator password; too much for a
  personal app.
- `sfltool dumpbtm` for login items: needs administrator rights and hangs.
- Storing the days in shared_preferences: it rewrites the whole store —
  usage records and all — on every save, once a minute here, and one
  damaged value would sit next to the records that matter most. The cost
  is that a `defaults export` no longer carries the background days, so
  the export preview tool draws the interface without them.

## Consequences

- Time "running" is known only while brainrot runs and to one-minute
  grain; a process that starts and ends between samples is never seen, and
  one that ends between samples takes its last minute of CPU with it.
  Numbers are therefore floors, never exaggerations.
- Memory of root-owned processes is approximate, and the view marks it.
- Whether an app's windows are visible is not knowable from outside, so
  the view never claims "no window"; it marks the apps that were not in
  front at all today instead.
