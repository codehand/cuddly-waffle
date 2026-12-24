import '../i18n/language.dart';
import '../i18n/strings.g.dart';
import 'headline.dart';
import 'history_model.dart';
import 'ui_strings.dart';

/// Text of the Week and Month views and of past days.
abstract final class HistoryStrings {
  // Moving between days and months
  static String get previousDay => t.history.previousDay;
  static String get nextDay => t.history.nextDay;
  static String get today => t.history.today;
  static String get previousMonth => t.history.previousMonth;
  static String get nextMonth => t.history.nextMonth;
  static String get thisMonth => t.history.thisMonth;

  /// The date, with the year when it is not [now]'s.
  static String date(DateTime day, DateTime now) => day.year == now.year
      ? UiStrings.date(day)
      : Language.instance.formatDate(t.format.datePatternWithYear, day);

  /// Every weekday in every month, for a place that no date is too wide for.
  static List<String> get longDates =>
      _longDates[Language.instance.current] ??= [
        for (var month = 1; month <= 12; month++)
          for (var day = 21; day < 28; day++)
            UiStrings.date(DateTime(2026, month, day)),
      ];
  static final Map<UiLanguage, List<String>> _longDates = {};

  // Past days

  /// "Hôm qua bạn dành 4 giờ cho công việc, trong 6 giờ dùng máy."
  static List<HeadlinePart> pastDaySentence(
    DateTime day,
    DateTime today, {
    required Duration? work,
    required Duration? total,
  }) {
    if (work == null && total == null) {
      return HeadlinePart.of(t.history.onlyScoreLeft);
    }
    final workWords = UiStrings.durationWords(work ?? Duration.zero);
    final totalWords = UiStrings.durationWords(total ?? Duration.zero);
    final isYesterday = day == DateTime(today.year, today.month, today.day - 1);
    final yesterday = t.history.yesterday;
    final thatDay = t.history.thatDay;
    return HeadlinePart.of(switch ((work, total)) {
      (null, _) => (isYesterday ? yesterday.total : thatDay.total)(
        total: totalWords,
      ),
      (Duration.zero, null) => isYesterday ? yesterday.noWork : thatDay.noWork,
      (_, null) => (isYesterday ? yesterday.work : thatDay.work)(
        work: workWords,
      ),
      (Duration.zero, _) =>
        (isYesterday ? yesterday.noWorkButTotal : thatDay.noWorkButTotal)(
          total: totalWords,
        ),
      _ => (isYesterday ? yesterday.workAndTotal : thatDay.workAndTotal)(
        work: workWords,
        total: totalWords,
      ),
    });
  }

  static List<HeadlinePart> get nothingKnown =>
      HeadlinePart.of(t.history.nothingKnown);

  static String get storedTitle => t.history.storedTitle;
  static String get storedReason => t.history.storedReason(
    n: recordDays,
    count: UiStrings.number(recordDays),
  );
  static String get workUnknown => t.history.workUnknown;
  static String get screenTime => t.history.screenTime;

  // Week
  static String get lastSevenDays => t.history.lastSevenDays;
  static String get workColumn => t.history.workColumn;
  static String get scoreColumn => t.history.scoreColumn;
  static String get noDetails => t.history.noDetails;
  static String get averageScore => t.history.averageScore;

  /// "T5 17", or "Hôm nay".
  static String weekRow(DateTime day, DateTime today) =>
      day == today ? HistoryStrings.today : weekRowOf(weekday(day), day.day);
  static String weekRowOf(String weekday, int day) =>
      t.history.weekRow(weekday: weekday, day: day);

  static String weekday(DateTime day) => weekdays[day.weekday - 1];
  static List<String> get weekdays => t.format.shortWeekdays;

  static List<HeadlinePart> weekSentence(PeakHours? peak, DaysTotal total) =>
      HeadlinePart.of(
        peak != null
            ? t.history.weekPeak(
                start: peak.start,
                end: peak.end,
                share: (peak.share * 100).round(),
              )
            : total.work > Duration.zero
            ? t.history.weekWork(work: UiStrings.durationWords(total.work))
            : total.total > Duration.zero
            ? t.history.weekNoWork
            : t.history.weekEmpty,
      );

  // Month
  static String month(DateTime month) =>
      Language.instance.formatDate(t.format.monthPattern, month);

  static List<String> allMonths(int year) => [
    for (var i = 1; i <= 12; i++) month(DateTime(year, i)),
  ];

  static List<HeadlinePart> monthSentence(
    DaysTotal total, {
    required bool isThisMonth,
  }) {
    if (total.daysWithWorkTime > 0) {
      final days = total.daysWithWorkTime;
      return HeadlinePart.of(
        (total.daysWithScoreOnly == 0
            ? t.history.monthWork
            : t.history.monthWorkOfSomeDays)(
          n: days,
          count: UiStrings.number(days),
          work: total.work.inHours < 10
              ? UiStrings.durationWords(total.work)
              : UiStrings.hoursOnly((total.work.inMinutes / 60).round()),
        ),
      );
    }
    if (total.averageScore case final score?) {
      return HeadlinePart.of(t.history.monthAverageScore(score: score));
    }
    return HeadlinePart.of(
      isThisMonth ? t.history.thisMonthEmpty : t.history.monthEmpty,
    );
  }

  static String score(int score) => t.history.score(score: score);

  /// Like [UiStrings.durationShort], with "0p" for none and "–" for unknown.
  static String shortTime(Duration? time) =>
      time == null ? '–' : UiStrings.durationShortOrZero(time);

  /// Under a month with days that have no strip any more.
  static String olderDays(DaysTotal total) => UiStrings.sentences([
    t.history.olderDays(n: recordDays, count: UiStrings.number(recordDays)),
    if (total.daysWithScoreOnly > 0)
      t.history.daysWithoutWorkTime(
        n: total.daysWithScoreOnly,
        count: UiStrings.number(total.daysWithScoreOnly),
      ),
  ]);

  // Tooltips and screen readers, for a row of the week or a cell of the month

  /// "Làm việc 5 giờ 20 phút", "Dùng máy 8 giờ", "Điểm sức khoẻ 71": as much
  /// as is known.
  static List<String> facts(DayFacts facts) => [
    if (facts.work case final work?)
      work == Duration.zero
          ? t.history.factNoWork
          : t.history.factWork(time: UiStrings.durationWords(work)),
    if (facts.total case final total?)
      t.history.factTotal(time: UiStrings.durationWords(total)),
    if (facts.score case final score?) t.history.factScore(score: score),
    if (!facts.hasData) t.history.factNothing,
  ];

  static String describe(DayFacts facts, DateTime today) => UiStrings.list([
    if (facts.day == today) HistoryStrings.today,
    date(facts.day, today),
    ...HistoryStrings.facts(facts),
  ]);
}
