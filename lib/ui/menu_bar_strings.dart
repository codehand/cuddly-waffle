import '../i18n/strings.g.dart';
import 'ui_strings.dart';

/// Text of the menu bar item, its panel, and the notifications.
///
/// The native side draws this text but never composes it; every string
/// crosses the channel ready-made.
abstract final class MenuBarStrings {
  // Right-click menu.
  static String get open => t.menuBar.open;
  static String get quit => t.menuBar.quit;

  // Panel while nothing runs.
  static String get start25 => t.menuBar.start25;
  static String get openApp => t.menuBar.openApp;
  static String working(Duration time) =>
      t.menuBar.working(time: UiStrings.durationWords(time));
  static String get nothingYet => t.menuBar.nothingYet;

  // Panel while a session runs.
  static String get pause => t.menuBar.pause;
  static String get resume => t.menuBar.resume;
  static String get end => t.menuBar.end;
  static String remaining(Duration left) =>
      t.menuBar.remaining(clock: countdown(left));
  static String pausedRemaining(Duration left) =>
      t.menuBar.pausedRemaining(clock: countdown(left));

  /// "14:32", for the menu bar and the panel heading while a session runs.
  static String countdown(Duration left) {
    final clamped = left.isNegative ? Duration.zero : left;
    final minutes = clamped.inMinutes.toString().padLeft(2, '0');
    final seconds = (clamped.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  // The button that turns the screen off. It has a sign and no words, so
  // this is its tooltip and what a screen reader calls it.
  static String get screenOff => t.menuBar.screenOff;

  /// "5", in the menu bar in the place of the time, while the screen is
  /// about to go off.
  static String screenOffSeconds(int seconds) => UiStrings.number(seconds);

  /// What a screen reader calls the menu bar button in those seconds.
  static String screenOffIn(int seconds) => t.menuBar.screenOffIn(
    time: UiStrings.durationExact(Duration(seconds: seconds)),
  );

  /// In the panel, when macOS did not turn the screen off.
  static String get screenOffFailed => t.menuBar.screenOffFailed;

  /// What a screen reader calls the menu bar button.
  static String itemLabel(Duration work) => work == Duration.zero
      ? 'brainrot'
      : t.menuBar.itemLabel(time: UiStrings.durationWords(work));

  /// The same while a session called [type] runs.
  static String runningItemLabel(String type, Duration left) =>
      t.menuBar.runningItemLabel(type: type, remaining: remaining(left));

  /// What a screen reader calls the strip in the panel.
  static String stripLabel(Duration work, Duration total) =>
      total == Duration.zero
      ? t.menuBar.stripLabelEmpty
      : t.menuBar.stripLabel(
          work: UiStrings.durationWords(work),
          total: UiStrings.durationWords(total),
        );

  // Notifications.
  static String limitNearTitle(String app) =>
      t.menuBar.limitNearTitle(app: app);
  static String limitNearBody(Duration left) =>
      t.menuBar.limitNearBody(time: UiStrings.durationWords(left));
  static String limitOverTitle(String app) =>
      t.menuBar.limitOverTitle(app: app);
  static String limitOverBody(Duration over) =>
      over < const Duration(minutes: 1)
      ? t.menuBar.limitReachedBody
      : t.menuBar.limitOverBody(time: UiStrings.durationWords(over));
  static String get notificationsOffTitle => t.menuBar.notificationsOffTitle;
  static String get notificationsOffBody => t.menuBar.notificationsOffBody(
    systemSettings: UiStrings.ofMac.systemSettings,
    notifications: UiStrings.ofMac.notifications,
  );
}
