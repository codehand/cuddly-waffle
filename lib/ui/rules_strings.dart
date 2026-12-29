import '../i18n/strings.g.dart';
import 'history_model.dart' show recordDays;
import 'ui_strings.dart';

/// Text of the Apps and rules view.
abstract final class RulesStrings {
  static String get title => t.rules.title;

  // Table
  static String get searchHint => t.rules.searchHint;
  static String get columnApp => t.rules.columnApp;
  static String get columnGroup => t.rules.columnGroup;
  static String get columnLimit => t.rules.columnLimit;
  static String get columnReminder => t.rules.columnReminder;
  static String get columnToday => t.rules.columnToday;
  static String get none => t.rules.none;
  static String get emptyTable => t.rules.emptyTable;
  static String get noMatches => t.rules.noMatches;
  static String showMoreApps(int count) =>
      t.rules.showMoreApps(n: count, count: UiStrings.number(count));

  static String groupOf(String app) => t.rules.groupOf(app: app);
  static String limitOf(String app) => t.rules.limitOf(app: app);
  static String reminderOf(String app) => t.rules.reminderOf(app: app);

  /// What a screen reader says of a cell: one of the three above, and what is
  /// chosen in it.
  static String cellLabel(String what, String value) =>
      t.rules.cellLabel(what: what, value: value);
  static String todayOf(String app, Duration time) =>
      t.rules.todayOf(app: app, time: UiStrings.durationWords(time));

  // Reminders that apply only during working hours
  static String get workHoursOnly => t.rules.workHoursOnly;
  static String get workHoursMeaning => t.rules.workHoursMeaning;

  static String reminderCell(Duration? after, {bool workHoursOnly = false}) {
    if (after == null) return none;
    final time = UiStrings.durationWords(after);
    return workHoursOnly
        ? t.rules.reminderInWorkHours(time: time)
        : t.rules.reminderAfter(time: time);
  }

  // General settings
  static String get tracking => t.rules.tracking;
  static String get trackingOn => t.rules.trackingOn;
  static String get trackingOff => t.rules.trackingOff;
  static String get idleLabel => t.rules.idleLabel;
  static String minutes(int minutes) => UiStrings.minutesOnly(minutes);
  static String get keepLabel => t.rules.keepLabel;
  static String get keepValue =>
      t.rules.keepValue(n: recordDays, count: UiStrings.number(recordDays));
  static String get keepMeaning => t.rules.keepMeaning;

  static String get language => t.rules.language;

  /// The choice that follows the Mac; the others are the languages' own names.
  static String get languageOfMac => t.rules.languageOfMac;

  // Notifications
  static String get notifications => t.rules.notifications;
  static String get notificationsOn => t.rules.notificationsOn;
  static String get notificationsOff => t.rules.notificationsOff;
  static String get notificationsNotAsked => t.rules.notificationsNotAsked;
  static String get notificationsMeaning => t.rules.notificationsMeaning;
  static String get allowNotifications => t.rules.allowNotifications;
  static String get openSystemSettings => t.rules.openSystemSettings(
    systemSettings: UiStrings.ofMac.systemSettings,
  );

  // Deleting all data
  static String get deleteAll => t.rules.deleteAll;
  static String get deleteTitle => t.rules.deleteTitle;
  static String get deleteWhat => t.rules.deleteWhat;
  static String get deleteKept => t.rules.deleteKept;
  static String get deleteOldVersion => t.rules.deleteOldVersion;
  static String get delete => t.rules.delete;
  static String get cancel => t.rules.cancel;
}
