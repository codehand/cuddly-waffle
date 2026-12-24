import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../ui/background_model.dart';
import 'app_clock.dart';

/// Reads one sample of every process; null when the native side cannot.
typedef ProcessSampler = Future<List<ProcessSample>?> Function();

/// Watches the processes of the Mac about once a minute and keeps, per app
/// and day, how long it ran, the CPU time it used and the most memory it
/// held. The "Chạy ngầm" view and the line in the Day view show it.
///
/// Background time never touches the usage records, the health score or the
/// strip: it is only shown.
///
/// Days are kept as one small file each under Application Support, 30 days
/// like the usage records. shared_preferences would rewrite the whole store,
/// usage records and all, for every sample; see
/// docs/decisions/background-apps.md. A damaged file counts as no data and
/// is written over.
class BackgroundAppsService extends ChangeNotifier {
  static BackgroundAppsService? _instance;
  static BackgroundAppsService get instance =>
      _instance ??= BackgroundAppsService._();

  /// Puts [service] in the place of the real one; null brings a new real one.
  @visibleForTesting
  static void useForTesting(BackgroundAppsService? service) =>
      _instance = service;

  BackgroundAppsService._()
    : _sample = _sampleFromChannel,
      _now = AppClock.now,
      _resolveFolder = _folderFromChannel,
      _sampleOnTimer = true;

  /// Lets tests stand in for the native sampler, the clock and the folder.
  /// Without a timer: tests call [sampleNow] themselves.
  @visibleForTesting
  BackgroundAppsService.forTesting({
    ProcessSampler? sampler,
    DateTime Function()? now,
    Directory? folder,
  }) : _sample = sampler ?? (() async => null),
       _now = now ?? AppClock.now,
       _resolveFolder = (() async => folder?.path),
       _sampleOnTimer = false;

  /// Channel served by macos/Runner/BackgroundSampler.swift.
  @visibleForTesting
  static const MethodChannel channel = MethodChannel(
    'brainrot/background_apps',
  );

  static const Duration sampleInterval = Duration(minutes: 1);

  /// Days are kept as long as the usage records, MacOSAppTracker.clearOldData.
  static const int keptDays = 30;

  final ProcessSampler _sample;
  final DateTime Function() _now;
  final Future<String?> Function() _resolveFolder;
  final bool _sampleOnTimer;

  final BackgroundAccountant _accountant = BackgroundAccountant();
  Directory? _folder;
  Timer? _timer;
  bool _started = false;
  Future<void>? _sampling;
  DateTime? _lastPruned;

  /// Days read from disk; null marks a day that has no readable file, so a
  /// missing one is not read again and again.
  final Map<DateTime, BackgroundDay?> _read = {};

  /// The last sample, grouped; what the view's rows and processes come from.
  GroupedSample? get current => _current;
  GroupedSample? _current;

  /// False until a sample succeeded: an old native build, or not macOS.
  bool get available => _available;
  bool _available = false;

  /// True while the last attempt could read nothing, so the view can say
  /// that this build cannot show the list rather than read forever.
  bool get failed => _failed;
  bool _failed = false;

  /// Starts sampling. Without a native side it stays quiet and unavailable.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    final path = await _resolveFolder();
    if (!_started) return; // Stopped in the meantime.
    if (path != null) {
      try {
        _folder = Directory(path)..createSync(recursive: true);
        _loadInto(_accountant, startOfToday());
        _pruneOldDays();
      } catch (e) {
        debugPrint('Background folder failed: $e');
        _folder = null;
      }
    }
    if (_sampleOnTimer) {
      _timer = Timer.periodic(sampleInterval, (_) => sampleNow());
    }
    await sampleNow();
  }

  void stop() {
    _started = false;
    _timer?.cancel();
    _timer = null;
  }

  /// Counts the time since the last sample and stores it; for quitting.
  Future<void> flushBeforeQuit() async {
    if (_folder == null) return; // Nothing was ever stored.
    stop();
    await sampleNow();
  }

  DateTime startOfToday() {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Takes one sample now; the view calls this when it opens. Calls while
  /// one is running share it.
  Future<void> sampleNow() =>
      _sampling ??= _takeSample().whenComplete(() => _sampling = null);

  Future<void> _takeSample() async {
    try {
      final processes = await _sample();
      if (processes == null) {
        if (!_failed) {
          _failed = true;
          notifyListeners();
        }
        return;
      }
      final sample = GroupedSample.of(_now(), processes);
      final changed = _accountant.add(sample);
      _current = sample;
      _available = true;
      _failed = false;
      for (final day in changed) {
        _read[day] = _accountant.days[day];
        _writeDay(day);
      }
      if (_lastPruned != startOfToday()) _pruneOldDays();
      notifyListeners();
    } catch (e) {
      debugPrint('Background sample failed: $e');
    }
  }

  /// The day's background records: today and the stored days, null when
  /// nothing was recorded or the file is damaged.
  BackgroundDay? dayData(DateTime day) {
    final date = DateTime(day.year, day.month, day.day);
    final counted = _accountant.days[date];
    if (counted != null) return counted;
    if (_read.containsKey(date)) return _read[date];
    final read = _readDay(date);
    _read[date] = read;
    return read;
  }

  /// Deletes every recorded day, also what is only in memory, and starts
  /// counting afresh. RecordedData.delete calls it.
  Future<void> deleteRecorded() async {
    _accountant.forgetAll();
    _read.clear();
    _current = null;
    try {
      final folder = _folder;
      if (folder != null && folder.existsSync()) {
        for (final file in folder.listSync()) {
          if (file is File && file.path.endsWith('.json')) {
            file.deleteSync();
          }
        }
      }
    } catch (e) {
      debugPrint('Deleting background days failed: $e');
    }
    notifyListeners();
  }

  // One file per day. Writes are a few kilobytes once a minute, so they are
  // synchronous: no write can overlap another or the delete above.
  File _fileOf(DateTime day) => File(
    '${_folder!.path}/'
    '${day.year}-${_two(day.month)}-${_two(day.day)}.json',
  );

  static String _two(int value) => value.toString().padLeft(2, '0');

  void _writeDay(DateTime day) {
    final folder = _folder;
    final record = _accountant.days[day];
    if (folder == null || record == null) return;
    try {
      // Never in place: a crash in the middle of a write in place would
      // damage the day, and a damaged file counts as no data. The rename
      // replaces the old day whole.
      final file = _fileOf(day);
      File('${file.path}.tmp')
        ..writeAsStringSync(jsonEncode(record.toJson()))
        ..renameSync(file.path);
    } catch (e) {
      debugPrint('Writing background day failed: $e');
    }
  }

  BackgroundDay? _readDay(DateTime day) {
    final folder = _folder;
    if (folder == null) return null;
    try {
      final file = _fileOf(day);
      if (!file.existsSync()) return null;
      return BackgroundDay.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      );
    } catch (e) {
      // Damaged: no data for that day, and the next write replaces it.
      debugPrint('Background day of $day is unreadable: $e');
      return null;
    }
  }

  /// Picks today's stored file up again, so a restart continues the day
  /// instead of starting a second count.
  void _loadInto(BackgroundAccountant accountant, DateTime today) {
    final stored = _readDay(today);
    if (stored != null) accountant.days[today] = stored;
  }

  void _pruneOldDays() {
    final folder = _folder;
    if (folder == null) return;
    _lastPruned = startOfToday();
    final cutoff = _now().subtract(const Duration(days: keptDays));
    try {
      for (final file in folder.listSync()) {
        if (file is! File) continue;
        if (file.path.endsWith('.tmp')) {
          // Left over from a write that a crash cut short.
          file.deleteSync();
          continue;
        }
        if (!file.path.endsWith('.json')) continue;
        final name = file.path.substring(file.path.lastIndexOf('/') + 1);
        final day = DateTime.tryParse(name.replaceAll('.json', ''));
        if (day == null || day.isAfter(cutoff)) continue;
        file.deleteSync();
        _read.remove(day);
        _accountant.days.remove(day);
      }
    } catch (e) {
      debugPrint('Pruning background days failed: $e');
    }
  }

  static Future<List<ProcessSample>?> _sampleFromChannel() async {
    try {
      final result = await channel.invokeMethod<Map>('sample');
      final list = result?['processes'];
      if (list is! List) return null;
      return [
        for (final item in list)
          if (item is Map) ProcessSample.fromChannel(item),
      ];
    } catch (e) {
      // Old native build, another platform, or tests: nothing to show then.
      return null;
    }
  }

  static Future<String?> _folderFromChannel() async {
    try {
      final base = await channel.invokeMethod<String>('storageDirectory');
      return base == null ? null : '$base/background_apps';
    } catch (e) {
      return null;
    }
  }
}
