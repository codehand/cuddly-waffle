# Showing how hot the Mac is

Date: 2026-12-25

## Context

The view "Chạy ngầm" shows which apps keep the processor busy, the usual
cause of a hot Mac, but not how hot the Mac is (issue #11). macOS has one
public answer, `ProcessInfo.thermalState`: four levels and no degrees. On a
Mac mini M1 it stayed at the lowest level while the performance cores went
from 38 to 70 °C, so it says nothing on an ordinary day.

Degrees are there, but only through functions that are not in Apple's
headers. Measured on that Mac (macOS 15.3.1), from a small program started
like an app, without the rights of a terminal:

- It works as a normal user. macOS asked for no permission and logged no
  request for one.
- 51 sensors answer through `IOHIDEventSystemClient` (usage page `0xff00`,
  usage 5, event type 15). One reading of all of them takes about 60 ms.
- The numbers follow the load. With four cores busy for 15 seconds the
  performance cores (`pACC MTR Temp Sensor…`) rose from 38 to 70 °C on
  average, 78 at most, and were back at 43 four seconds after the load
  ended.
- Not every sensor is usable. Two said -22 °C, the two `tcal` always said
  51.9, and GPU, ANE and ISP stood at exactly 30.0.

## Decision

The owner decided on 2026-12-25: the undocumented functions are used, with
the level of `thermalState` in words as the fallback, and temperatures are
kept 30 days like the other data of the place.

**Reading**

- `macos/Runner/TemperatureSensors.swift` links none of the six functions.
  It looks each up by name while the app runs (`dlsym`). If one is missing,
  or macOS gives no client, no sensor or no value, the answer is empty and
  nothing else happens. A function that Apple removes can therefore not
  keep the app from starting. A function that Apple keeps under its name
  but changes cannot be told from the old one; that risk comes with the
  decision.
- The native side only reads: every sensor with its name and its value, and
  the level of `thermalState`. Everything that decides is in Dart
  (`lib/ui/temperature_model.dart`), where tests reach it.
- The processor's temperature is the mean of the performance cores' sensors
  (names beginning `pACC MTR Temp Sensor`). Without a possible value among
  them, the mean of the efficiency cores (`eACC MTR Temp Sensor`). Nothing
  else counts, and all sensors are never averaged. These are the names of
  the M1 chips, the only ones measured. A chip that calls its sensors
  otherwise has no known sensor until its names are added to
  `processorSensors`.
- A value is impossible when it is no number, at or below 0 °C, or above
  125 °C: a sensor that is switched off says about -22, a running chip is
  warmer than freezing and turns itself off long before 125. Impossible
  values are dropped, one by one.
- Without a possible value from a known sensor there are no degrees. The
  view then says in words what macOS says: normal, warm, hot, very hot.
  **A number is never guessed**, not from other sensors and not from an
  earlier reading: when a reading fails, the number goes and "–" stands
  there.
- Only `thermalState` may call the Mac "hot". Chips differ, so no fixed
  number of degrees does, and the view calls nothing hot from degrees.

**When**

- `BackgroundAppsService` asks for the temperature with every sample of
  the processes, once a minute, and when the view opens. The two are asked
  side by side and never wait for each other.
- The sensors are read on a queue of their own, not on the main thread and
  not on the queue that samples the processes. While a reading is out, the
  next call is answered at once with the level alone, so readings cannot
  pile up behind one that hangs. A reading that is still out after ten
  seconds is given up when the next one is due: its minute has no
  temperature, and whatever it answers later is void. No timer is behind
  this, so nothing is left running when the native side never answers.
- Quitting asks for no temperature and waits for none.
- "Highest today" is the highest one measured. A peak between two readings
  is not seen.

**Keeping**

- One file per day beside the day's file of the place:
  `background_apps/<date>.heat.json`, with time, tenths of a degree and
  level per reading. Written beside itself and renamed, like the day's
  file; a damaged file counts as no data and is written over.
- A file of its own, so that the two kinds of data cannot damage each
  other, and so that nothing changes for versions before this one: the
  day's file has the keys it always had, and the new file has a name that
  they take for no day. They never read it. Their "Xoá toàn bộ dữ liệu"
  still deletes it, since it takes every `.json` of the folder; only their
  30-day clean-up leaves it, until a version that knows it runs again.
- Kept 30 days, cleaned up at the start and with the first sample of a new
  day. "Xoá toàn bộ dữ liệu" deletes the files and what is in memory.

**Showing**

- Above the table of "Chạy ngầm": the processor's temperature now, the
  highest of today with its time, and today as a strip. Not in the Day
  view, which is about working time, and not in the menu bar panel.
- Temperature is only shown. It never changes the health score, the groups
  or the day strip, and nothing in `temperature_model.dart` knows them.
- The view claims no cause. The table leaves out the processes of macOS
  itself, and they may be what heats the Mac.
- The strip has the hours of the Day view, so that both strips of a day
  look alike, and more hours where the Mac was measured outside them: the
  app measures whenever it runs, also at night, and the highest of today
  has to lie on the strip.
- A step of the strip is five minutes, like the day strip, and has the
  colour of the hottest reading in it. A step without a reading stays
  empty: the Mac slept, or the app was closed.
- The colours are one hue from light to dark in even steps
  (`UiColors.heat`), since they show how much and not what kind. Blue and
  orange mean work and distraction, so the hue is neither, and every step
  was checked to be told apart from both, also by eyes that confuse red
  and green.
- The scale is fixed, 30 to 100 °C, for every Mac. It only draws a number
  as a colour. Its pale end is cooler than a Mac at rest, so an ordinary
  hour is calm and a hot one stands out; an hour without a reading is the
  grey of the empty strip.
- Without degrees the four levels of macOS take the four darker steps of
  the same colours. A small legend says which of the two the strip shows.
- A screen reader gets the line as one sentence and the strip hour by
  hour, with the lowest and the highest of each hour, or that the hour was
  not measured. Every step of five minutes would be far too many.
- To see on a Mac with known sensors what one without them shows, start a
  build with `BRAINROT_TEMPERATURE_IN_WORDS=1`.

## Alternatives

- Only `thermalState`: public and safe, but it shows nothing until macOS
  already slows the Mac down.
- The SMC keys that other tools read: also undocumented, different on
  every chip generation, and more code to get wrong.
- `powermetrics`: needs an administrator password.
- The hottest sensor instead of the mean of the performance cores: it jumps
  by several degrees from one second to the next with whichever core is
  busy. The mean is the steadier number, and it is what was measured for
  the issue.
- Linking the functions with a declaration of their names: shorter, but a
  macOS without one of them would refuse to start the app.
- The temperatures inside the day's file of the place: one file less, but a
  version before this one would write the day back without them, and the
  process sample would have to wait for the sensors or be written twice.
- A scale that follows what each Mac has reached so far: it would change
  the colours of past hours as new readings come in.

## Consequences

- Degrees are shown on Macs whose sensors have the names of the M1 chips.
  On every other Mac the view shows the level of macOS in words until the
  names of its sensors are known. Intel Macs are not a target of the build.
- A macOS update can take the degrees away. The view then falls back to
  words by itself; nothing has to be released for that.
- The number is one reading a minute: it can be up to a minute old, and
  after the Mac wakes it is left out until the next reading.
- Not measured: other chips than the M1, and a Mac hot enough for macOS to
  leave its lowest level.
