# The Day strip interface

Design: [docs/design/day-strip.html](../../docs/design/day-strip.html), open it in a browser.

## Adding a view

1. Write a widget in this folder that gets its data through its constructor, like `DayView`.
2. Add a place and its line in `AppPlace.build` in `places.dart`.
3. Put its texts into `lib/i18n`, in all four languages, and read them through `ui_strings.dart` or a class of its own beside it; see [Texts and languages](#texts-and-languages).
4. Add image tests at 1000x700 and 700x700 with `test/ui/support`, and look at the images.
5. Add it with all its states to `test/ui/support/tour.dart`. The tour opens everything in every language and finds what is not translated or cut off.
6. Use it in `test/ui/whole_app_test.dart`. `WholeApp` in `test/support` runs the real app with a fake Mac, a fake Notification Center, and time that passes when told to.

`AppShell.of(context)` gives a view what it needs from the window:

| | |
|---|---|
| `today` | `DayController`: today's data, `clock`, `setGroup`, `refresh`, and `history` for the days before. Listen to it with `ListenableBuilder`, and to `clock` only around what shows the time. |
| `go(AppPlace.rules)` | Opens another place. The Day view opens with today. |
| `openDay(day)` | Opens the Day view with a past day. |
| `notices.show(Notice(...))` | A message in the corner that goes away by itself. |
| `sessionMode.value = true` | Dark header without controls, for a running focus session. |

## Data

`day_model.dart` has no Flutter imports. For any day:

```dart
final records = await StorageService.instance.getAppUsage();
final groupOf = await loadGroups(); // with the user's own choices
final summary = DaySummary.of(day: day, records: records, groupOf: groupOf);

summary.timeIn(AppGroup.work); // exact
summary.apps;                  // exact, longest first
summary.blocks;                // for the strip only, never for totals
summary.hours;                 // 7 to 20, or more
```

Pass `now` as well when the day is today.

For past days, `today.history!.of(day)` is easier. It also knows days whose records are gone (they are kept for 30 days) from their stored score:

```dart
final facts = history.of(day);
facts.work;    // exact with records, then as stored, null when unknown
facts.score;
facts.summary; // null without records
```

While its records are complete, the stored working and distracting time of a past day follows them (`exact_times.dart`), so nothing changes when they are removed. `HealthScore.recordedTime` marks such days. The score itself stays, whatever happens to groups and limits, with one exception: the session that is open when the app quits is stored after the last score of the day, so `daysToScore` finds complete days whose records add up to more than their score knew, and they get a new one. Change stored scores only through `CalendarService.updateHealthScores`.

Working time of null is not zero. Old versions knew few work apps and stored 0 or a few minutes for days full of work; `StoredDay.fromStorage` sorts them out for days without that mark.

Stored records always lag by one session, because a session is stored when it ends. `CurrentUsage.read()` returns them together with the open one: `all` for what is shown, `stored` for everything that is written, such as scores. It never counts a session twice while that is being stored. `DayController` and `RulesController` use it; so should every view that shows the present.

The time comes from `AppClock.now()` everywhere, never from `DateTime.now()`. Tests set it.

`DailyResetService.beforeReset` runs before old records are removed, whoever starts the reset. The shell saves the exact times there.

`RecordedData.delete` is behind "Xoá toàn bộ dữ liệu". A new kind of recorded data needs its key in `RecordedData.keys`, or a call of its own in `RecordedData.delete` when it lives outside the preferences, as the background days and the temperatures of `BackgroundAppsService` and the last measuring and the chosen folders of `VolumeService` do. Run it through `DayController.whileIdle`, as `RulesController` does, or a load that is under way writes a score back.

What runs in the background comes from `BackgroundAppsService` (samples once a minute) and `background_model.dart` (grouping and counting, pure); the place "Chạy ngầm" opens from the `BackgroundDayLine` under "App đã dùng", which every day has, also one without records. Background time is only shown; it never touches records, scores or the strip. See docs/decisions/background-apps.md.

Above its table the place shows how hot the Mac is: `TemperatureBlock` (`temperature_strip.dart`) with the processor's temperature now, the highest measured today and today as a strip. `BackgroundAppsService` asks for it with every sample (`temperatureNow`, `temperaturesOf(day)`), and `temperature_model.dart` (pure) decides which sensors count, what is impossible, and what the strip and a screen reader get. The sensors are read through functions Apple does not document, so read docs/decisions/temperature.md before changing any of it: a number is never guessed, and without a known sensor the view says in words what macOS says. Temperature is only shown, like background time. To see the words on a Mac with known sensors, start a release build with `BRAINROT_TEMPERATURE_IN_WORDS=1`.

The place's second tab, "Volume", shows what known caches take up and clears the safe ones: `VolumeService` (measuring, the checks, the deleting), `DockerSocket` (every request to Docker), `GradleDaemons` (the only two programs the app may stop, and when), `volume_model.dart` (the fixed list of places, pure), `docker_model.dart` and `gradle_model.dart` (what Docker and Gradle's processes say, pure), `volume_view.dart`, `docker_images.dart`, `large_folders.dart`, `unity_folders.dart` and `volume_dialog.dart`. It deletes files and images and can stop an idle Gradle, so read docs/decisions/volume-tab.md before changing it. One kind of place is not fixed: the `Library` folders of Unity projects, which are looked for in folders that the owner chooses with the folder chooser of macOS (`FolderChooser.swift`, `chooseFolder` on the channel of `BackgroundAppsChannel`); the same note says what such a folder and such a project have to pass. Tests give the service a temporary home folder, and a temporary folder that stands for `/` where they need the few places outside the home folder; `VolumeService.instance` knows neither under `flutter test`. To try a release build by hand, set `BRAINROT_VOLUME_READONLY=1` (measures only) or `BRAINROT_VOLUME_HOME` (another home folder).

`DayData.input` carries the day's key presses, mouse clicks and their time per app and 5-minute block (`InputActivityService`, fed by a native sampler; docs/decisions/0001). Null means no such data — days before the feature — and is said so, never shown as zero. "Mở N lần" comes from the usage records: `appOpens` counts consecutive records of one app as one turn.

## Texts and languages

Vietnamese, English, Japanese and Russian; why it works this way is in [docs/decisions/languages.md](../../docs/decisions/languages.md).

**A new text**

1. Write it into `lib/i18n/vi.i18n.yaml`, the source, and into the three other files. The words to use are in [docs/i18n/glossary.md](../../docs/i18n/glossary.md).
2. Run `dart run slang` and commit the generated files with it.
3. Give it a getter or a function in the class of its view, `...Strings`. Only these classes read `t`; everything else asks them.

```yaml
# A whole sentence, never a piece of one: other languages have another order.
# <work> and <total> are the highlights of a headline.
daySentence: Bạn đã dành <work>{work}</work> cho công việc, trong <total>{total}</total> dùng máy.
# n chooses the form, {count} is the number as the language writes it.
showMoreApps(plural):
  one: Показать ещё {count} приложение
  few: Показать ещё {count} приложения
  many: Показать ещё {count} приложений
```

- A text that macOS shows and not the app, such as the reason in one of its questions, also stands in `lib/i18n`, and the file macOS reads is held to it by a test: see `askingReason` in `volume_strings.dart`. macOS shows it in the language of the Mac, not in the one chosen in the app.
- A text that one language lacks does not compile. One that nobody translated, a missing plural form and a forgotten `dart run slang` fail in `test/ui/translation_files_test.dart`.
- Ask for a text where it is drawn or sent, and never keep it: not in a field, a `static final`, a constructor argument with a default, or anything that is stored. After a change of the language `UiApp` rebuilds everything there is, and that is all that happens. The same holds for `UiText`, whose fonts depend on the language.
- Numbers, sizes, times and dates come from `UiStrings`: `number`, `bytes`, `durationWords`, `durationShort`, `date`. Lists come from `UiStrings.list`, sentences after one another from `UiStrings.sentences`: Japanese has another comma and no space.
- `UiStrings.ofMac` has what macOS calls its own things, in the language of the Mac. Such a name can stand in a sentence of another language, so word the sentence around it, best with the name in quotes.
- A column gets its width from `columnWidth(design, labels, style)`: the one of the design, or more where a language needs it.
- `UiStrings.x` for a text, `weight(FontWeight.w600)` for a weight: `copyWith(fontWeight: ...)` alone does nothing in Russian.
- A Japanese headline breaks its line only after 、 and 。 and at `\u200B` in the YAML file.

**A new language**

1. `lib/i18n/xx.i18n.yaml` with every text, and its column in the glossary.
2. A value in `UiLanguage` (`lib/i18n/language.dart`). The choice in "App và quy tắc" follows by itself.
3. `CFBundleLocalizations` in `macos/Runner/Info.plist` and the two words of `MenuWords` in `macos/Runner/MenuBarPanelView.swift`; `test/ui/native_texts_test.dart` compares them. The dialogs of `DataMoveWords` in `macos/Runner/DataMoveAtStart.swift`, and those of `OneInstanceWords` in `OneInstanceAtStart.swift`, which come before Dart runs; `test/data_move_test.dart` and `test/one_instance_test.dart` check that none is missing.
4. `macos/Runner/xx.lproj/InfoPlist.strings` with the reason that macOS shows in its question about data of other apps (`volume.askingReason`), and its lines in `macos/Runner.xcodeproj/project.pbxproj`, next to those of the other languages. The same test compares them, and `scripts/simple_package.sh` looks for the file in the app.
5. A font that has its letters, in `UiText` and in `PanelFonts` of `MenuBarPanelView.swift`, with its licence.
6. Its plural forms in `translation_files_test.dart` and its numbers and dates in `formats_test.dart`. Look at slang's rule for it, also with 0: `language.dart` replaces two of them.
7. Images with `test/ui/languages_golden_test.dart`, and look at them. For the panel in the menu bar: `test/tools/panel_states_test.dart`.

## Strip

```dart
// Week: rows share their hours, so that they line up, and one axis.
final hours = days.map((day) => day.hours).reduce((a, b) => a.union(b));
DayStrip(size: StripSize.small, range: hours.on(day.day), blocks: day.blocks)
StripAxis(range: hours.on(day.day), step: const Duration(hours: 2))

// Month: one cell. Clicks go to what is behind a strip without onSelected.
DayStrip(size: StripSize.tiny, range: day.hours.on(day.day), blocks: day.blocks, semanticLabel: '...')

// Running session: any range works, not only days.
DayStrip(height: 64, palette: StripPalette.dark, showAxis: false, range: TimeSpan(start, end), blocks: ..., now: now)
StripAxis(palette: StripPalette.dark, step: const Duration(minutes: 5), labelOf: ..., keepInside: true, range: ...)

// Menu bar panel: native, not this widget. StatusItemController.swift draws
// the same strip from blocks that menu_bar_service.dart sends ready-made.
```

`TemperatureStrip` is a strip of its own for the heat of the Mac, with its own colours (`UiColors.heat`); `StripScale` and `StripAxis` put its hours where those of a `DayStrip` are.

`plannedSessions` draws dashed outlines.

## Other pieces

- `Headline`: the sentence at the top, from `HeadlinePart`s. Highlighted parts never break across lines.
- `UiButton.primary`, `UiButton.ghost`, both with `onDark`, and with `isCurrent` for a button whose place is open; `SegmentedControl`; `GroupLegend`; `GroupDot`; `ChangeGroupButton`.
- `TabularText`: use it for every time that stands in a column or changes while you look at it. The font has no tabular figures, so `FontFeature.tabularFigures()` does nothing. `TabularLine` is the same for custom painters.
- `UiColors` and `UiText`: no other colours or text styles.
- `showUiDialog` instead of `showDialog`, whose words for screen readers would stay in the old language.

## Watch out

- The callbacks of `MindfulnessService`, `AwarenessService` and `FocusSessionService` have room for one listener. `Announcer` has them all. It makes one message of a finished session, its streak and its achievement, and hands it to `NotificationService`, which shows it in the window when that is in front and as a macOS notification otherwise. Deliver through it, never both ways yourself.
- Messages with the same `replaces` key replace each other. Reminders and limits have one per app.
- Places stay alive while another one is open, except `rules`.
- The height of the header is also in `macos/Runner/MainFlutterWindow.swift`, which centres the traffic lights in it.
- The button with the moon in the menu bar panel turns the screen off after five seconds. `ScreenOffService` counts them, the menu bar item shows them, and a click on it cancels. `macos/Runner/ScreenOff.swift` runs `/usr/bin/pmset displaysleepnow`, and keeps the screen on when that click or quitting came first. To try a build without the screen going off, start it with `BRAINROT_SCREEN_OFF=skip`, which counts as done, or `BRAINROT_SCREEN_OFF=fail`, which counts as failed: the panel then opens and says so. No test runs the command. The button has no words on it, so its tooltip and its name for screen readers say what it does; they are set only when the words change (`PanelButton.words`, `test/menu_bar_panel_words_test.dart`), because the panel is told everything anew every second while a session counts down.
