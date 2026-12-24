import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/ui/background_model.dart';

/// A usage record as the tracker stores it: the path is the bundle path.
AppUsage record(String name, String bundlePath, DateTime start, Duration time) {
  final end = start.add(time);
  return AppUsage(
    appName: name,
    executablePath: bundlePath,
    startTime: start,
    endTime: end,
    duration: time,
    date: start,
  );
}

/// A process as the native sampler would report it; the bundle fields are
/// what Bundle(path:) reads on a real Mac.
ProcessSample process(
  String path, {
  required int pid,
  double start = 1000,
  Duration? cpu,
  int? memory,
  bool approx = false,
  bool root = false,
  String? bundle,
  String? bundleId,
  String? bundleName,
  String? teamId,
}) => ProcessSample(
  pid: pid,
  start: start,
  path: path,
  cpu: cpu,
  memory: memory,
  memoryIsApproximate: approx,
  runsAsSystem: root,
  bundlePath: bundle,
  bundleId: bundleId,
  bundleName: bundleName,
  teamId: teamId,
);

// The cases this feature is about: paths as these apps install them, made-up
// process ids, times and sizes.

ProcessSample orbstack({int pid = 301, Duration? cpu, int? memory}) => process(
  '/Applications/OrbStack.app/Contents/MacOS/OrbStack',
  pid: pid,
  cpu: cpu ?? const Duration(seconds: 45),
  memory: memory ?? 120000000,
  bundle: '/Applications/OrbStack.app',
  bundleId: 'dev.kdrag0n.MacVirt',
  bundleName: 'OrbStack',
);

/// The virtual machine: a helper app inside the app, child of launchd, with
/// hours of CPU time and gigabytes of memory.
ProcessSample orbstackHelper({int pid = 302, Duration? cpu, int? memory}) =>
    process(
      '/Applications/OrbStack.app/Contents/Frameworks/OrbStack Helper.app'
      '/Contents/MacOS/OrbStack Helper',
      pid: pid,
      cpu: cpu ?? const Duration(minutes: 150),
      memory: memory ?? 6500000000,
      bundle: '/Applications/OrbStack.app',
      bundleId: 'dev.kdrag0n.MacVirt',
      bundleName: 'OrbStack',
    );

ProcessSample tailscale({int pid = 311}) => process(
  '/Applications/Tailscale.app/Contents/MacOS/Tailscale',
  pid: pid,
  cpu: const Duration(seconds: 100),
  memory: 75000000,
  bundle: '/Applications/Tailscale.app',
  bundleId: 'io.tailscale.ipn.macsys',
  bundleName: 'Tailscale',
  teamId: 'W5364U7YZB',
);

/// The system extension: owned by root, far from the app, CPU and memory
/// from ps because the footprint call is refused.
ProcessSample tailscaleExtension({int pid = 312}) => process(
  '/Library/SystemExtensions/00000000-1111-2222-3333-444444444444'
  '/io.tailscale.ipn.macsys.network-extension.systemextension'
  '/Contents/MacOS/io.tailscale.ipn.macsys.network-extension',
  pid: pid,
  cpu: const Duration(seconds: 50),
  memory: 60000 * 1024,
  approx: true,
  root: true,
  bundle:
      '/Library/SystemExtensions/00000000-1111-2222-3333-444444444444'
      '/io.tailscale.ipn.macsys.network-extension.systemextension',
  bundleId: 'io.tailscale.ipn.macsys.network-extension',
  bundleName: 'Tailscale Network Extension',
  teamId: 'W5364U7YZB',
);

ProcessSample telegram({int pid = 321}) => process(
  '/Applications/Telegram.app/Contents/MacOS/Telegram',
  pid: pid,
  cpu: const Duration(seconds: 40),
  memory: 620000000,
  bundle: '/Applications/Telegram.app',
  bundleId: 'com.tdesktop.Telegram',
  bundleName: 'Telegram',
);

/// The crash handler inside the bundle has no bundle id of its own.
ProcessSample telegramCrashHandler({int pid = 322}) => process(
  '/Applications/Telegram.app/Contents/Helpers/crashpad_handler',
  pid: pid,
  cpu: Duration.zero,
  memory: 2500000,
  bundle: '/Applications/Telegram.app',
  bundleId: 'com.tdesktop.Telegram',
  bundleName: 'Telegram',
);

/// The agent of Quillo: its background part, but an app of its own under its
/// own name. It must never pretend that Quillo is running.
ProcessSample quilloAgent({int pid = 331}) => process(
  '/Library/Application Support/Quillo/QuilloAgent.app/Contents/MacOS'
  '/QuilloAgent',
  pid: pid,
  cpu: const Duration(seconds: 9),
  memory: 50000000,
  bundle: '/Library/Application Support/Quillo/QuilloAgent.app',
  bundleId: 'com.example.quillo.agent',
  bundleName: 'QuilloAgent',
  teamId: 'TEAM42',
);

ProcessSample chromeHelper(int pid) => process(
  '/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome '
  'Framework.framework/Versions/142.0.0.0/Helpers/Google Chrome '
  'Helper (Renderer).app/Contents/MacOS/Google Chrome Helper (Renderer)',
  pid: pid,
  cpu: const Duration(seconds: 12),
  memory: 180000000,
  bundle: '/Applications/Google Chrome.app',
  bundleId: 'com.google.Chrome',
  bundleName: 'Google Chrome',
);

/// What NSWorkspace shows as noise like "npm exec ...": just node.
ProcessSample node({int pid = 7001}) => process(
  '/opt/homebrew/Cellar/node/23.1.0/bin/node',
  pid: pid,
  cpu: const Duration(seconds: 3),
  memory: 95000000,
);

final macOSOwn = [
  process('/usr/libexec/trustd', pid: 101, cpu: Duration.zero, memory: 1),
  process('/sbin/launchd', pid: 1, root: true),
  process(
    '/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock',
    pid: 329,
    bundle: '/System/Library/CoreServices/Dock.app',
    bundleId: 'com.apple.dock',
    bundleName: 'Dock',
  ),
  // Apple's own system extension, running without its app as always.
  process(
    '/usr/libexec/com.apple.cmio.videodriverkithostextension.systemextension'
    '/Contents/MacOS/com.apple.cmio.videodriverkithostextension',
    pid: 410,
    root: true,
    bundle:
        '/usr/libexec/com.apple.cmio.videodriverkithostextension'
        '.systemextension',
    bundleId: 'com.apple.cmio.videodriverkithostextension',
  ),
];

GroupedSample grouped(Iterable<ProcessSample> processes, {DateTime? time}) =>
    GroupedSample.of(time ?? DateTime(2026, 12, 23, 9, 15), processes);

ProcessGroup appOf(GroupedSample sample, String name) =>
    sample.apps.singleWhere((group) => group.name == name);

void main() {
  group('grouping', () {
    test('an app is one row with all its helpers, by the outermost bundle', () {
      final sample = grouped([
        orbstack(),
        orbstackHelper(),
        telegram(),
        telegramCrashHandler(),
        chromeHelper(8001),
        chromeHelper(8002),
        chromeHelper(8003),
      ]);
      expect(sample.apps, hasLength(3));
      final orb = appOf(sample, 'OrbStack');
      expect(orb.processes, hasLength(2));
      expect(orb.cpu, const Duration(minutes: 150, seconds: 45));
      expect(orb.memory, 6620000000);
      expect(orb.memoryIsApproximate, isFalse);
      expect(appOf(sample, 'Telegram').processes, hasLength(2));
      expect(appOf(sample, 'Google Chrome').processes, hasLength(3));
    });

    test('a system extension joins its app by bundle id prefix', () {
      final sample = grouped([tailscale(), tailscaleExtension()]);
      final row = appOf(sample, 'Tailscale');
      expect(sample.apps, hasLength(1));
      expect(row.processes, hasLength(2));
      expect(row.runsAsSystem, isTrue, reason: 'the extension runs as root');
      expect(row.memoryIsApproximate, isTrue, reason: 'ps sizes are rough');
      expect(row.cpu, const Duration(seconds: 150));
    });

    test('a system extension joins its app by team when ids do not match', () {
      final app = process(
        '/Applications/Shield.app/Contents/MacOS/Shield',
        pid: 20,
        bundle: '/Applications/Shield.app',
        bundleId: 'com.vendor.shield.mac',
        bundleName: 'Shield',
        teamId: 'TEAM99',
      );
      final extension = process(
        '/Library/SystemExtensions/AA00/com.vendor.net.systemextension'
        '/Contents/MacOS/com.vendor.net',
        pid: 21,
        root: true,
        bundle: '/Library/SystemExtensions/AA00/com.vendor.net.systemextension',
        bundleId: 'com.vendor.net',
        bundleName: 'Shield Network',
        teamId: 'TEAM99',
      );
      final sample = grouped([app, extension]);
      expect(sample.apps, hasLength(1));
      expect(appOf(sample, 'Shield').processes, hasLength(2));
    });

    test('a system extension without its app stands under its own name', () {
      final sample = grouped([tailscaleExtension(), telegram()]);
      expect(sample.apps, hasLength(2));
      final row = appOf(sample, 'Tailscale Network Extension');
      expect(row.key, 'io.tailscale.ipn.macsys.network-extension');
      expect(row.runsAsSystem, isTrue);
    });

    test('an agent shows under its own name, never as the app it serves', () {
      final sample = grouped([quilloAgent()]);
      expect(sample.apps.single.name, 'QuilloAgent');
    });

    test('tools without an app group by executable name', () {
      final sample = grouped([node(pid: 7001), node(pid: 7002), orbstack()]);
      expect(sample.tools, hasLength(1));
      expect(sample.tools.single.name, 'node');
      expect(sample.tools.single.processes, hasLength(2));
      expect(sample.apps, hasLength(1));
    });

    test("macOS's own processes are only counted", () {
      final sample = grouped([...macOSOwn, orbstack(), node()]);
      expect(sample.macOSCount, macOSOwn.length);
      expect(sample.apps, hasLength(1));
      expect(sample.tools, hasLength(1));
    });

    test("a tool under /usr/local is the owner's, not macOS's", () {
      final sample = grouped([
        process('/usr/local/bin/watcher', pid: 55, cpu: Duration.zero),
      ]);
      expect(sample.macOSCount, 0);
      expect(sample.tools.single.name, 'watcher');
    });

    test("an Apple app with only its widgets running is macOS's own", () {
      final widget = process(
        '/System/Applications/Weather.app/Contents/PlugIns'
        '/WeatherWidget.appex/Contents/MacOS/WeatherWidget',
        pid: 210,
        cpu: const Duration(seconds: 2),
        memory: 60000000,
        bundle: '/System/Applications/Weather.app',
        bundleId: 'com.apple.weather',
        bundleName: 'Weather',
      );
      expect(grouped([widget]).apps, isEmpty);
      expect(grouped([widget]).macOSCount, 1);

      // The owner opens Weather: now the row is true.
      final main = process(
        '/System/Applications/Weather.app/Contents/MacOS/Weather',
        pid: 211,
        cpu: const Duration(seconds: 1),
        memory: 90000000,
        bundle: '/System/Applications/Weather.app',
        bundleId: 'com.apple.weather',
        bundleName: 'Weather',
      );
      final open = grouped([widget, main]);
      expect(open.apps.single.name, 'Weather');
      expect(open.apps.single.processes, hasLength(2));
      expect(open.macOSCount, 0);
    });

    test(
      'an app of others with only helpers running keeps its row, marked',
      () {
        // ChatGPT closed, its helpers still running inside the bundle.
        final helper = process(
          '/Applications/ChatGPT.app/Contents/Resources/cua_node/bin/node_repl',
          pid: 220,
          cpu: const Duration(seconds: 30),
          memory: 80000000,
          bundle: '/Applications/ChatGPT.app',
          bundleId: 'com.openai.chat',
          bundleName: 'ChatGPT',
        );
        final closed = grouped([helper]).apps.single;
        expect(closed.name, 'ChatGPT');
        expect(closed.hasOwnProcess, isFalse);

        final open = grouped([
          helper,
          process(
            '/Applications/ChatGPT.app/Contents/MacOS/ChatGPT',
            pid: 221,
            cpu: Duration.zero,
            memory: 1,
            bundle: '/Applications/ChatGPT.app',
            bundleId: 'com.openai.chat',
            bundleName: 'ChatGPT',
          ),
        ]).apps.single;
        expect(open.hasOwnProcess, isTrue);
      },
    );

    test('a bundle inside a framework is a tool, not an app', () {
      final python = process(
        '/opt/homebrew/Cellar/python@3.12/3.12.8/Frameworks'
        '/Python.framework/Versions/3.12/Resources/Python.app'
        '/Contents/MacOS/Python',
        pid: 230,
        cpu: const Duration(seconds: 9),
        memory: 70000000,
        bundle:
            '/opt/homebrew/Cellar/python@3.12/3.12.8/Frameworks'
            '/Python.framework/Versions/3.12/Resources/Python.app',
        bundleName: 'Python',
      );
      final devicesMenu = process(
        '/Library/Developer/PrivateFrameworks/CoreDevice.framework'
        '/Versions/A/Resources/CoreDeviceExtensions.app'
        '/Contents/MacOS/CoreDeviceExtensions',
        pid: 231,
        cpu: Duration.zero,
        memory: 30000000,
        bundle:
            '/Library/Developer/PrivateFrameworks/CoreDevice.framework'
            '/Versions/A/Resources/CoreDeviceExtensions.app',
        bundleName: 'DevicesMenu',
      );
      final sample = grouped([python, devicesMenu]);
      expect(sample.apps, isEmpty);
      expect([
        for (final tool in sample.tools) tool.name,
      ], containsAll(['Python', 'CoreDeviceExtensions']));
    });

    test('Safari runs from the App cryptex and is still an app', () {
      final safari = process(
        '/System/Volumes/Preboot/Cryptexes/App/System/Applications'
        '/Safari.app/Contents/MacOS/Safari',
        pid: 240,
        cpu: const Duration(minutes: 3),
        memory: 400000000,
        bundle:
            '/System/Volumes/Preboot/Cryptexes/App/System/Applications'
            '/Safari.app',
        bundleId: 'com.apple.Safari',
        bundleName: 'Safari',
      );
      final agent = process(
        '/System/Cryptexes/App/usr/libexec/SafariLaunchAgent',
        pid: 241,
        cpu: Duration.zero,
        memory: 1,
      );
      final sample = grouped([safari, agent]);
      expect(sample.apps.single.name, 'Safari');
      expect(sample.macOSCount, 1, reason: "the launch agent is macOS's own");

      // Closed, only an extension left: macOS's own like Weather's widgets.
      final extension = process(
        '/System/Volumes/Preboot/Cryptexes/App/System/Applications'
        '/Safari.app/Contents/Extensions/Safari Web.appex'
        '/Contents/MacOS/Safari Web',
        pid: 242,
        cpu: Duration.zero,
        memory: 1,
        bundle:
            '/System/Volumes/Preboot/Cryptexes/App/System/Applications'
            '/Safari.app',
        bundleId: 'com.apple.Safari',
        bundleName: 'Safari',
      );
      expect(grouped([extension]).apps, isEmpty);
    });

    test('unreadable cpu and memory make a group approximate, not wrong', () {
      final sample = grouped([
        process(
          '/Applications/Mystery.app/Contents/MacOS/Mystery',
          pid: 77,
          bundle: '/Applications/Mystery.app',
          bundleName: 'Mystery',
        ),
      ]);
      final row = sample.apps.single;
      expect(row.cpu, Duration.zero);
      expect(row.memory, 0);
      expect(row.memoryIsApproximate, isTrue);
    });
  });

  group('counting', () {
    final morning = DateTime(2026, 12, 23, 9, 0);

    test('CPU time counts only what grows between samples', () {
      final accountant = BackgroundAccountant();
      accountant.add(
        grouped([
          orbstackHelper(cpu: const Duration(minutes: 151)),
        ], time: morning),
      );
      final day = accountant.days[DateTime(2026, 12, 23)]!;
      final record = day.apps['/Applications/OrbStack.app']!;
      expect(
        record.cpu,
        Duration.zero,
        reason: 'what ran before brainrot watched is not today',
      );
      expect(day.since, morning);

      accountant.add(
        grouped([
          orbstackHelper(cpu: const Duration(minutes: 153)),
        ], time: morning.add(const Duration(minutes: 1))),
      );
      expect(record.cpu, const Duration(minutes: 2));
      expect(record.running, const Duration(minutes: 1));
    });

    test('a process born between two samples counts its CPU time in full', () {
      final accountant = BackgroundAccountant();
      accountant.add(grouped([orbstack()], time: morning));
      // A helper starts and works hard right after the first sample; a
      // second one was already running before brainrot looked.
      final bornBetween = process(
        '/Applications/OrbStack.app/Contents/MacOS/young',
        pid: 901,
        start:
            morning.add(const Duration(seconds: 10)).millisecondsSinceEpoch /
            1000,
        cpu: const Duration(seconds: 40),
        memory: 1,
        bundle: '/Applications/OrbStack.app',
        bundleId: 'dev.kdrag0n.MacVirt',
        bundleName: 'OrbStack',
      );
      final bornEarlier = process(
        '/Applications/OrbStack.app/Contents/MacOS/old',
        pid: 902,
        start:
            morning.subtract(const Duration(hours: 2)).millisecondsSinceEpoch /
            1000,
        cpu: const Duration(hours: 1),
        memory: 1,
        bundle: '/Applications/OrbStack.app',
        bundleId: 'dev.kdrag0n.MacVirt',
        bundleName: 'OrbStack',
      );
      accountant.add(
        grouped([
          orbstack(),
          bornBetween,
          bornEarlier,
        ], time: morning.add(const Duration(minutes: 1))),
      );
      final today = accountant.days[DateTime(2026, 12, 23)]!;
      expect(
        today.apps['/Applications/OrbStack.app']!.cpu,
        const Duration(seconds: 40),
        reason: 'the young helper in full, the old one as a baseline',
      );
    });

    test(
      'a reused pid is a new process, never measured against the old one',
      () {
        final accountant = BackgroundAccountant();
        accountant.add(
          grouped([
            orbstack(),
            orbstackHelper(cpu: const Duration(minutes: 151)),
          ], time: morning),
        );
        // The helper ends; a fresh process gets pid 302. Its own 20 seconds
        // count in full, because its whole life lies between the samples; the
        // dead one's 151 minutes never enter the comparison.
        accountant.add(
          grouped([
            orbstack(),
            process(
              '/Applications/OrbStack.app/Contents/MacOS/OrbStack',
              pid: 302,
              start:
                  morning
                      .add(const Duration(seconds: 30))
                      .millisecondsSinceEpoch /
                  1000,
              cpu: const Duration(seconds: 20),
              memory: 1000,
              bundle: '/Applications/OrbStack.app',
              bundleId: 'dev.kdrag0n.MacVirt',
              bundleName: 'OrbStack',
            ),
          ], time: morning.add(const Duration(minutes: 1))),
        );
        final record =
            accountant.days[DateTime(2026, 12, 23)]!.apps['/Applications/'
                'OrbStack.app']!;
        expect(record.cpu, const Duration(seconds: 20));
        expect(record.running, const Duration(minutes: 1));
      },
    );

    test('a process that ends between samples ends its count quietly', () {
      final accountant = BackgroundAccountant();
      accountant.add(grouped([orbstack(), telegram()], time: morning));
      accountant.add(
        grouped([
          orbstack(cpu: const Duration(seconds: 50)),
        ], time: morning.add(const Duration(minutes: 1))),
      );
      final day = accountant.days[DateTime(2026, 12, 23)]!;
      expect(
        day.apps['/Applications/OrbStack.app']!.cpu,
        const Duration(seconds: 5),
      );
      expect(
        day.apps['/Applications/Telegram.app']!.running,
        Duration.zero,
        reason: 'it was not in the second sample',
      );
    });

    test('a processes whose numbers are refused still counts as running', () {
      final accountant = BackgroundAccountant();
      final mystery = process(
        '/Applications/Mystery.app/Contents/MacOS/Mystery',
        pid: 77,
        bundle: '/Applications/Mystery.app',
        bundleName: 'Mystery',
      );
      accountant.add(grouped([mystery], time: morning));
      accountant.add(
        grouped([mystery], time: morning.add(const Duration(minutes: 1))),
      );
      final record =
          accountant.days[DateTime(2026, 12, 23)]!.apps['/Applications/'
              'Mystery.app']!;
      expect(record.running, const Duration(minutes: 1));
      expect(record.cpu, Duration.zero);
    });

    test('a sleep of the Mac is not running time', () {
      final accountant = BackgroundAccountant();
      accountant.add(grouped([orbstack()], time: morning));
      accountant.add(
        grouped([
          orbstack(cpu: const Duration(seconds: 55)),
        ], time: morning.add(const Duration(hours: 3))),
      );
      final record =
          accountant.days[DateTime(2026, 12, 23)]!.apps['/Applications/'
              'OrbStack.app']!;
      expect(
        record.running,
        const Duration(minutes: 2),
        reason: 'a gap counts at most the cap',
      );
      expect(record.cpu, const Duration(seconds: 10));
    });

    test('a gap over midnight is split between the days', () {
      final accountant = BackgroundAccountant();
      final beforeMidnight = DateTime(2026, 12, 23, 23, 59, 30);
      accountant.add(grouped([orbstack()], time: beforeMidnight));
      final changed = accountant.add(
        grouped([
          orbstack(cpu: const Duration(seconds: 51)),
        ], time: DateTime(2026, 12, 24, 0, 0, 30)),
      );
      expect(
        changed,
        containsAll([DateTime(2026, 12, 23), DateTime(2026, 12, 24)]),
      );
      final yesterday = accountant.days[DateTime(2026, 12, 23)]!;
      final today = accountant.days[DateTime(2026, 12, 24)]!;
      expect(
        yesterday.apps['/Applications/OrbStack.app']!.running,
        const Duration(seconds: 30),
      );
      expect(
        today.apps['/Applications/OrbStack.app']!.running,
        const Duration(seconds: 30),
      );
      expect(
        yesterday.apps['/Applications/OrbStack.app']!.cpu,
        const Duration(seconds: 3),
      );
      expect(
        today.apps['/Applications/OrbStack.app']!.cpu,
        const Duration(seconds: 3),
      );
      expect(
        today.since,
        DateTime(2026, 12, 24),
        reason: 'today has been recorded since midnight',
      );
    });

    test('an app that updates itself while running keeps its row', () {
      final accountant = BackgroundAccountant();
      accountant.add(grouped([telegram()], time: morning));
      // The update replaces the process; the bundle stays the same.
      accountant.add(
        grouped([
          process(
            '/Applications/Telegram.app/Contents/MacOS/Telegram',
            pid: 50123,
            start: 9999,
            cpu: const Duration(seconds: 2),
            memory: 400000000,
            bundle: '/Applications/Telegram.app',
            bundleId: 'com.tdesktop.Telegram',
            bundleName: 'Telegram',
          ),
        ], time: morning.add(const Duration(minutes: 1))),
      );
      final day = accountant.days[DateTime(2026, 12, 23)]!;
      expect(day.apps.keys, ['/Applications/Telegram.app']);
      expect(day.apps.values.single.running, const Duration(minutes: 1));
    });

    test('the clock going backwards counts nothing', () {
      final accountant = BackgroundAccountant();
      accountant.add(grouped([orbstack()], time: morning));
      accountant.add(
        grouped([
          orbstack(cpu: const Duration(seconds: 55)),
        ], time: morning.subtract(const Duration(minutes: 5))),
      );
      final record =
          accountant.days[DateTime(2026, 12, 23)]!.apps['/Applications/'
              'OrbStack.app']!;
      expect(record.running, Duration.zero);
    });

    test('the highest memory of the day stays', () {
      final accountant = BackgroundAccountant();
      accountant.add(
        grouped([orbstackHelper(memory: 6500000000)], time: morning),
      );
      accountant.add(
        grouped([
          orbstackHelper(memory: 5000000000),
        ], time: morning.add(const Duration(minutes: 1))),
      );
      final record =
          accountant.days[DateTime(2026, 12, 23)]!.apps['/Applications/'
              'OrbStack.app']!;
      expect(record.maxMemory, 6500000000);
    });

    test('tools count as one sum', () {
      final accountant = BackgroundAccountant();
      accountant.add(grouped([node()], time: morning));
      accountant.add(
        grouped([node()], time: morning.add(const Duration(minutes: 1))),
      );
      final day = accountant.days[DateTime(2026, 12, 23)]!;
      expect(day.tools!.running, const Duration(minutes: 1));
      expect(day.apps, isEmpty);
    });
  });

  group('stored days', () {
    test('a day survives json unchanged', () {
      final day = BackgroundDay(
        day: DateTime(2026, 12, 23),
        since: DateTime(2026, 12, 23, 9, 15),
      );
      day.apps['/Applications/OrbStack.app'] = BackgroundAppDay(
        name: 'OrbStack',
        running: const Duration(hours: 6),
        cpu: const Duration(minutes: 151),
        maxMemory: 6500000000,
      );
      day.tools = BackgroundAppDay(
        name: 'tools',
        running: const Duration(hours: 2),
        cpu: const Duration(seconds: 30),
        maxMemory: 300000000,
        memoryIsApproximate: true,
      );
      final copy = BackgroundDay.fromJson(day.toJson());
      expect(copy.day, day.day);
      expect(copy.since, day.since);
      expect(
        copy.apps['/Applications/OrbStack.app']!.running,
        const Duration(hours: 6),
      );
      expect(copy.apps['/Applications/OrbStack.app']!.maxMemory, 6500000000);
      expect(copy.tools!.memoryIsApproximate, isTrue);
    });

    test('damaged json throws instead of inventing a day', () {
      expect(() => BackgroundDay.fromJson({'day': 'what'}), throwsA(anything));
      expect(
        () => BackgroundDay.fromJson({
          'day': '2026-12-23',
          'since': 'yesterday',
          'apps': <String, dynamic>{},
        }),
        throwsA(anything),
      );
    });
  });

  group('rows', () {
    test('background time is running time less time in front, never below '
        'zero', () {
      final sample = grouped([orbstack(), telegram()]);
      final today = BackgroundDay(
        day: DateTime(2026, 12, 23),
        since: DateTime(2026, 12, 23, 9),
      );
      today.apps['/Applications/OrbStack.app'] = BackgroundAppDay(
        name: 'OrbStack',
        running: const Duration(hours: 6),
      );
      today.apps['/Applications/Telegram.app'] = BackgroundAppDay(
        name: 'Telegram',
        running: const Duration(hours: 1),
      );
      final rows = backgroundRows(
        sample: sample,
        today: today,
        inFront: InFrontToday.of([
          record(
            'OrbStack',
            '/Applications/OrbStack.app',
            DateTime(2026, 12, 23, 10),
            const Duration(minutes: 10),
          ),
          record(
            'Telegram',
            '/Applications/Telegram.app',
            DateTime(2026, 12, 23, 11),
            const Duration(hours: 2),
          ),
        ]),
      );
      final orb = rows.singleWhere((row) => row.name == 'OrbStack');
      expect(orb.background, const Duration(hours: 5, minutes: 50));
      expect(orb.openedToday, isTrue);
      final telegramRow = rows.singleWhere((row) => row.name == 'Telegram');
      expect(telegramRow.background, Duration.zero);
    });

    test('an app that was not in front at all is marked', () {
      final rows = backgroundRows(
        sample: grouped([orbstack()]),
        today: null,
        inFront: InFrontToday.none,
      );
      expect(rows.single.openedToday, isFalse);
    });

    test('a record joins its row by path, whatever it calls the app', () {
      // The records say AcmeMac for what its bundle calls Acme.
      final acme = process(
        '/opt/acme/build/mac/Acme.app/Contents/MacOS/Acme',
        pid: 90,
        cpu: const Duration(seconds: 4),
        memory: 150000000,
        bundle: '/opt/acme/build/mac/Acme.app',
        bundleName: 'Acme',
      );
      final today = BackgroundDay(
        day: DateTime(2026, 12, 23),
        since: DateTime(2026, 12, 23, 9),
      );
      today.apps['/opt/acme/build/mac/Acme.app'] = BackgroundAppDay(
        name: 'Acme',
        running: const Duration(minutes: 30),
      );
      final rows = backgroundRows(
        sample: grouped([acme]),
        today: today,
        inFront: InFrontToday.of([
          record(
            'AcmeMac',
            '/opt/acme/build/mac/Acme.app',
            DateTime(2026, 12, 23, 10),
            const Duration(minutes: 3),
          ),
        ]),
      );
      expect(rows.single.openedToday, isTrue);
      expect(rows.single.background, const Duration(minutes: 27));
    });

    test('a record of an old version without a real path joins by name', () {
      final rows = backgroundRows(
        sample: grouped([orbstack()]),
        today: null,
        inFront: InFrontToday.of([
          record(
            'OrbStack',
            '/Applications/OrbStack',
            DateTime(2026, 12, 23, 10),
            const Duration(minutes: 3),
          ),
        ]),
      );
      expect(rows.single.openedToday, isTrue);
    });

    test('only the time in front after the count began is subtracted', () {
      // The owner worked all morning; brainrot got this feature at 14:00.
      final since = DateTime(2026, 12, 23, 14);
      final inFront = InFrontToday.of([
        record(
          'Orca',
          '/Applications/Orca.app',
          DateTime(2026, 12, 23, 8),
          const Duration(hours: 4),
        ),
        // In front across the start of the count: only the part after it.
        record(
          'Orca',
          '/Applications/Orca.app',
          DateTime(2026, 12, 23, 13, 50),
          const Duration(minutes: 30),
        ),
      ], since: since);
      expect(
        inFront.counted('/Applications/Orca.app', 'Orca'),
        const Duration(minutes: 20),
      );
      expect(
        inFront.wholeDay('/Applications/Orca.app', 'Orca'),
        const Duration(hours: 4, minutes: 30),
        reason: '"Hôm nay chưa mở" still means the whole day',
      );
      final today = BackgroundDay(day: DateTime(2026, 12, 23), since: since);
      today.apps['/Applications/Orca.app'] = BackgroundAppDay(
        name: 'Orca',
        running: const Duration(hours: 1),
      );
      final rows = backgroundRows(
        sample: grouped([
          process(
            '/Applications/Orca.app/Contents/MacOS/Orca',
            pid: 300,
            cpu: Duration.zero,
            memory: 1,
            bundle: '/Applications/Orca.app',
            bundleName: 'Orca',
          ),
        ]),
        today: today,
        inFront: inFront,
      );
      expect(rows.single.background, const Duration(minutes: 40));
      expect(rows.single.openedToday, isTrue);
    });

    test('rows sort by what was asked, names deciding between equals', () {
      BackgroundRow row(String name, int cpu, int memory, int background) =>
          BackgroundRow(
            key: name,
            name: name,
            background: Duration(minutes: background),
            cpu: Duration(minutes: cpu),
            memory: memory,
            memoryIsApproximate: false,
            openedToday: false,
            processes: const [],
          );
      final rows = [row('B', 1, 9, 2), row('A', 3, 7, 2), row('C', 1, 8, 5)];
      expect(
        [for (final r in sortedRows(rows, BackgroundSort.cpu)) r.name],
        ['A', 'B', 'C'],
      );
      expect(
        [for (final r in sortedRows(rows, BackgroundSort.memory)) r.name],
        ['B', 'C', 'A'],
      );
      expect(
        [for (final r in sortedRows(rows, BackgroundSort.background)) r.name],
        ['C', 'A', 'B'],
      );
    });
  });

  group('the line in the Day view', () {
    test('counts the running apps without the one in front', () {
      final facts = lineOfSample(
        grouped([orbstack(), orbstackHelper(), telegram(), tailscale()]),
        frontName: 'Telegram',
      )!;
      expect(facts.count, 2);
      expect(facts.topApp, 'OrbStack');
      expect(facts.topMemory, 6620000000);
    });

    test('the app in front is found by its path when names differ', () {
      final acme = process(
        '/opt/acme/build/mac/Acme.app/Contents/MacOS/Acme',
        pid: 90,
        cpu: Duration.zero,
        memory: 1,
        bundle: '/opt/acme/build/mac/Acme.app',
        bundleName: 'Acme',
      );
      final facts = lineOfSample(
        grouped([acme, telegram()]),
        frontPath: '/opt/acme/build/mac/Acme.app',
        frontName: 'AcmeMac',
      )!;
      expect(facts.count, 1);
      expect(facts.topApp, 'Telegram');
    });

    test('says nothing without running apps', () {
      expect(lineOfSample(grouped([node()])), isNull);
    });

    test('a stored day speaks from its records', () {
      final day = BackgroundDay(
        day: DateTime(2026, 12, 22),
        since: DateTime(2026, 12, 22, 8),
      );
      day.apps['a'] = BackgroundAppDay(name: 'OrbStack', maxMemory: 100);
      day.apps['b'] = BackgroundAppDay(name: 'Telegram', maxMemory: 900);
      final facts = lineOfDay(day)!;
      expect(facts.count, 2);
      expect(facts.topApp, 'Telegram');
    });
  });
}
