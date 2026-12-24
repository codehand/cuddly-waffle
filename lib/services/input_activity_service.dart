import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/input_activity.dart';
import 'app_clock.dart';
import 'storage_service.dart';

/// The app the tracker is recording right now: the name as the usage records
/// have it, and the bundle path when it is known.
typedef FrontApp = ({String name, String? path});

/// One reading of the system event counters, about a second after the one
/// before: raw running totals, and the bundle path of the app that was in
/// front since the previous reading.
///
/// The totals are numbers of events only. Nothing in a sample can say which
/// key was pressed.
class InputSample {
  const InputSample({
    required this.time,
    required this.appPath,
    this.locked = false,
    this.keyDown = 0,
    this.leftMouseDown = 0,
    this.rightMouseDown = 0,
    this.otherMouseDown = 0,
    this.mouseMoved = 0,
    this.leftMouseDragged = 0,
    this.rightMouseDragged = 0,
    this.scrollWheel = 0,
  });

  final DateTime time;

  /// Null when macOS reported no frontmost app.
  final String? appPath;

  /// Whether the screen was locked when this sample was taken. The polls
  /// only see the lock seconds later, so without this a password typed just
  /// before unlocking could be counted.
  final bool locked;

  final int keyDown;
  final int leftMouseDown;
  final int rightMouseDown;
  final int otherMouseDown;
  final int mouseMoved;
  final int leftMouseDragged;
  final int rightMouseDragged;
  final int scrollWheel;
}

/// Hands over the samples gathered since the last call, oldest first.
/// The native sampler by default; replaceable in tests.
typedef InputSampleSource = Future<List<InputSample>> Function();

/// Counts key presses, mouse clicks and the time the keyboard and the mouse
/// were used, per app, day and five-minute block.
///
/// macos/Runner/InputActivitySampler.swift reads the system-wide event
/// counters once a second and remembers which app was in front. [collect]
/// takes those samples in batches — the tracker calls it after every poll —
/// and turns them into [DayInput] per day, written to storage about once a
/// minute. Nothing is counted while the tracker is not recording: locked,
/// asleep, away, or without permission.
class InputActivityService {
  static InputActivityService? _instance;
  static InputActivityService get instance =>
      _instance ??= InputActivityService._();

  /// Puts [service] in the place of the real one; null brings a new real one.
  @visibleForTesting
  static void useForTesting(InputActivityService? service) =>
      _instance = service;

  InputActivityService._()
    : _source = _takeFromChannel,
      _now = AppClock.now;

  /// Lets tests stand in for the native sampler and the clock.
  @visibleForTesting
  InputActivityService.forTesting({
    required InputSampleSource source,
    DateTime Function()? now,
  }) : _source = source,
       _now = now ?? AppClock.now;

  final InputSampleSource _source;
  final DateTime Function() _now;
  final StorageService _storage = StorageService.instance;

  /// Channel served by macos/Runner/InputActivitySampler.swift.
  @visibleForTesting
  static const MethodChannel channel = MethodChannel('brainrot/input_activity');

  /// Two events of the same kind in the same app at most this far apart
  /// count as continuous use.
  static const Duration maxBridgedPause = Duration(seconds: 3);

  /// A sample older than this at the time of [collect] is dropped: the polls
  /// stalled (sleep, for example), so nobody can vouch for that time.
  static const Duration maxSampleAge = Duration(seconds: 15);

  /// Two neighbouring samples further apart than this mean the sampler was
  /// paused; the gap only moves the baseline and is never credited.
  static const Duration maxCreditedSpan = Duration(seconds: 5);

  /// Changed days are written to storage about this often. A crash loses
  /// about a minute, never a day.
  static const Duration flushInterval = Duration(minutes: 1);

  /// Days are stored under this prefix and a yyyy-mm-dd date, for example
  /// `input_activity_2026-12-23`. Keep it in step with
  /// RecordedData.inputActivityPrefix in lib/ui/recorded_data.dart.
  static const String keyPrefix = 'input_activity_';

  /// Kept for 30 days, like the usage records.
  static const int keptDays = 30;

  static Future<List<InputSample>> _takeFromChannel() async {
    final result = await channel.invokeMethod<List<Object?>>('takeSamples');
    if (result == null) return const [];
    return [
      for (final raw in result)
        if (raw is Map)
          InputSample(
            time: DateTime.fromMillisecondsSinceEpoch(
              (raw['t'] as num?)?.toInt() ?? 0,
            ),
            appPath: raw['app'] as String?,
            locked: raw['lk'] == true,
            keyDown: (raw['k'] as num?)?.toInt() ?? 0,
            leftMouseDown: (raw['l'] as num?)?.toInt() ?? 0,
            rightMouseDown: (raw['r'] as num?)?.toInt() ?? 0,
            otherMouseDown: (raw['o'] as num?)?.toInt() ?? 0,
            mouseMoved: (raw['m'] as num?)?.toInt() ?? 0,
            leftMouseDragged: (raw['dl'] as num?)?.toInt() ?? 0,
            rightMouseDragged: (raw['dr'] as num?)?.toInt() ?? 0,
            scrollWheel: (raw['s'] as num?)?.toInt() ?? 0,
          ),
    ];
  }

  /// The days being accumulated in memory: always today once something was
  /// collected, and the day before until it is flushed after midnight. Each
  /// holds the whole day: stored data is loaded in before accumulation.
  final Map<DateTime, Map<String, Map<int, InputTotals>>> _unsaved = {};
  final Set<DateTime> _dirty = {};

  /// Parsed stored days; null marks a day that is stored but damaged.
  final Map<DateTime, DayInput?> _cache = {};

  /// The last processed sample: the baseline for the next deltas.
  InputSample? _previous;

  /// Where the last credited use of each kind ended, for bridging pauses.
  ({String app, DateTime end})? _lastKeyboard;
  ({String app, DateTime end})? _lastMouse;

  /// The app of the last counted span. Another app in front, even without
  /// events, ends every pause: nothing is bridged across it.
  String? _lastSpanApp;

  /// Bundle path to the name the usage records use, learned from the tracker.
  final Map<String, String> _namesByPath = {};

  DateTime? _lastFlush;
  DateTime? _lastRetentionDay;

  /// Collecting, flushing and deleting run strictly one after the other.
  /// A delete in the middle of a collect or flush could otherwise lose the
  /// race: the day it just removed would be read back from storage and
  /// written again at the next flush.
  Future<void> _queue = Future.value();

  Future<T> _oneAfterTheOther<T>(Future<T> Function() work) {
    final run = _queue.then((_) => work());
    _queue = run.then((_) {}, onError: (_) {});
    return run;
  }

  /// Takes the native samples gathered since the last call and credits them
  /// to days, apps and blocks. [front] is the app the tracker is recording,
  /// or null while nothing may be counted (locked, asleep, away, unknown,
  /// permission missing, tracking off).
  ///
  /// The tracker calls this after every poll; anyone else only in tests.
  Future<void> collect({FrontApp? front}) =>
      _oneAfterTheOther(() => _collect(front));

  Future<void> _collect(FrontApp? front) async {
    List<InputSample> samples;
    try {
      samples = await _source();
    } catch (e) {
      // Old native build or a broken channel: no samples means no data,
      // and the day is left without one rather than shown as zero.
      return;
    }
    final now = _now();
    final frontPath = front?.path;
    if (front != null && frontPath != null) {
      _namesByPath[frontPath] = front.name;
    }
    for (final sample in samples) {
      await _process(sample, front, now);
    }
    if (front != null) {
      // The day exists from now on, even with no activity: its zeros are
      // real, unlike a day with no data at all.
      await _ensureDay(startOfInputDay(now));
    }
    await _removeOldDaysOnce(now);
    await _flushIfDue(now);
  }

  Future<void> _process(InputSample sample, FrontApp? front, DateTime now) async {
    final previous = _previous;
    _previous = sample;
    if (previous == null) return;
    final span = sample.time.difference(previous.time);
    if (span <= Duration.zero) return;

    // The counters are 32-bit and can restart. A total lower than the last
    // one only sets a new baseline; it never becomes a huge or negative
    // difference.
    int delta(int current, int last) => current >= last ? current - last : 0;
    final keys = delta(sample.keyDown, previous.keyDown);
    final clicks =
        delta(sample.leftMouseDown, previous.leftMouseDown) +
        delta(sample.rightMouseDown, previous.rightMouseDown) +
        delta(sample.otherMouseDown, previous.otherMouseDown);
    final mouseEvents =
        clicks +
        delta(sample.mouseMoved, previous.mouseMoved) +
        delta(sample.leftMouseDragged, previous.leftMouseDragged) +
        delta(sample.rightMouseDragged, previous.rightMouseDragged) +
        delta(sample.scrollWheel, previous.scrollWheel);

    final creditable =
        front != null &&
        sample.appPath != null &&
        // The polls learn of a lock seconds late; the sample knows at once.
        // A password typed just before unlocking must never be counted, so
        // the lock screen's own process does not count either.
        !sample.locked &&
        !_isLockScreen(sample.appPath!) &&
        now.difference(sample.time) <= maxSampleAge &&
        span <= maxCreditedSpan;
    if (!creditable) {
      // Whatever happened in this span cannot be counted, so nothing may be
      // bridged across it either: a pause around a lock stays a pause.
      _lastKeyboard = null;
      _lastMouse = null;
      _lastSpanApp = null;
      return;
    }

    final app = _nameFor(sample.appPath!, front);
    if (app != _lastSpanApp) {
      // Another app was in front in between, with or without events: typing
      // before and after it is two stretches, never one.
      _lastKeyboard = null;
      _lastMouse = null;
      _lastSpanApp = app;
    }
    if (keys > 0 || clicks > 0) {
      await _creditCounts(app, previous.time, keys: keys, clicks: clicks);
    }
    if (keys > 0) {
      _lastKeyboard = await _creditTime(
        app,
        previous.time,
        sample.time,
        last: _lastKeyboard,
        kind: _Kind.keyboard,
      );
    }
    if (mouseEvents > 0) {
      _lastMouse = await _creditTime(
        app,
        previous.time,
        sample.time,
        last: _lastMouse,
        kind: _Kind.mouse,
      );
    }
  }

  /// Whether [path] is the lock screen's own process. What macOS reports as
  /// frontmost while locked was not tried on a real lock; the per-sample
  /// locked flag is the main guard and this is the second.
  static bool _isLockScreen(String path) => path.endsWith('/loginwindow.app');

  /// The name the usage records would use for [path]: what the tracker calls
  /// the app when it is the one being recorded, else a learned pair, else the
  /// file name, which is how the records name an app whose path lookup
  /// failed.
  String _nameFor(String path, FrontApp front) {
    if (front.path == path) return front.name;
    final learned = _namesByPath[path];
    if (learned != null) return learned;
    final file = path.split('/').last;
    return file.endsWith('.app')
        ? file.substring(0, file.length - 4)
        : file;
  }

  /// Key presses and clicks belong to the block in which the span of their
  /// sample began.
  Future<void> _creditCounts(
    String app,
    DateTime at, {
    required int keys,
    required int clicks,
  }) async {
    final day = startOfInputDay(at);
    final blocks = await _blocksOf(day, app);
    final index = _blockIndex(day, at);
    blocks[index] =
        (blocks[index] ?? InputTotals.zero) +
        InputTotals(keyPresses: keys, mouseClicks: clicks);
    _dirty.add(day);
  }

  /// Credits [from] to [to] as used time, reaching back over a pause of up
  /// to [maxBridgedPause] since the last use of the same kind in the same
  /// app. Split at block edges, and so at midnight.
  Future<({String app, DateTime end})> _creditTime(
    String app,
    DateTime from,
    DateTime to, {
    required ({String app, DateTime end})? last,
    required _Kind kind,
  }) async {
    var start = from;
    if (last != null && last.app == app) {
      final pause = from.difference(last.end);
      if (pause > Duration.zero && pause <= maxBridgedPause) {
        start = last.end;
      } else if (pause <= Duration.zero) {
        start = last.end.isAfter(from) ? last.end : from;
      }
    }

    var cursor = start;
    while (cursor.isBefore(to)) {
      final day = startOfInputDay(cursor);
      final index = _blockIndex(day, cursor);
      final blockEnd = day.add(inputBlockLength * (index + 1));
      final pieceEnd = blockEnd.isBefore(to) ? blockEnd : to;
      if (!pieceEnd.isAfter(cursor)) break;
      final time = pieceEnd.difference(cursor);
      final blocks = await _blocksOf(day, app);
      blocks[index] =
          (blocks[index] ?? InputTotals.zero) +
          (kind == _Kind.keyboard
              ? InputTotals(keyboardTime: time)
              : InputTotals(mouseTime: time));
      _dirty.add(day);
      cursor = pieceEnd;
    }
    return (app: app, end: to);
  }

  int _blockIndex(DateTime day, DateTime time) =>
      time.difference(day).inMicroseconds ~/ inputBlockLength.inMicroseconds;

  Future<Map<int, InputTotals>> _blocksOf(DateTime day, String app) async {
    final apps = await _ensureDay(day);
    return apps.putIfAbsent(app, () => {});
  }

  /// The in-memory data of [day], loading what is stored the first time, so
  /// that a restart in the middle of a day goes on where the app left off.
  Future<Map<String, Map<int, InputTotals>>> _ensureDay(DateTime day) async {
    final loaded = _unsaved[day];
    if (loaded != null) return loaded;
    final apps = <String, Map<int, InputTotals>>{};
    final stored = await _read(day);
    if (stored != null) {
      for (final app in stored.appNames) {
        apps[app] = Map.of(stored.blocksOf(app));
      }
    } else {
      // Not stored yet (or damaged): write the day at the next flush even
      // when it stays empty, so that no data and zero stay apart.
      _dirty.add(day);
    }
    _unsaved[day] = apps;
    return apps;
  }

  /// Midnight at the start of the day [time] belongs to.
  static DateTime startOfInputDay(DateTime time) =>
      DateTime(time.year, time.month, time.day);

  // Reading

  /// The storage key of [day].
  static String keyOf(DateTime day) =>
      '$keyPrefix${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  /// The day of a storage key, or null for keys of other things.
  static DateTime? dayOfKey(String key) {
    if (!key.startsWith(keyPrefix)) return null;
    final date = DateTime.tryParse(key.substring(keyPrefix.length));
    if (date == null) return null;
    return DateTime(date.year, date.month, date.day);
  }

  /// What is stored for [day]; null when there is nothing, or the stored
  /// value is damaged. Damage only costs that day, never stops the app.
  Future<DayInput?> _read(DateTime day) async {
    if (_cache.containsKey(day)) return _cache[day];
    DayInput? input;
    try {
      final stored = await _storage.getData(keyOf(day));
      if (stored != null) input = DayInput.fromJson(day, stored);
    } catch (e) {
      debugPrint('Stored input activity of $day is damaged: $e');
    }
    _cache[day] = input;
    return input;
  }

  /// Every day with input data, the ones in memory as they are right now.
  /// Days without a value have no data, which is not the same as zero.
  Future<Map<DateTime, DayInput>> readAll() async {
    final days = <DateTime, DayInput>{};
    for (final key in await _storage.getKeys()) {
      final day = dayOfKey(key);
      if (day == null) continue;
      final input = await _read(day);
      if (input != null) days[day] = input;
    }
    for (final MapEntry(key: day, value: apps) in _unsaved.entries) {
      days[day] = _snapshot(day, apps);
    }
    return days;
  }

  DayInput _snapshot(DateTime day, Map<String, Map<int, InputTotals>> apps) =>
      DayInput(day, {
        for (final MapEntry(key: app, value: blocks) in apps.entries)
          app: Map.of(blocks),
      });

  // Writing

  Future<void> _flushIfDue(DateTime now) async {
    if (_dirty.isEmpty) return;
    final today = startOfInputDay(now);
    final crossedMidnight = _dirty.any((day) => day != today);
    final lastFlush = _lastFlush;
    if (!crossedMidnight &&
        lastFlush != null &&
        now.difference(lastFlush) < flushInterval) {
      return;
    }
    await _flush(now);
  }

  Future<void> _flush(DateTime now) async {
    _lastFlush = now;
    final today = startOfInputDay(now);
    for (final day in _dirty.toList()) {
      final apps = _unsaved[day];
      if (apps == null) {
        _dirty.remove(day);
        continue;
      }
      final snapshot = _snapshot(day, apps);
      try {
        await _storage.saveData(keyOf(day), snapshot.toJson());
      } catch (e) {
        debugPrint('Saving input activity of $day failed: $e');
        continue;
      }
      _dirty.remove(day);
      _cache[day] = snapshot;
      // A finished day stays only in storage; today goes on accumulating.
      if (day != today) _unsaved.remove(day);
    }
  }

  /// How long [flushBeforeQuit] waits for the native samples.
  static const Duration quitSampleLimit = Duration(milliseconds: 500);

  /// Takes the samples that are still waiting, credited like in [collect],
  /// and writes everything that has changed; for quitting. Callers put a
  /// time limit on it, quitting must never hang.
  Future<void> flushBeforeQuit({FrontApp? front}) async {
    try {
      await collect(front: front).timeout(quitSampleLimit);
    } catch (e) {
      debugPrint('The last input samples are lost: $e');
    }
    // Not through the queue: a collect that hangs would hold back what is
    // already added up. A delete cannot be undone by this, because it
    // forgets everything in memory first.
    await _flush(_now());
  }

  /// Forgets everything gathered in memory and removes every stored day, as
  /// one step of the queue: a collect or flush under way finishes first, and
  /// nothing read before the delete can be written back after it. For
  /// deleting all recorded data; see RecordedData.
  Future<void> deleteAll() => _oneAfterTheOther(() async {
    _unsaved.clear();
    _dirty.clear();
    _cache.clear();
    _lastKeyboard = null;
    _lastMouse = null;
    _lastSpanApp = null;
    for (final key in await _storage.getKeys()) {
      if (key.startsWith(keyPrefix)) {
        await _storage.removeData(key);
      }
    }
  });

  /// Removes stored days older than [keptDays], once per day.
  Future<void> _removeOldDaysOnce(DateTime now) async {
    final today = startOfInputDay(now);
    if (_lastRetentionDay == today) return;
    _lastRetentionDay = today;
    final cutoff = now.subtract(const Duration(days: keptDays));
    for (final key in await _storage.getKeys()) {
      final day = dayOfKey(key);
      if (day == null || day.isAfter(cutoff)) continue;
      await _storage.removeData(key);
      _cache.remove(day);
      _unsaved.remove(day);
      _dirty.remove(day);
    }
  }
}

enum _Kind { keyboard, mouse }
