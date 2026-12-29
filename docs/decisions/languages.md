# The app in four languages

Date: 2026-12-24

## Context

The app should speak Vietnamese, English, Japanese and Russian. All texts
already stood in eight classes, `lib/ui/*strings*.dart`: 343 members, a good
half of them constants and the rest functions that compose a sentence, used in
453 places. Five of the users have no `BuildContext`. The composed sentences
were made for Vietnamese: pieces in a fixed order, a name with a small first
letter after a verb, a noun that never changes after a number.

## Decision

**slang, one YAML file per language** (`lib/i18n`), made into Dart by `dart run
slang`. The result is committed, so a build needs no generator.

**The eight classes stay the only door.** Their members read slang; nothing
else does, apart from `lib/i18n/language.dart`, which switches. If the package
is ever given up, these files change and no view does. That is also why
`slang_flutter` is not used: its widgets hand the texts out through a
`BuildContext`.

**No text is kept anywhere.** All of them are asked for while something is
drawn or sent. So a change of the language needs only one thing: `UiApp` marks
every element of the window as dirty, as a hot reload does. Views behind the
open one, dialogs, menus and tooltips say everything anew and lose no state.
What held a text now holds what it is about: a session on the strip knows its
type, a notice is a function that puts it into words. Notifications that macOS
already shows stay as they are.

**Whole sentences.** One entry per sentence with named parameters, plural forms
by slang's rules, and marks like `<work>` around what a headline highlights,
wherever the language puts it. The names of the storage tab have two forms:
as a title and as the object of "clear" and "open".

**A new copy follows the Mac.** When the app starts and nothing at all is
stored, "Theo máy" is on, and that is stored right then: at the next start there
is data, and without a stored choice the app would turn Vietnamese. So
`Language.load` has to run before anything else is stored.

**With data but without a choice the app stays Vietnamese**, also on an English
Mac: an update must not change the language of an app somebody is used to.
Copies from before the setting existed are in that state. "Theo máy"
follows the languages of the Mac, including one that System Settings gives this
app alone.

**What macOS calls its own things follows the Mac**, not the app, because that
is what stands on the screen there. The names are those of macOS 27, read from
its own files. It calls the list where an app gets its access to other apps
"Device Control and Data Access" now, not "Accessibility" any more; the
Vietnamese text pointed to the old name and was wrong already.
`LanguageChannel` in Swift reads the global setting, because Flutter only
knows the languages of this app.

**Fonts.** Be Vietnam Pro has no Cyrillic, kana or kanji. Russian uses Onest for
everything, so that letters and digits of a sentence match; Onest is closer to
Be Vietnam Pro in weight, height and width than Manrope. Japanese takes the
rest from Hiragino Sans, which every Mac has. Onest comes before Hiragino in
the list, because Hiragino draws Cyrillic as wide as kanji.

**Times of day have 24 hours in every language**, in English too: the axis, the
columns and the field in the plan dialog are made for them. The week begins on
Monday everywhere, as the last seven days and the calendar always did.

**Short forms** for columns, the strip and the menu bar are the usual ones of
each language: "1h 44m", 「1時間44分」, «1ч 44м», and in Vietnamese "1h44" and
"42p" as before. They first copied the Vietnamese shape, but readers of all
three languages stumbled over "1h44": it has no unit after the minutes,
「42m」 reads as 42 meters, and in Onest «ч» looks like a 4, so that «4ч49» is
hard to tell from a number. 「1:44」 would read as a time of day. The columns
grow with them, and the item in the menu bar gets about 30 points longer in
Japanese. Minutes with a unit of their own have no leading zero, and a whole
hour stands alone: "2h".

Russian abbreviates in sentences too («4 ч 35 мин»), which spares it the cases
that «минута» needs after different verbs.

**The tab "Volume" is called Storage, ストレージ and Хранилище.** "Volume" is the
tab's first name and stays in Vietnamese. In English it is read as loudness
first, and the same tab speaks of the volumes of Docker.

## Alternatives

- Typed Dart classes, one per language: the least machinery and the best for
  two languages. With four, translators would edit a lot of code.
- Flutter's gen-l10n: a missing translation silently shows the text of the
  template, the documentation covers only use with a `BuildContext`, and the
  composed texts would have to become ICU messages.
- Rebuilding the window with a new key on a change: simple, but closes dialogs
  and forgets scroll positions, what was typed and the opened rows.
- Asking for permission names from the system bundles while running: always
  right, but the files and keys are private and change without notice.

## Left as it is

- **The menu at the top of the screen** (`MainMenu.xib`) stays English. It is the
  standard one of a Flutter app, and macOS adds entries of its own in the
  language of the Mac. Translating it with the app's language would mix two in
  one menu for everybody whose Mac speaks another one.
- **macOS before 27** calls the first list "Accessibility". The app names only the
  new one.

## Consequences

- The app grows by about 1.3 MB: Onest is 190 KB, the texts and
  `flutter_localizations` are most of the rest.
- `test/ui/support/tour.dart` opens every place, dialog, notice and state and
  changes the language with it open. For every language it checks that no text
  is left in another one, that no old font stays behind and that nothing is cut
  off at 1000x700 and 700x700. New states have to be added there.
- The smallest window is 620 pixels wide instead of 600. The header needs that
  while a long session counts down in it, in Vietnamese as well.
