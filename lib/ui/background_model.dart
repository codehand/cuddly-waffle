/// What the "Chạy ngầm" view knows about the processes of the Mac.
///
/// Pure functions and values, without Flutter imports, like day_model.dart.
/// The native sampler (macos/Runner/BackgroundSampler.swift) only reads;
/// everything that decides lives here, where tests reach it.
library;

import '../models/app_usage.dart';
import 'day_model.dart' show startOfDay, startOfNextDay;

/// One process as the native sampler reports it.
class ProcessSample {
  const ProcessSample({
    required this.pid,
    required this.start,
    required this.path,
    this.cpu,
    this.memory,
    this.memoryIsApproximate = false,
    this.runsAsSystem = false,
    this.bundlePath,
    this.bundleId,
    this.bundleName,
    this.teamId,
  });

  factory ProcessSample.fromChannel(Map<Object?, Object?> map) {
    final cpuSeconds = map['cpu'] as num?;
    return ProcessSample(
      pid: (map['pid'] as num).toInt(),
      start: (map['start'] as num).toDouble(),
      path: map['path'] as String,
      cpu: cpuSeconds == null
          ? null
          : Duration(microseconds: (cpuSeconds * 1000000).round()),
      memory: (map['mem'] as num?)?.toInt(),
      memoryIsApproximate: map['memApprox'] == true,
      runsAsSystem: map['root'] == true,
      bundlePath: map['bundle'] as String?,
      bundleId: map['bundleId'] as String?,
      bundleName: map['bundleName'] as String?,
      teamId: map['teamId'] as String?,
    );
  }

  final int pid;

  /// When the process started, in seconds since the epoch.
  final double start;

  /// Path of the executable. Never its arguments: they carry secrets.
  final String path;

  /// CPU time used so far, over all cores; null when even ps did not know.
  final Duration? cpu;

  /// Memory held right now, in bytes. The exact footprint for the user's own
  /// processes; for those of root and others the resident size, which is a
  /// rougher measure, so [memoryIsApproximate] is set.
  final int? memory;
  final bool memoryIsApproximate;

  /// Whether the process runs as root.
  final bool runsAsSystem;

  /// The outermost bundle the executable lies in: the app, however deep the
  /// helper, or a system extension. Null for plain executables.
  final String? bundlePath;
  final String? bundleId;
  final String? bundleName;

  /// Who signed the bundle; only sent along when a system extension may
  /// need it to find its app.
  final String? teamId;

  /// Name of the executable itself, for processes without a bundle.
  String get executableName => path.substring(path.lastIndexOf('/') + 1);

  /// Pids are reused; a process is its pid together with its start time.
  String get identity => '$pid:$start';
}

/// Whether [extensionId] names an extension of the app with [appId]:
/// io.tailscale.ipn.macsys.network-extension belongs to
/// io.tailscale.ipn.macsys. Keep in step with the same rule in
/// macos/Runner/BackgroundSampler.swift.
bool isExtensionOf(String extensionId, String appId) =>
    extensionId == appId || extensionId.startsWith('$appId.');

/// The same place without the App cryptex mount: macOS runs Safari from
/// /System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app, its
/// agents from /System/Cryptexes/App/usr/libexec, and the usage records may
/// carry either spelling. Both mean the plain path. Compare paths through
/// this, so Safari is an app and not macOS's plumbing, and so a record joins
/// its row whichever spelling each side uses.
String withoutCryptex(String path) {
  const mounts = [
    '/System/Volumes/Preboot/Cryptexes/App',
    '/System/Cryptexes/App',
  ];
  for (final mount in mounts) {
    if (path.startsWith('$mount/')) return path.substring(mount.length);
  }
  return path;
}

/// Whether a process is macOS's own plumbing, which the view leaves out and
/// says so. Apple's apps that the owner opens, such as Safari or Notes, live
/// in the two Applications folders and stay in; everything bundled deeper in
/// the system, like the Dock, belongs to macOS. Tools under /usr/local are
/// the owner's, not macOS's.
bool isMacOSOwn(ProcessSample process) {
  final place = withoutCryptex(process.bundlePath ?? process.path);
  if (place.startsWith('/Applications/') ||
      place.startsWith('/System/Applications/') ||
      place.startsWith('/usr/local/')) {
    return false;
  }
  if (process.bundlePath == null && place.startsWith('/Library/')) {
    // Third-party daemons install here; only Apple's own folder is macOS's.
    return place.startsWith('/Library/Apple/');
  }
  const own = ['/System/', '/usr/', '/bin/', '/sbin/', '/Library/Apple/'];
  return own.any(place.startsWith);
}

/// Whether [path] is the bundle's own executable: directly inside the
/// outermost bundle's Contents/MacOS, not a helper deeper inside.
bool isOwnExecutable(String path, String bundlePath) {
  final prefix = '$bundlePath/Contents/MacOS/';
  return path.startsWith(prefix) &&
      !path.substring(prefix.length).contains('/');
}

/// Whether the bundle lies inside a framework. Such an .app is a part, not
/// an app: python packages ship Python.app inside Python.framework, and
/// Apple's developer frameworks carry menu apps the owner never opens.
bool isInsideFramework(String bundlePath) {
  var rest = bundlePath;
  while (true) {
    final slash = rest.lastIndexOf('/');
    if (slash <= 0) return false;
    rest = rest.substring(0, slash);
    if (rest.endsWith('.framework')) return true;
  }
}

/// Processes the view shows as one row: an app with all its helpers, or the
/// executables of one name among the tools.
class ProcessGroup {
  const ProcessGroup({
    required this.key,
    required this.name,
    required this.processes,
    this.hasOwnProcess = true,
  });

  /// Stable across samples: the bundle path for apps, the bundle id for a
  /// system extension on its own, the executable name for tools.
  final String key;
  final String name;
  final List<ProcessSample> processes;

  /// Whether the app's own executable is among [processes]. False means
  /// only helpers are left, which the view marks: the app looks closed and
  /// still runs underneath.
  final bool hasOwnProcess;

  /// CPU time used so far by the processes that are alive now, since each of
  /// them started; not a per-day number.
  Duration get cpu => processes.fold(
    Duration.zero,
    (sum, process) => sum + (process.cpu ?? Duration.zero),
  );

  /// Memory held right now, over all processes.
  int get memory =>
      processes.fold(0, (sum, process) => sum + (process.memory ?? 0));

  /// Whether [memory] contains estimated or missing parts.
  bool get memoryIsApproximate => processes.any(
    (process) => process.memory == null || process.memoryIsApproximate,
  );

  /// Whether any process runs as root.
  bool get runsAsSystem => processes.any((process) => process.runsAsSystem);
}

/// One sample, sorted into the three levels of the view: apps, tools without
/// an app, and macOS's own processes, which are only counted.
class GroupedSample {
  GroupedSample({
    required this.time,
    required this.apps,
    required this.tools,
    required this.macOSCount,
  });

  /// Groups [processes] as sampled at [time].
  ///
  /// An app is its outermost bundle, so helpers and virtual machines inside
  /// it count as the app. A system extension runs far away under
  /// /Library/SystemExtensions and belongs to the app whose bundle id it
  /// extends, failing that to the app signed by the same team; alone it
  /// stands as a row of its own, under its bundle's name, which never
  /// pretends the app itself is running.
  ///
  /// A bundle inside a framework is a part, not an app, and counts among the
  /// tools. An Apple app under /System/Applications counts as an app only
  /// while its own executable runs: its widgets run all day on macOS's
  /// behalf, and a Weather row would say the owner's Mac runs Weather.
  factory GroupedSample.of(DateTime time, Iterable<ProcessSample> processes) {
    final appProcesses = <String, List<ProcessSample>>{};
    final appNames = <String, String>{};
    final appIds = <String, String>{};
    final appTeams = <String, String>{};
    final extensions = <ProcessSample>[];
    final toolProcesses = <String, List<ProcessSample>>{};
    var macOSCount = 0;

    for (final process in processes) {
      if (isMacOSOwn(process)) {
        macOSCount++;
        continue;
      }
      final bundle = process.bundlePath;
      if (bundle == null || isInsideFramework(bundle)) {
        toolProcesses
            .putIfAbsent(process.executableName, () => [])
            .add(process);
        continue;
      }
      if (bundle.endsWith('.systemextension')) {
        extensions.add(process);
        continue;
      }
      appProcesses.putIfAbsent(bundle, () => []).add(process);
      appNames[bundle] ??= process.bundleName ?? _nameOfBundle(bundle);
      if (process.bundleId case final id?) appIds[bundle] ??= id;
      if (process.teamId case final team?) appTeams[bundle] ??= team;
    }

    // An Apple app whose own executable does not run is not running: only
    // its widgets or extensions are, and they work for macOS, not the owner.
    final hasOwn = <String, bool>{
      for (final MapEntry(:key, :value) in appProcesses.entries)
        key: value.any((process) => isOwnExecutable(process.path, key)),
    };
    appProcesses.removeWhere((bundle, processes) {
      if (hasOwn[bundle]! ||
          !withoutCryptex(bundle).startsWith('/System/Applications/')) {
        return false;
      }
      macOSCount += processes.length;
      return true;
    });

    for (final extension in extensions) {
      final home = _appOfExtension(extension, appIds, appTeams);
      if (home != null && appProcesses.containsKey(home)) {
        appProcesses[home]!.add(extension);
        continue;
      }
      final key = extension.bundleId ?? extension.bundlePath!;
      appProcesses.putIfAbsent(key, () => []).add(extension);
      appNames[key] ??=
          extension.bundleName ?? _nameOfBundle(extension.bundlePath!);
      hasOwn[key] = true;
    }

    return GroupedSample(
      time: time,
      apps: [
        for (final MapEntry(:key, :value) in appProcesses.entries)
          ProcessGroup(
            key: key,
            name: appNames[key]!,
            processes: value,
            hasOwnProcess: hasOwn[key] ?? true,
          ),
      ],
      tools: [
        for (final MapEntry(:key, :value) in toolProcesses.entries)
          ProcessGroup(key: key, name: key, processes: value),
      ],
      macOSCount: macOSCount,
    );
  }

  static String _nameOfBundle(String bundlePath) {
    final file = bundlePath.substring(bundlePath.lastIndexOf('/') + 1);
    final dot = file.lastIndexOf('.');
    return dot <= 0 ? file : file.substring(0, dot);
  }

  static String? _appOfExtension(
    ProcessSample extension,
    Map<String, String> appIds,
    Map<String, String> appTeams,
  ) {
    if (extension.bundleId case final id?) {
      for (final MapEntry(:key, :value) in appIds.entries) {
        if (isExtensionOf(id, value)) return key;
      }
    }
    if (extension.teamId case final team?) {
      for (final MapEntry(:key, :value) in appTeams.entries) {
        if (value == team) return key;
      }
    }
    return null;
  }

  final DateTime time;
  final List<ProcessGroup> apps;
  final List<ProcessGroup> tools;

  /// macOS's own processes, left out of the lists.
  final int macOSCount;
}

/// What one app did on one day, as far as the samples saw it.
class BackgroundAppDay {
  BackgroundAppDay({
    required this.name,
    this.running = Duration.zero,
    this.cpu = Duration.zero,
    this.maxMemory = 0,
    this.memoryIsApproximate = false,
  });

  factory BackgroundAppDay.fromJson(Map<String, dynamic> json) =>
      BackgroundAppDay(
        name: json['name'] as String,
        running: Duration(milliseconds: json['running'] as int),
        cpu: Duration(milliseconds: json['cpu'] as int),
        maxMemory: json['maxMemory'] as int,
        memoryIsApproximate: json['approx'] == true,
      );

  String name;

  /// Time the app was running while brainrot sampled, capped between
  /// samples, so sleep never counts.
  Duration running;

  /// CPU time used between samples, over all cores.
  Duration cpu;

  /// The most memory its processes held at any sample of the day.
  int maxMemory;
  bool memoryIsApproximate;

  Map<String, dynamic> toJson() => {
    'name': name,
    'running': running.inMilliseconds,
    'cpu': cpu.inMilliseconds,
    'maxMemory': maxMemory,
    'approx': memoryIsApproximate,
  };
}

/// One day of background records: per app, and all tools as one.
class BackgroundDay {
  BackgroundDay({required this.day, required this.since});

  /// Throws on a damaged file; the caller treats that as no data.
  factory BackgroundDay.fromJson(Map<String, dynamic> json) {
    final day = BackgroundDay(
      day: DateTime.parse(json['day'] as String),
      since: DateTime.fromMillisecondsSinceEpoch(json['since'] as int),
    );
    (json['apps'] as Map<String, dynamic>).forEach((key, value) {
      day.apps[key] = BackgroundAppDay.fromJson(value as Map<String, dynamic>);
    });
    if (json['tools'] case final Map<String, dynamic> tools) {
      day.tools = BackgroundAppDay.fromJson(tools);
    }
    return day;
  }

  /// Midnight at the start of the day.
  final DateTime day;

  /// When recording began on this day. What an app used before is not shown
  /// as this day's use, so the view says since when it counts.
  DateTime since;

  /// By the group key of [ProcessGroup].
  final Map<String, BackgroundAppDay> apps = {};

  /// Command line tools and services without an app, as one sum.
  BackgroundAppDay? tools;

  Map<String, dynamic> toJson() => {
    'day': '${day.year}-${_two(day.month)}-${_two(day.day)}',
    'since': since.millisecondsSinceEpoch,
    'apps': {
      for (final MapEntry(:key, :value) in apps.entries) key: value.toJson(),
    },
    if (tools case final tools?) 'tools': tools.toJson(),
  };

  static String _two(int value) => value.toString().padLeft(2, '0');
}

/// Counts per app and day what the samples show.
///
/// CPU time is the growth of each process between two samples; a process is
/// its pid and start time, because pids are reused. The first sight of a
/// process sets its baseline, so what it used before brainrot watched is
/// never counted as today's — unless the process started after the previous
/// sample, in which case all its CPU time lies in between and counts in
/// full, as with apps that start many short helpers. A process that ends
/// between samples takes its last minute of growth with it; nobody can read
/// it any more.
class BackgroundAccountant {
  BackgroundAccountant({this.maxCountedGap = const Duration(minutes: 2)});

  /// A longer gap between samples than this means the Mac slept or the app
  /// was closed, so only this much of it counts as running time.
  final Duration maxCountedGap;

  /// The days written so far, by their midnight.
  final Map<DateTime, BackgroundDay> days = {};

  DateTime? _lastSampleTime;
  Map<String, Duration> _lastCpu = {};

  /// Counts [sample] and returns the days it changed.
  Set<DateTime> add(GroupedSample sample) {
    final now = sample.time;
    final previous = _lastSampleTime;
    _lastSampleTime = now;

    var counted = previous == null ? Duration.zero : now.difference(previous);
    if (counted > maxCountedGap) counted = maxCountedGap;
    if (counted < Duration.zero) counted = Duration.zero;

    // The counted stretch, split at midnight so each piece lies in one day.
    final pieces = <(DateTime start, Duration length, double share)>[];
    var cursor = now.subtract(counted);
    while (cursor.isBefore(now)) {
      final nextMidnight = startOfNextDay(cursor);
      final end = now.isBefore(nextMidnight) ? now : nextMidnight;
      final length = end.difference(cursor);
      pieces.add((
        cursor,
        length,
        counted == Duration.zero
            ? 0
            : length.inMicroseconds / counted.inMicroseconds,
      ));
      cursor = end;
    }

    final changed = <DateTime>{};
    final today = _dayRecord(startOfDay(now), now);
    changed.add(today.day);

    final newCpu = <String, Duration>{};
    void count(
      ProcessGroup group,
      BackgroundAppDay Function(BackgroundDay) of,
    ) {
      var delta = Duration.zero;
      for (final process in group.processes) {
        final cpu = process.cpu;
        if (cpu == null) continue;
        final last = _lastCpu[process.identity];
        if (last != null) {
          if (cpu > last) delta += cpu - last;
        } else if (previous != null &&
            process.start * 1000 > previous.millisecondsSinceEpoch) {
          // Born after the previous sample: everything it used lies in
          // between, so there is no earlier time to leave it to.
          delta += cpu;
        }
        newCpu[process.identity] = cpu;
      }
      for (final (start, length, share) in pieces) {
        final record = of(_dayRecord(startOfDay(start), start));
        record.running += length;
        record.cpu += delta * share;
        changed.add(startOfDay(start));
      }
      final todayRecord = of(today);
      todayRecord.name = group.name;
      if (group.memory > todayRecord.maxMemory) {
        todayRecord.maxMemory = group.memory;
        todayRecord.memoryIsApproximate = group.memoryIsApproximate;
      }
    }

    for (final group in sample.apps) {
      count(
        group,
        (day) => day.apps.putIfAbsent(
          group.key,
          () => BackgroundAppDay(name: group.name),
        ),
      );
    }
    final tools = ProcessGroup(
      key: 'tools',
      name: 'tools',
      processes: [for (final tool in sample.tools) ...tool.processes],
    );
    if (tools.processes.isNotEmpty) {
      count(tools, (day) => day.tools ??= BackgroundAppDay(name: 'tools'));
    }

    _lastCpu = newCpu;
    return changed;
  }

  BackgroundDay _dayRecord(DateTime day, DateTime at) {
    final record = days.putIfAbsent(
      day,
      () => BackgroundDay(day: day, since: at),
    );
    if (at.isBefore(record.since)) record.since = at;
    return record;
  }

  /// Forgets everything, baselines too: the next sample starts a fresh count.
  void forgetAll() {
    days.clear();
    _lastCpu = {};
    _lastSampleTime = null;
  }
}

/// How the view orders the rows.
enum BackgroundSort { cpu, memory, background }

/// The time in front per app, from the usage records of one day.
///
/// A row is found by its bundle path first: the records may name AcmeMac
/// what its bundle calls Acme, so the path is what both sides agree on, in
/// either cryptex spelling. The name is only a fallback for records of old
/// versions without a usable path.
///
/// [since] is when background counting began on the day. The background
/// time subtracts only the time in front after it: on the first day the
/// owner has hours in front before [since], which the running time never
/// contained. "Hôm nay chưa mở" still means the whole day, see [wholeDay].
class InFrontToday {
  const InFrontToday._(
    this._wholeByPath,
    this._wholeByName,
    this._sinceByPath,
    this._sinceByName,
  );

  factory InFrontToday.of(Iterable<AppUsage> records, {DateTime? since}) {
    final wholeByPath = <String, Duration>{};
    final wholeByName = <String, Duration>{};
    final sinceByPath = <String, Duration>{};
    final sinceByName = <String, Duration>{};
    void put(Map<String, Duration> sums, String key, Duration time) =>
        sums[key] = (sums[key] ?? Duration.zero) + time;

    for (final record in records) {
      final path = withoutCryptex(record.executablePath);
      put(wholeByPath, path, record.duration);
      put(wholeByName, record.appName, record.duration);
      final counted = since == null || !record.startTime.isBefore(since)
          ? record.duration
          : record.endTime.isAfter(since)
          ? record.endTime.difference(since)
          : Duration.zero;
      if (counted == Duration.zero) continue;
      put(sinceByPath, path, counted);
      put(sinceByName, record.appName, counted);
    }
    return InFrontToday._(wholeByPath, wholeByName, sinceByPath, sinceByName);
  }

  static const InFrontToday none = InFrontToday._({}, {}, {}, {});

  final Map<String, Duration> _wholeByPath;
  final Map<String, Duration> _wholeByName;
  final Map<String, Duration> _sinceByPath;
  final Map<String, Duration> _sinceByName;

  /// Time in front while the background count ran.
  Duration counted(String bundlePath, String appName) =>
      _sinceByPath[withoutCryptex(bundlePath)] ??
      _sinceByName[appName] ??
      Duration.zero;

  /// Time in front over the whole day.
  Duration wholeDay(String bundlePath, String appName) =>
      _wholeByPath[withoutCryptex(bundlePath)] ??
      _wholeByName[appName] ??
      Duration.zero;
}

/// Whether a group is the app in front right now: by bundle path first, by
/// the name System Events reports as a fallback.
bool isFrontApp(
  String key,
  String name, {
  String? frontPath,
  String? frontName,
}) {
  if (frontPath != null && withoutCryptex(key) == withoutCryptex(frontPath)) {
    return true;
  }
  return frontName != null && name == frontName;
}

/// One app row of the "Chạy ngầm" view.
class BackgroundRow {
  const BackgroundRow({
    required this.key,
    required this.name,
    required this.background,
    required this.cpu,
    required this.memory,
    required this.memoryIsApproximate,
    required this.openedToday,
    required this.processes,
    this.onlyHelpers = false,
  });

  final String key;
  final String name;

  /// Time running today minus time in front today, never below zero: the
  /// most that can honestly be called background time.
  final Duration background;

  /// CPU time counted today.
  final Duration cpu;

  /// Memory held right now.
  final int memory;
  final bool memoryIsApproximate;

  /// Whether the usage records saw it in front today. The apps that were
  /// not are the ones worth a look.
  final bool openedToday;

  /// Whether only the app's helpers run, not the app itself.
  final bool onlyHelpers;

  final List<ProcessSample> processes;

  bool get runsAsSystem => processes.any((process) => process.runsAsSystem);
}

/// The rows of the view: the running apps joined with what today recorded.
List<BackgroundRow> backgroundRows({
  required GroupedSample sample,
  required BackgroundDay? today,
  required InFrontToday inFront,
}) {
  final rows = <BackgroundRow>[];
  for (final group in sample.apps) {
    final record = today?.apps[group.key];
    final running = record?.running ?? Duration.zero;
    final background = running - inFront.counted(group.key, group.name);
    rows.add(
      BackgroundRow(
        key: group.key,
        name: group.name,
        background: background.isNegative ? Duration.zero : background,
        cpu: record?.cpu ?? Duration.zero,
        memory: group.memory,
        memoryIsApproximate: group.memoryIsApproximate,
        openedToday: inFront.wholeDay(group.key, group.name) > Duration.zero,
        onlyHelpers: !group.hasOwnProcess,
        processes: group.processes,
      ),
    );
  }
  return rows;
}

/// Orders [rows] by [sort], largest first; the name decides between equals,
/// so the order never jumps around.
List<BackgroundRow> sortedRows(
  Iterable<BackgroundRow> rows,
  BackgroundSort sort,
) {
  final result = rows.toList();
  result.sort((a, b) {
    final byValue = switch (sort) {
      BackgroundSort.cpu => b.cpu.compareTo(a.cpu),
      BackgroundSort.memory => b.memory.compareTo(a.memory),
      BackgroundSort.background => b.background.compareTo(a.background),
    };
    return byValue != 0 ? byValue : a.name.compareTo(b.name);
  });
  return result;
}

/// What the one line in the Day view says: how many apps ran in the
/// background, and who held the most memory.
class BackgroundLineFacts {
  const BackgroundLineFacts({
    required this.count,
    required this.topApp,
    required this.topMemory,
  });

  final int count;
  final String topApp;
  final int topMemory;
}

/// The line about right now: the running apps, without the one in front.
BackgroundLineFacts? lineOfSample(
  GroupedSample sample, {
  String? frontPath,
  String? frontName,
}) {
  final apps = [
    for (final group in sample.apps)
      if (!isFrontApp(
        group.key,
        group.name,
        frontPath: frontPath,
        frontName: frontName,
      ))
        group,
  ];
  if (apps.isEmpty) return null;
  final top = apps.reduce((a, b) => b.memory > a.memory ? b : a);
  return BackgroundLineFacts(
    count: apps.length,
    topApp: top.name,
    topMemory: top.memory,
  );
}

/// The line about a stored day.
BackgroundLineFacts? lineOfDay(BackgroundDay day) {
  if (day.apps.isEmpty) return null;
  final top = day.apps.values.reduce(
    (a, b) => b.maxMemory > a.maxMemory ? b : a,
  );
  return BackgroundLineFacts(
    count: day.apps.length,
    topApp: top.name,
    topMemory: top.maxMemory,
  );
}
