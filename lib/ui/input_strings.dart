import '../i18n/strings.g.dart';
import '../models/input_activity.dart';
import 'ui_strings.dart';

/// Text for the keyboard and mouse figures of the Day view.
abstract final class InputStrings {
  static String opens(int times) =>
      t.input.opens(n: times, count: UiStrings.number(times));
  static String keyPresses(int keys) =>
      t.input.keyPresses(n: keys, count: UiStrings.number(keys));
  static String mouseClicks(int clicks) =>
      t.input.mouseClicks(n: clicks, count: UiStrings.number(clicks));
  static String typingTime(Duration time) =>
      t.input.typingTime(time: _time(time));
  static String mouseTime(Duration time) =>
      t.input.mouseTime(time: _time(time));

  /// Zero is a real number here, never "dưới 1 phút".
  static String _time(Duration time) => time == Duration.zero
      ? UiStrings.minutesOnly(0)
      : UiStrings.durationWords(time);

  static const String separator = ' · ';

  /// Under an opened app row: "Mở 12 lần · 3.482 phím · 1.208 lần bấm chuột ·
  /// gõ phím 42 phút · dùng chuột 1 giờ 5 phút".
  static String appDetails(int opened, InputTotals totals) => [
    opens(opened),
    keyPresses(totals.keyPresses),
    mouseClicks(totals.mouseClicks),
    typingTime(totals.keyboardTime),
    mouseTime(totals.mouseTime),
  ].join(separator);

  /// The same row on a day from before these figures were recorded. The
  /// opens still come from the usage records; the rest is unknown, which is
  /// never shown as zero.
  static String appDetailsUnknown(int opened) =>
      [opens(opened), noData].join(separator);

  static String get noData => t.input.noData;

  // The whole day, in the "Cả ngày" panel.
  static String dayCounts(int opened, InputTotals totals) => [
    _appOpens(opened),
    keyPresses(totals.keyPresses),
    mouseClicks(totals.mouseClicks),
  ].join(separator);
  static String dayTimes(InputTotals totals) => t.input.dayTimes(
    typing: _time(totals.keyboardTime),
    mouse: _time(totals.mouseTime),
  );
  static String dayCountsUnknown(int opened) =>
      [_appOpens(opened), noData].join(separator);

  static String _appOpens(int times) =>
      t.input.appOpens(n: times, count: UiStrings.number(times));

  /// The chosen block, short enough for one line beside the strip:
  /// "Mở 2 lần · 210 phím · 48 bấm · gõ 2p · chuột 3p."
  static String blockDetails(int opened, InputTotals totals) => _asSentence(
    [
      t.input.shortOpens(n: opened, count: UiStrings.number(opened)),
      keyPresses(totals.keyPresses),
      t.input.shortMouseClicks(
        n: totals.mouseClicks,
        count: UiStrings.number(totals.mouseClicks),
      ),
      t.input.shortTypingTime(time: _shortTime(totals.keyboardTime)),
      t.input.shortMouseTime(time: _shortTime(totals.mouseTime)),
    ].join(separator),
  );

  /// The same figures in full words, for screen readers.
  static String blockDetailsSpoken(int opened, InputTotals totals) =>
      _asSentence(appDetails(opened, totals));

  static String blockDetailsUnknown(int opened) =>
      _asSentence(appDetailsUnknown(opened));

  static String _asSentence(String facts) => t.input.asSentence(facts: facts);

  /// "9p" or "1h05"; zero is a real number here too.
  static String _shortTime(Duration time) =>
      UiStrings.durationShortOrZero(time);

  // What is counted, next to the tracking settings in App và quy tắc.
  static String get privacyLabel => t.input.privacyLabel;
  static String get privacyValue => t.input.privacyValue;
  static String get privacyMeaning => t.input.privacyMeaning;
}
