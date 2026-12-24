import '../i18n/strings.g.dart';
import '../models/focus_streak.dart';
import 'headline.dart';
import 'ui_strings.dart';

/// The text of the focus screens. Formats for times and groups stay in
/// [UiStrings], so every view writes them the same way.
abstract final class FocusStrings {
  // Choosing a session
  static String get chooserEyebrow => t.focus.chooserEyebrow;
  static String get chooserHeadline => t.focus.chooserHeadline;
  static String get sessionKindLabel => t.focus.sessionKindLabel;
  static String get freeLength => t.focus.freeLength;
  static String get lengthLabel => t.focus.lengthLabel;
  static String get shorter => t.focus.shorter;
  static String get longer => t.focus.longer;
  static String get distractingAppsTitle => t.focus.distractingAppsTitle;
  static String get modeChosen => t.focus.modeChosen;
  static String get modeAllOthers => t.focus.modeAllOthers;
  static String get modeChosenHint => t.focus.modeChosenHint;
  static String get modeAllOthersHint => t.focus.modeAllOthersHint;
  static String get noBlocking => t.focus.noBlocking;
  static String get noAppsChosen => t.focus.noAppsChosen;
  static String get noAppsToOffer => t.focus.noAppsToOffer;
  static String get start => t.focus.start;
  static String get planForLater => t.focus.planForLater;

  static String kindWithLength(FocusType type, Duration length) =>
      t.focus.kindWithLength(
        type: UiStrings.focusType(type),
        length: UiStrings.durationWords(length),
      );
  static String startLabel(FocusType type, Duration length) =>
      t.focus.startLabel(
        type: UiStrings.focusType(type),
        length: UiStrings.durationWords(length),
      );
  static String sessionStripLabel(int distractions) =>
      t.focus.sessionStripLabel(
        n: distractions,
        count: UiStrings.number(distractions),
      );
  static String appToggle(String app, bool chosen) =>
      chosen ? t.focus.appCounts(app: app) : t.focus.appDoesNotCount(app: app);

  // The running session
  static String runningEyebrow(FocusType type, Duration length) =>
      t.focus.runningEyebrow(
        type: UiStrings.focusType(type),
        length: UiStrings.durationWords(length),
      );

  /// Under the big clock: "còn lại. Bạn đang ở Xcode.", with the app marked.
  static String remaining(String? app) =>
      app == null ? t.focus.remaining : t.focus.remainingInApp(app: app);
  static String get pausedNow => t.focus.pausedNow;
  static String get pause => t.focus.pause;
  static String get resume => t.focus.resume;
  static String get end => t.focus.end;
  static String get noDistractionsYet => t.focus.noDistractionsYet;
  static String get notTracked => t.focus.notTracked;
  static String distractionLine(
    int count,
    Iterable<String> apps,
    Duration total,
  ) => t.focus.distractionLine(
    n: count,
    count: UiStrings.number(count),
    apps: UiStrings.list(apps),
    time: UiStrings.durationExact(total),
  );
  static String countsAsDistraction(List<String> apps) =>
      t.focus.countsAsDistraction(apps: UiStrings.list(apps));

  /// "14:32" or "1:14:32", for the big clock and the header button.
  static String clockDuration(Duration time) {
    final minutes = time.inMinutes % 60;
    final seconds = time.inSeconds % 60;
    if (time.inHours > 0) {
      return '${time.inHours}:${_two(minutes)}:${_two(seconds)}';
    }
    return '${_two(time.inMinutes)}:${_two(seconds)}';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
  static String allExceptAllowed(List<String> apps) =>
      t.focus.allExceptAllowed(apps: UiStrings.list(apps));
  static String pausedFor(Duration total) =>
      t.focus.pausedFor(time: UiStrings.durationExact(total));
  static String machineSlept(Duration total) =>
      t.focus.machineSlept(time: UiStrings.durationExact(total));
  static String minuteAxis(Duration sinceStart) =>
      t.focus.minuteAxis(minutes: sinceStart.inMinutes);
  static String remainingLabel(Duration remaining) =>
      t.focus.remainingLabel(time: UiStrings.durationExact(remaining));

  // The header button while a session runs elsewhere
  static String headerRunning(String clock) =>
      t.focus.headerRunning(clock: clock);
  static String get headerPaused => t.focus.headerPaused;
  static String headerRunningLabel(Duration remaining) =>
      t.focus.headerRunningLabel(time: UiStrings.durationExact(remaining));

  // After a session
  static String get resultEyebrow => t.focus.resultEyebrow;
  static List<HeadlinePart> resultHeadline(Duration focused) => HeadlinePart.of(
    t.focus.resultHeadline(time: UiStrings.durationWords(focused)),
  );
  static String resultScore(int score) => t.focus.resultScore(score: score);
  static String get resultNoScore => t.focus.resultNoScore;
  static String get resultNoDistractions => t.focus.resultNoDistractions;
  static String get endedEarly => t.focus.endedEarly;
  static String endedBySleep(DateTime at) =>
      t.focus.endedBySleep(time: UiStrings.clock(at));
  static String reachedTarget(Duration target) =>
      t.focus.reachedTarget(length: UiStrings.durationWords(target));
  static String get backToDay => t.focus.backToDay;
  static String get newSession => t.focus.newSession;

  // The same, as a notice
  static String finishedTitle(FocusType type) =>
      t.focus.finishedTitle(type: UiStrings.focusType(type));
  static String finishedBody(Duration focused, int? score) {
    final time = UiStrings.durationWords(focused);
    return score == null
        ? t.focus.finishedBody(time: time)
        : t.focus.finishedBodyWithScore(time: time, score: score);
  }

  static String stoppedTitle(FocusType type) =>
      t.focus.stoppedTitle(type: UiStrings.focusType(type));

  // Planned sessions
  static String get today => t.focus.today;
  static String get tomorrow => t.focus.tomorrow;
  static String get edit => t.focus.edit;
  static String get delete => t.focus.delete;
  static String get save => t.focus.save;
  static String get cancel => t.focus.cancel;
  static String get planTitle => t.focus.planTitle;
  static String get planTimeLabel => t.focus.planTimeLabel;
  static String get earlier15 => t.focus.earlier15;
  static String get later15 => t.focus.later15;
  static String get timeFieldLabel => t.focus.timeFieldLabel;
  static String get timeInvalid => t.focus.timeInvalid;
  static String get timeInPast => t.focus.timeInPast;
  static String get planSaved => t.focus.planSaved;

  static String planLine(
    FocusType type,
    DateTime startAt,
    Duration length, {
    required bool isToday,
  }) => (isToday ? t.focus.planToday : t.focus.planTomorrow)(
    type: UiStrings.focusType(type),
    time: UiStrings.clock(startAt),
    length: UiStrings.durationWords(length),
  );

  /// The same after "Sắp tới: ", with the type marked.
  static String upcoming(
    FocusType type,
    DateTime startAt,
    Duration length, {
    required bool isToday,
  }) => (isToday ? t.focus.upcomingToday : t.focus.upcomingTomorrow)(
    type: UiStrings.focusType(type),
    time: UiStrings.clock(startAt),
    length: UiStrings.durationWords(length),
  );
  static String editOf(String planLine) => t.focus.editOf(plan: planLine);
  static String deleteOf(String planLine) => t.focus.deleteOf(plan: planLine);

  // The offer when a planned session comes due
  static String planDueTitle(FocusType type) =>
      t.focus.planDueTitle(type: UiStrings.focusType(type));
  static String get planDueBody => t.focus.planDueBody;
  static String planDueBanner(FocusType type, DateTime startAt) =>
      t.focus.planDueBanner(
        type: UiStrings.focusType(type),
        time: UiStrings.clock(startAt),
      );
  static String startPlanned(FocusType type) =>
      t.focus.startPlanned(type: UiStrings.focusType(type));
  static String get skipPlanned => t.focus.skipPlanned;
}
