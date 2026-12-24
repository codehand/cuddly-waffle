import '../i18n/language.dart';
import '../i18n/strings.g.dart';
import '../models/focus_streak.dart';
import '../models/mindful_prompt.dart';
import 'day_model.dart';
import 'headline.dart';

/// Text of the window and the Day view, with the formats for times and dates.
///
/// This class and the others called ...Strings are the only ones that read
/// the translations (lib/i18n). README.md says how to add a text.
abstract final class UiStrings {
  // Header
  static String get day => t.ui.day;
  static String get week => t.ui.week;
  static String get month => t.ui.month;
  static String get rules => t.ui.rules;
  static String get focus => t.ui.focus;
  static String get zoomLabel => t.ui.zoomLabel;

  // Groups
  static String group(AppGroup group) => switch (group) {
    AppGroup.work => t.ui.group.work,
    AppGroup.distracting => t.ui.group.distracting,
    AppGroup.other => t.ui.group.other,
  };

  // Day view
  static String get healthScore => t.ui.healthScore;
  static String get appsUsed => t.ui.appsUsed;
  static String get wholeDay => t.ui.wholeDay;
  static String get pickBlock => t.ui.pickBlock;
  static String get changeGroup => t.ui.changeGroup;
  static String get setLimit => t.ui.setLimit;
  static String get showLess => t.ui.showLess;

  /// Stands beside the line about the background apps, so it has to be short.
  /// In Vietnamese the full words fit there as well.
  static String showMore(int count, Duration time) => t.ui.showMore(
    n: count,
    count: number(count),
    time: _isVietnamese ? durationWords(time) : durationShort(time),
  );
  static String moreApps(int count, Duration time) => t.ui.moreApps(
    n: count,
    count: number(count),
    // Breaks before the time if it has to, never inside it.
    time: durationExact(time).replaceAll(' ', '\u00A0'),
  );
  static String changeGroupOf(String app, AppGroup current) =>
      t.ui.changeGroupOf(app: app, group: group(current));

  /// "Google Chrome: 42 phút 10 giây, Khác"
  static String appTooltip(String app, Duration time, AppGroup inGroup) => t.ui
      .appTooltip(app: app, time: durationExact(time), group: group(inGroup));

  /// "Bạn đã dành 4 giờ 35 phút cho công việc, trong 6 giờ 12 phút dùng máy."
  static List<HeadlinePart> daySentence(Duration work, Duration total) =>
      HeadlinePart.of(
        work == Duration.zero
            ? t.ui.daySentenceWithoutWork(total: durationWords(total))
            : t.ui.daySentence(
                work: durationWords(work),
                total: durationWords(total),
              ),
      );

  static List<HeadlinePart> get emptyDaySentence =>
      HeadlinePart.of(t.ui.emptyDaySentence);
  static String get emptyDayBody => t.ui.emptyDayBody;

  // Missing permission
  static List<HeadlinePart> get permissionSentence =>
      HeadlinePart.of(t.ui.permissionSentence);
  static String get permissionTitle => t.ui.permissionTitle;
  static String get permissionReason => t.ui.permissionReason(
    systemSettings: ofMac.systemSettings,
    privacyAndSecurity: ofMac.privacyAndSecurity,
  );
  static List<String> get permissionSteps => [
    t.ui.permissionStepDeviceControl(deviceControl: ofMac.deviceControl),
    t.ui.permissionStepAutomation(automation: ofMac.automation),
  ];

  // Strip
  static String get away => t.ui.away;
  static String span(TimeSpan span) =>
      t.ui.span(start: clock(span.start), end: clock(span.end));
  static String block(DayBlock block) =>
      t.ui.block(group: group(block.group), span: span(block));
  static String session(StripSession session) => switch (session.score) {
    null => t.ui.session(type: focusType(session.type), span: span(session)),
    final score => t.ui.sessionWithScore(
      type: focusType(session.type),
      span: span(session),
      score: score,
    ),
  };
  static String plannedSession(StripSession session) =>
      t.ui.plannedSession(type: focusType(session.type), span: span(session));
  static String stripLabel(int blocks) =>
      t.ui.stripLabel(n: blocks, count: number(blocks));

  // Selected block
  static String blockTitle(AppGroup inGroup, Duration time) =>
      t.ui.blockTitle(group: group(inGroup), time: durationWords(time));
  static String blockTimes(TimeSpan block, Duration used) =>
      t.ui.blockTimes(span: span(block), time: durationWords(used));
  static String blockSession(StripSession session) => switch (session.score) {
    null => t.ui.blockSession(type: focusType(session.type)),
    final score => t.ui.blockSessionWithScore(
      type: focusType(session.type),
      score: score,
    ),
  };

  static String focusType(FocusType type) => switch (type) {
    FocusType.work => t.ui.focusType.work,
    FocusType.study => t.ui.focusType.study,
    FocusType.creative => t.ui.focusType.creative,
    FocusType.general => t.ui.focusType.general,
    FocusType.pomodoro => t.ui.focusType.pomodoro,
    FocusType.deepWork => t.ui.focusType.deepWork,
    FocusType.meeting => t.ui.focusType.meeting,
    FocusType.activeBreak => t.ui.focusType.activeBreak,
  };

  // Notices
  static String get understood => t.ui.understood;
  static String get newAchievement => t.ui.newAchievement;

  /// "15 phút ở Google Chrome"
  static String timeInApp(String app, Duration time) =>
      t.ui.timeInApp(app: app, time: durationWords(time));
  static String focusStreak(int sessions) =>
      t.ui.focusStreak(n: sessions, count: number(sessions));

  /// Text for a reminder. The services pick reminders from English templates;
  /// one without a translation is shown as it is.
  ///
  /// The title of a reminder is always the app and the time in it, so these
  /// are only the question under it. The templates name fixed times ("20
  /// minutes") whatever the real time is; the translations leave them out.
  static ({String message, List<String> suggestions}) reminder(
    MindfulPrompt prompt,
  ) => switch (t.ui.reminderMessage[prompt.id]) {
    null => (message: prompt.message, suggestions: prompt.suggestions),
    final message => (
      message: message,
      suggestions: t.ui.reminderSuggestions[prompt.id] ?? const [],
    ),
  };

  /// Text for an achievement from AwarenessService; one without a translation
  /// is shown as it is.
  static String achievement(String original) => switch (original) {
    'Focus Starter: 5 focus sessions!' => t.ui.achievement.focusStarter,
    'Focus Master: 10 focus sessions!' => t.ui.achievement.focusMaster,
    'Deep Worker: 2 hours of focus today!' => t.ui.achievement.deepWorker,
    'Focus Legend: 20+ session streak!' => t.ui.achievement.focusLegend,
    _ => original,
  };

  // Times and dates

  /// "15:20"
  static String clock(DateTime time) =>
      '${_two(time.hour)}:${_two(time.minute)}';

  /// "7h", for an axis.
  static String hour(int hour) => t.format.hourOfDay(hour: hour);

  /// "4 giờ 35 phút", for sentences.
  static String durationWords(Duration time) {
    final hours = time.inHours;
    final minutes = time.inMinutes % 60;
    if (time.inMinutes < 1) return t.format.underOneMinute;
    if (hours == 0) return minutesOnly(minutes);
    return minutes == 0
        ? hoursOnly(hours)
        : t.format.hoursAndMinutes(
            hours: hoursOnly(hours),
            minutes: minutesOnly(minutes),
          );
  }

  /// "3 giờ"
  static String hoursOnly(int hours) =>
      t.format.hours(n: hours, count: number(hours));

  /// "25 phút"
  static String minutesOnly(int minutes) =>
      t.format.minutes(n: minutes, count: number(minutes));

  /// "3h21" or "52p", for columns.
  static String durationShort(Duration time) {
    final hours = time.inHours;
    final minutes = time.inMinutes % 60;
    if (time.inMinutes < 1) return t.format.shortUnderOneMinute;
    if (hours == 0) return t.format.shortMinutes(minutes: minutes);
    if (minutes == 0) return t.format.shortHours(hours: hours);
    return t.format.shortHoursAndMinutes(
      hours: hours,
      // "1h04", but "1h 4m": without a unit of their own the minutes need two
      // digits, as on a clock.
      minutes: _isVietnamese ? _two(minutes) : minutes,
    );
  }

  static bool get _isVietnamese => Language.instance.current == UiLanguage.vi;

  /// Like [durationShort], where nothing at all is a real number: "0p".
  static String durationShortOrZero(Duration time) => time == Duration.zero
      ? t.format.shortMinutes(minutes: 0)
      : durationShort(time);

  /// Like [durationWords], but to the second below one hour.
  static String durationExact(Duration time) {
    if (time.inHours > 0) return durationWords(time);
    final seconds = time.inSeconds % 60;
    final secondsOnly = t.format.seconds(n: seconds, count: seconds);
    if (time.inMinutes == 0) return secondsOnly;
    return seconds == 0
        ? minutesOnly(time.inMinutes)
        : t.format.minutesAndSeconds(
            minutes: minutesOnly(time.inMinutes),
            seconds: secondsOnly,
          );
  }

  /// "Thứ Tư, 23 tháng 12"
  static String date(DateTime day) =>
      Language.instance.formatDate(t.format.datePattern, day);

  /// A date that stands alone as a heading. Russian writes its days and months
  /// small, but not there.
  static String asHeading(String date) =>
      date[0].toUpperCase() + date.substring(1);

  /// "12.402"
  static String number(int number) => Language.instance.formatNumber(number);

  /// "6,5 GB", "659 MB": decimal units, as Activity Monitor rounds them.
  static String bytes(int bytes) {
    final format = t.format;
    if (bytes >= 10 * 1000 * 1000 * 1000) {
      return format.gigabytes(number: number((bytes / 1e9).round()));
    }
    if (bytes >= 1000 * 1000 * 1000) {
      final tenths = (bytes / 1e8).round() / 10;
      return format.gigabytes(number: Language.instance.formatDecimal(tenths));
    }
    if (bytes >= 1000 * 1000) {
      return format.megabytes(number: (bytes / 1e6).round());
    }
    if (bytes >= 1000) {
      return format.kilobytes(number: (bytes / 1e3).round());
    }
    return format.bytes(number: bytes);
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// "A, B, C": names, or short facts for a screen reader.
  static String list(Iterable<String> entries) =>
      entries.join(t.format.listComma);

  /// Whole sentences, one after the other.
  static String sentences(Iterable<String> sentences) =>
      sentences.join(t.format.sentenceSpace);

  /// What macOS calls its own things, in the language of the Mac.
  static MacNames get ofMac => Language.instance.namesOfMac;

  /// "A và B"
  static String listWithAnd(Iterable<String> entries) =>
      entries.join(t.format.listAnd);
}
