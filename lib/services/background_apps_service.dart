import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../ui/background_model.dart';
import '../ui/temperature_model.dart';
import 'app_clock.dart';

/// Reads one sample of every process; null when the native side cannot.
typedef ProcessSampler = Future<List<ProcessSample>?> Function();

/// Reads the temperature sensors and what macOS says about the heat; null
/// when the native side cannot.
typedef TemperatureReader = Future<TemperatureReading?> Function();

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
///
/// With every sample it also asks how hot the Mac is, and keeps the answers
/// of a day in a file of their own beside the day's; see
/// docs/decisions/temperature.md. The two never wait for each other.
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
      // To see on a Mac with known sensors what one without them shows.
      _readTemperature =
          Platform.environment['BRAINROT_TEMPERATURE_IN_WORDS'] == '1'
          ? _levelFromChannel
          : _temperatureFromChannel,
      _temperaturePatience = const Duration(seconds: 10),
      _now = AppClock.now,
      _resolveFolder = _folderFromChannel,
      _sampleOnTimer = true;

  /// Lets tests stand in for the native sampler, the sensors, the clock and
  /// the folder. Without a timer: tests call [sampleNow] themselves.
  @visibleForTesting
  BackgroundAppsService.forTesting({
    ProcessSampler? sampler,
    TemperatureReader? temperature,
    Duration temperaturePatience = const Duration(seconds: 10),
    DateTime Function()? now,
    Directory? folder,
  }) : _sample = sampler ?? (() async => null),
       _readTemperature = temperature ?? (() async => null),
       _temperaturePatience = temperaturePatience,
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
  final TemperatureReader _readTemperature;

  /// How long a reading of the temperature may be out before the next one
  /// that is due gives it up. A reading takes about 60 ms.
  final Duration _temperaturePatience;
  final DateTime Function() _now;
  final Future<String?> Function() _resolveFolder;
  final bool _sampleOnTimer;

  final BackgroundAccountant _accountant = BackgroundAccountant();
  Directory? _folder;
  Timer? _timer;
  bool _started = false;
  Future<void>? _sampling;
  Future<void>? _measuring;
  DateTime? _measuringSince;

  /// Counts the readings of the temperature. Only the answer to the last
  /// one counts; whatever an earlier one still says is void.
  int _reading = 0;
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

  /// The temperature days in memory; null marks a day without a readable
  /// file, like [_read].
  final Map<DateTime, TemperatureDay?> _temperatures = {};

  /// What the last reading of the temperature said. Null until one said
  /// something, and again when the last one said nothing: an old number
  /// must not stand there as if it were the present.
  TemperatureSample? get temperatureNow => _temperatureNow;
  TemperatureSample? _temperatureNow;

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
        _loadTemperatures();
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
  /// The temperature is not asked again: quitting waits for nothing that is
  /// only shown.
  Future<void> flushBeforeQuit() async {
    if (_folder == null) return; // Nothing was ever stored.
    stop();
    await _sampleProcesses();
  }

  DateTime startOfToday() {
    final now = _now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Takes one sample now, of the processes and of the temperature; the
  /// view calls this when it opens. Calls while one is running share it.
  ///
  /// The two are asked side by side and counted each as soon as it is back,
  /// so a slow reading of the sensors never holds up the processes. What
  /// comes back here is done when both are; the app itself waits for it
  /// nowhere, since a native side may never answer.
  Future<void> sampleNow() =>
      Future.wait([_sampleTemperature(), _sampleProcesses()]);

  Future<void> _sampleProcesses() =>
      _sampling ??= _takeSample().whenComplete(() => _sampling = null);

  Future<void> _sampleTemperature() {
    final out = _measuring;
    final since = _measuringSince;
    if (out != null &&
        since != null &&
        _now().difference(since).abs() < _temperaturePatience) {
      return out; // Asked a moment ago: calls share it.
    }
    // None is out, or one has been out for too long and is given up: the
    // minute it was for goes without a temperature, and the number of the
    // reading before it no longer stands for the present. No timer does
    // this, only the next reading that is due.
    final reading = ++_reading;
    if (out != null && _temperatureNow != null) {
      _temperatureNow = null;
      // Not this instant: a view may be building while it asks.
      scheduleMicrotask(notifyListeners);
    }
    _measuringSince = _now();
    return _measuring = _takeTemperature(reading).whenComplete(() {
      if (reading != _reading) return;
      _measuring = null;
      _measuringSince = null;
    });
  }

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

  /// One reading of the sensors and of what macOS says, kept with its day.
  /// A reading that fails, is given up or says nothing leaves a gap: the
  /// minute simply has no temperature.
  Future<void> _takeTemperature(int reading) async {
    TemperatureSample? sample;
    try {
      final answer = await _readTemperature();
      if (reading != _reading) return; // Given up; a later one counts.
      if (answer != null) {
        final taken = TemperatureSample(
          time: _now(),
          celsius: processorTemperature(answer.sensors),
          level: answer.level,
        );
        if (!taken.saysNothing) sample = taken;
      }
    } catch (e) {
      debugPrint('Temperature reading failed: $e');
      if (reading != _reading) return;
    }
    if (sample == null && _temperatureNow == null) return;
    _temperatureNow = sample;
    if (sample != null) {
      final day = DateTime(
        sample.time.year,
        sample.time.month,
        sample.time.day,
      );
      // What an earlier run stored of the day comes first.
      final record = _temperatureDay(day) ?? TemperatureDay(day: day);
      record.samples.add(sample);
      _temperatures[day] = record;
      _writeTemperature(day);
    }
    notifyListeners();
  }

  /// What was measured on [day], in the order it was taken; empty when
  /// nothing was, or when the file is damaged.
  List<TemperatureSample> temperaturesOf(DateTime day) =>
      _temperatureDay(DateTime(day.year, day.month, day.day))?.samples ??
      const [];

  TemperatureDay? _temperatureDay(DateTime date) {
    if (_temperatures.containsKey(date)) return _temperatures[date];
    return _temperatures[date] = _readTemperatureDay(date);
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
    _temperatures.clear();
    _temperatureNow = null;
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

  /// The temperatures of a day, beside the day's file and under a name that
  /// versions before them take for no day at all. They still delete it with
  /// "Xoá toàn bộ dữ liệu", which takes every .json of the folder.
  static const String _temperatureSuffix = '.heat';

  File _temperatureFileOf(DateTime day) => File(
    '${_folder!.path}/'
    '${day.year}-${_two(day.month)}-${_two(day.day)}$_temperatureSuffix.json',
  );

  void _writeTemperature(DateTime day) {
    final record = _temperatures[day];
    if (_folder == null || record == null) return;
    try {
      // Beside itself and renamed, like the day's own file.
      final file = _temperatureFileOf(day);
      File('${file.path}.tmp')
        ..writeAsStringSync(jsonEncode(record.toJson()))
        ..renameSync(file.path);
    } catch (e) {
      debugPrint('Writing temperature day failed: $e');
    }
  }

  TemperatureDay? _readTemperatureDay(DateTime day) {
    if (_folder == null) return null;
    try {
      final file = _temperatureFileOf(day);
      if (!file.existsSync()) return null;
      return TemperatureDay.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      );
    } catch (e) {
      // Damaged: no data for that day, and the next write replaces it.
      debugPrint('Temperature day of $day is unreadable: $e');
      return null;
    }
  }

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

  /// Now that the folder is known: what was asked for before it was found
  /// nothing, and that must not stand. A reading taken in that moment stays,
  /// behind what an earlier run stored of its day, so a restart continues
  /// the day instead of writing over it.
  void _loadTemperatures() {
    final early = Map.of(_temperatures);
    _temperatures.clear();
    for (final MapEntry(key: day, value: record) in early.entries) {
      if (record == null) continue;
      final stored = _readTemperatureDay(day);
      _temperatures[day] = stored == null
          ? record
          : (stored..samples.addAll(record.samples));
    }
  }

  void _pruneOldDays() {
    final cutoff = _now().subtract(const Duration(days: keptDays));
    // Also without a folder, where the days live in memory only.
    _temperatures.removeWhere((day, _) => !day.isAfter(cutoff));
    final folder = _folder;
    if (folder == null) return;
    _lastPruned = startOfToday();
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
        var stem = name.substring(0, name.length - '.json'.length);
        final isTemperature = stem.endsWith(_temperatureSuffix);
        if (isTemperature) {
          stem = stem.substring(0, stem.length - _temperatureSuffix.length);
        }
        final day = DateTime.tryParse(stem);
        if (day == null || day.isAfter(cutoff)) continue;
        file.deleteSync();
        if (isTemperature) continue; // Out of memory already, see above.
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

  static Future<TemperatureReading?> _temperatureFromChannel() async {
    try {
      final result = await channel.invokeMethod<Map>('temperature');
      return result == null ? null : TemperatureReading.fromChannel(result);
    } catch (e) {
      // Old native build, another platform, or tests: no temperature then.
      return null;
    }
  }

  /// The same without its sensors: only what macOS itself says.
  static Future<TemperatureReading?> _levelFromChannel() async {
    final reading = await _temperatureFromChannel();
    return reading == null ? null : TemperatureReading(level: reading.level);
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
