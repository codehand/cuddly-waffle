/// How much the keyboard and the mouse were used, per day, app and five-minute
/// block.
///
/// Only numbers of events and time with events: nothing here can say which
/// key was pressed or where the mouse went. Pure values without Flutter
/// imports, stored as one JSON value per day.
library;

/// Blocks have the length of the strip's steps in lib/ui/day_model.dart.
const Duration inputBlockLength = Duration(minutes: 5);

/// Key presses, mouse clicks, and the time they were made in.
///
/// Keyboard and mouse time overlap when both were used in the same second;
/// they must never be added up as if they did not.
class InputTotals {
  const InputTotals({
    this.keyPresses = 0,
    this.mouseClicks = 0,
    this.keyboardTime = Duration.zero,
    this.mouseTime = Duration.zero,
  });

  static const InputTotals zero = InputTotals();

  /// Number of keys pressed. Which keys is never known.
  final int keyPresses;

  /// Left, right and other mouse buttons together.
  final int mouseClicks;

  /// Time with typing, counting short pauses between presses.
  final Duration keyboardTime;

  /// Time with clicks, movement, dragging or scrolling, counted the same way.
  final Duration mouseTime;

  bool get isEmpty =>
      keyPresses == 0 &&
      mouseClicks == 0 &&
      keyboardTime == Duration.zero &&
      mouseTime == Duration.zero;

  InputTotals operator +(InputTotals other) => InputTotals(
    keyPresses: keyPresses + other.keyPresses,
    mouseClicks: mouseClicks + other.mouseClicks,
    keyboardTime: keyboardTime + other.keyboardTime,
    mouseTime: mouseTime + other.mouseTime,
  );

  @override
  bool operator ==(Object other) =>
      other is InputTotals &&
      other.keyPresses == keyPresses &&
      other.mouseClicks == mouseClicks &&
      other.keyboardTime == keyboardTime &&
      other.mouseTime == mouseTime;

  @override
  int get hashCode =>
      Object.hash(keyPresses, mouseClicks, keyboardTime, mouseTime);

  @override
  String toString() =>
      'InputTotals($keyPresses keys, $mouseClicks clicks, '
      'keyboard ${keyboardTime.inSeconds}s, mouse ${mouseTime.inSeconds}s)';
}

/// The keyboard and mouse use of one day: app name to block index to totals.
///
/// Block [index] covers the five minutes from `day + index * 5 minutes`. The
/// app names are the ones in the usage records, so the two join up.
class DayInput {
  DayInput(this.day, Map<String, Map<int, InputTotals>> apps) : _apps = apps;

  /// Midnight at the start of the day.
  final DateTime day;

  final Map<String, Map<int, InputTotals>> _apps;

  /// No activity at all; still worth storing, so that a day with none is
  /// different from a day that has no data.
  bool get isEmpty => _apps.values.every(
    (blocks) => blocks.values.every((totals) => totals.isEmpty),
  );

  Iterable<String> get appNames => _apps.keys;

  /// When block [index] of [day] starts.
  DateTime blockStart(int index) => day.add(inputBlockLength * index);

  /// The blocks of one app with their activity; empty for an unknown app.
  Map<int, InputTotals> blocksOf(String appName) =>
      Map.unmodifiable(_apps[appName] ?? const {});

  /// The whole day of one app; [InputTotals.zero] for an unknown app.
  InputTotals ofApp(String appName) {
    final blocks = _apps[appName];
    if (blocks == null) return InputTotals.zero;
    return blocks.values.fold(InputTotals.zero, (sum, totals) => sum + totals);
  }

  /// The whole day over all apps.
  InputTotals get total => _apps.keys.fold(
    InputTotals.zero,
    (sum, appName) => sum + ofApp(appName),
  );

  /// Everything in blocks that touch [start] to [end], over all apps or for
  /// one. Blocks are not split: the span is expected to lie on block edges,
  /// as the strip's blocks do.
  InputTotals within(DateTime start, DateTime end, {String? appName}) {
    var sum = InputTotals.zero;
    for (final MapEntry(key: app, value: blocks) in _apps.entries) {
      if (appName != null && app != appName) continue;
      for (final MapEntry(key: index, value: totals) in blocks.entries) {
        final blockFrom = blockStart(index);
        final blockTo = blockFrom.add(inputBlockLength);
        if (blockFrom.isBefore(end) && blockTo.isAfter(start)) {
          sum += totals;
        }
      }
    }
    return sum;
  }

  /// As stored: `{"v": 1, "apps": {name: {block: [keys, clicks, keyboard ms,
  /// mouse ms]}}}`.
  Map<String, Object?> toJson() => {
    'v': 1,
    'apps': {
      for (final MapEntry(key: app, value: blocks) in _apps.entries)
        app: {
          for (final MapEntry(key: index, value: totals) in blocks.entries)
            '$index': [
              totals.keyPresses,
              totals.mouseClicks,
              totals.keyboardTime.inMilliseconds,
              totals.mouseTime.inMilliseconds,
            ],
        },
    },
  };

  /// Throws [FormatException] when [json] is not a stored day. The caller
  /// treats that as a day without data: damaged data must not stop the app.
  factory DayInput.fromJson(DateTime day, Object? json) {
    if (json is! Map || json['apps'] is! Map) {
      throw const FormatException('Not a stored day of input activity');
    }
    final apps = <String, Map<int, InputTotals>>{};
    for (final MapEntry(:key, :value) in (json['apps'] as Map).entries) {
      if (key is! String || value is! Map) {
        throw const FormatException('Not an app of input activity');
      }
      final blocks = <int, InputTotals>{};
      for (final MapEntry(key: index, value: numbers) in value.entries) {
        final block = int.tryParse('$index');
        if (block == null || numbers is! List || numbers.length < 4) {
          throw const FormatException('Not a block of input activity');
        }
        final [keys, clicks, keyboardMs, mouseMs] = [
          for (final number in numbers.take(4))
            number is num ? number.toInt() : throw const FormatException(),
        ];
        blocks[block] = InputTotals(
          keyPresses: keys,
          mouseClicks: clicks,
          keyboardTime: Duration(milliseconds: keyboardMs),
          mouseTime: Duration(milliseconds: mouseMs),
        );
      }
      apps[key] = blocks;
    }
    return DayInput(day, apps);
  }

  /// Whether both days would look the same. Totals only ever grow, so equal
  /// totals per app mean nothing changed.
  bool looksLike(DayInput other) {
    if (day != other.day || _apps.length != other._apps.length) return false;
    for (final app in _apps.keys) {
      if (!other._apps.containsKey(app) || ofApp(app) != other.ofApp(app)) {
        return false;
      }
    }
    return true;
  }
}
