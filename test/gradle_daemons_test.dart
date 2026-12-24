import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/gradle_daemons.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/gradle_model.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'support/fake_gradle.dart';

const int gradle = 4711;
const int kotlin = 4712;
const int other = 4713;

void main() {
  late FakeGradleMac mac;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('volume_gradle_');
    addTearDown(() {
      Process.runSync('/bin/chmod', ['-R', 'u+rwX', folder.path]);
      folder.deleteSync(recursive: true);
    });
    mac = FakeGradleMac(folder);
  });

  Future<GradleHold> examine([Set<int> holders = const {gradle}]) =>
      mac.daemons.examine(holders, mac.open);

  Future<List<int>> idlePids([Set<int> holders = const {gradle}]) async {
    final hold = await examine(holders);
    expect(hold, isA<HeldByIdle>());
    return [for (final helper in (hold as HeldByIdle).helpers) helper.pid];
  }

  group('an idle Gradle', () {
    test('is known by all signs together', () async {
      mac.addGradle(gradle);
      expect(await idlePids(), [gradle]);
      expect(mac.terminated, isEmpty, reason: 'looking stops nothing');
    });

    test('may tick a little, as every Java does', () async {
      mac.addGradle(gradle).cpuPerLook = const Duration(microseconds: 200);
      expect(await idlePids(), [gradle]);
    });

    test('may talk to its Kotlin daemon and to the world outside', () async {
      mac
        ..addGradle(gradle)
        ..addKotlin(kotlin)
        ..connect(gradle, kotlin, port: 17555, by: 62600)
        ..sockets!.add(
          const TcpSocket(
            pid: gradle,
            name: '192.168.1.7:50000->151.101.2.1:443',
            state: 'ESTABLISHED',
          ),
        );
      expect(await idlePids({gradle, kotlin}), [gradle, kotlin]);
    });

    test('is not kept busy by a connection that has ended', () async {
      mac
        ..addGradle(gradle)
        ..sockets!.add(
          const TcpSocket(
            pid: gradle,
            name: '127.0.0.1:62565->127.0.0.1:50001',
            state: 'CLOSE_WAIT',
          ),
        );
      expect(await idlePids(), [gradle]);
    });
  });

  group('one sign alone makes it a running build:', () {
    final signs = <String, void Function()>{
      'its log says busy': () =>
          mac.logOf(gradle).writeAsStringSync(markLine('busy')),
      'its log says busy after idle': () => mac
          .logOf(gradle)
          .writeAsStringSync(markLine('idle') + markLine('busy')),
      'its log says nothing': () =>
          mac.logOf(gradle).writeAsStringSync('Daemon server started.\n'),
      'its log only quotes the mark': () => mac
          .logOf(gradle)
          .writeAsStringSync(
            '${markLine('busy')}'
            'Marking the daemon as idle\n'
            'my build prints ${markLine('idle')}',
          ),
      'the mark is older than the daemon': () => mac
          .logOf(gradle)
          .writeAsStringSync(markLine('idle', at: DateTime(2026, 12, 20))),
      'the mark is farther back than anybody would look': () => mac
          .logOf(gradle)
          .writeAsStringSync(markLine('idle') + 'x\n' * (2 << 20)),
      'its log cannot be read': () =>
          Process.runSync('/bin/chmod', ['000', mac.logOf(gradle).path]),
      'its log is gone': () => mac.logOf(gradle).deleteSync(),
      'it has no log open': () => mac.open.clear(),
      'only the log of another daemon is open': () {
        mac.addGradle(other, port: 1);
        mac.open
          ..removeWhere((file) => file.pid == gradle)
          ..add(
            OpenFile(pid: gradle, command: 'java', path: mac.logOf(other).path),
          );
      },
      'a client is connected': () => mac.connect(other, gradle),
      'somebody unknown is connected': () => mac
        ..connect(other, gradle)
        ..sockets!.removeLast(),
      'the socket it waits on is not seen': () => mac.sockets!.clear(),
      'lsof fails': () => mac.sockets = null,
      'ps fails': () => mac.later = () => mac.processes = null,
      'a worker runs': () => mac.processes![other] = FakeProcess(
        '/opt/jdk/bin/java '
        "worker.org.gradle.process.internal.worker.GradleWorkerMain 'Daemon 1'",
      ),
      'somebody waits for gradlew': () => mac.processes![other] = FakeProcess(
        '/opt/jdk/bin/java -classpath /p/gradle/wrapper/gradle-wrapper.jar '
        'org.gradle.wrapper.GradleWrapperMain build',
      ),
      'somebody waits for a gradlew of today': () =>
          mac.processes![other] = FakeProcess(
            '/opt/jdk/bin/java -jar /p/gradle/wrapper/gradle-wrapper.jar build',
          ),
      'somebody waits for gradle': () => mac.processes![other] = FakeProcess(
        '/opt/jdk/bin/java -cp /g/gradle-launcher-7.6.jar '
        'org.gradle.launcher.GradleMain build',
      ),
      'somebody waits for a gradle of today': () =>
          mac.processes![other] = FakeProcess(
            '/opt/jdk/bin/java -jar /g/lib/gradle-gradle-cli-main-8.14.3.jar x',
          ),
      'its CPU time grows': () =>
          mac.processes![gradle]!.cpuPerLook = const Duration(milliseconds: 50),
      'another program took its pid while looking': () {
        final looks = <int>[];
        mac.processes![gradle] = _Replaced(looks);
      },
    };
    for (final MapEntry(key: name, value: turn) in signs.entries) {
      test(name, () async {
        mac.addGradle(gradle);
        turn();
        expect(await examine(), isA<HeldByBuild>());
      });
    }

    test('a build that begins while looking', () async {
      mac.addGradle(gradle);
      mac.later = () => mac
          .logOf(gradle)
          .writeAsStringSync(markLine('busy'), mode: FileMode.append);
      expect(await examine(), isA<HeldByBuild>());
    });
  });

  group('the Kotlin daemon', () {
    test('is idle without any Gradle daemon', () async {
      mac.addKotlin(kotlin);
      expect(await idlePids({kotlin}), [kotlin]);
    });

    test('is busy while its own CPU time grows', () async {
      mac.addKotlin(kotlin).cpuPerLook = const Duration(milliseconds: 50);
      expect(await examine({kotlin}), isA<HeldByBuild>());
    });

    test('waits for every Gradle daemon, but only itself is meant', () async {
      mac
        ..addKotlin(kotlin)
        ..addGradle(other);
      expect(await idlePids({kotlin}), [kotlin]);
      mac.connect(9999, other);
      expect(await examine({kotlin}), isA<HeldByBuild>());
    });

    test('is not idle when a Gradle daemon comes while looking', () async {
      mac.addKotlin(kotlin);
      mac.later = () => mac.addGradle(other);
      expect(await examine({kotlin}), isA<HeldByBuild>());
    });
  });

  test(
    'a Gradle daemon with another cache is left alone, busy or not',
    () async {
      mac
        ..addGradle(gradle)
        ..addGradle(other, port: 2, log: markLine('busy'))
        ..connect(9999, other, port: 2);
      expect(await idlePids(), [gradle]);
    },
  );

  group('somebody else holds the cache as well:', () {
    final others = <String, FakeProcess>{
      'an editor': FakeProcess(
        '/Applications/Editor.app/Contents/MacOS/editor',
        executable: '/Applications/Editor.app/Contents/MacOS/editor',
      ),
      'another java': FakeProcess('/opt/jdk/bin/java -jar /p/server.jar'),
      'a class with a longer name': FakeProcess(
        '${gradleDaemonLine}s'.replaceAll(
          'GradleDaemon 8.14.3s',
          'GradleDaemonTest',
        ),
      ),
      'a class in another package': FakeProcess(
        '/opt/jdk/bin/java my.${GradleHelper.gradle.mainClass}',
      ),
      'a file with the name of the class': FakeProcess(
        '/opt/jdk/bin/java -jar /p/${GradleHelper.kotlin.mainClass} '
        '${GradleHelper.gradle.mainClass}.log',
      ),
      'a program that only says the class': FakeProcess(
        gradleDaemonLine,
        executable: '/usr/bin/tail',
      ),
      'one whose executable nobody knows': FakeProcess(
        gradleDaemonLine,
        executable: null,
      ),
      'the daemon of another user': FakeProcess(
        gradleDaemonLine,
        uid: currentUid() + 1,
      ),
    };
    for (final MapEntry(key: name, value: process) in others.entries) {
      test(name, () async {
        mac.addGradle(gradle);
        mac.processes![other] = process;
        expect(await examine({gradle, other}), isA<HeldByOthers>());
      });
    }

    test('one that is gone meanwhile', () async {
      mac.addGradle(gradle);
      expect(await examine({gradle, other}), isA<HeldByOthers>());
    });

    test('but a worker of Gradle is a running build', () async {
      mac.addGradle(gradle);
      mac.processes![other] = FakeProcess(
        '/opt/jdk/bin/java '
        'worker.org.gradle.process.internal.worker.GradleWorkerMain',
      );
      expect(await examine({gradle, other}), isA<HeldByBuild>());
    });
  });

  group('stopping', () {
    Future<List<RunningHelper>> helpers() async {
      final hold = await examine({gradle, kotlin});
      return (hold as HeldByIdle).helpers;
    }

    setUp(() {
      mac
        ..addGradle(gradle)
        ..addKotlin(kotlin)
        ..addGradle(other, port: 3);
    });

    test('asks each once and waits until they are gone', () async {
      expect(await mac.daemons.stop(await helpers()), isEmpty);
      expect(mac.terminated, [gradle, kotlin]);
    });

    test('says who does not end, and never asks twice', () async {
      mac.processes![kotlin]!.obeys = false;
      final left = await mac.daemons.stop(await helpers());
      expect([for (final helper in left) helper.helper], [GradleHelper.kotlin]);
      expect(mac.terminated, [gradle, kotlin]);
    });

    test('never touches a pid that belongs to another program now', () async {
      final found = await helpers();
      mac.processes![gradle] = FakeProcess(
        gradleDaemonLine,
        start: DateTime(2026, 12, 23, 11),
      );
      mac.processes![kotlin]!.executable = '/bin/zsh';
      mac.processes![kotlin]!.obeys = false;
      final left = await mac.daemons.stop(found);
      expect(mac.terminated, isEmpty);
      expect([for (final helper in left) helper.pid], [kotlin]);
    });

    test('has nothing to do for one that ended by itself', () async {
      final found = await helpers();
      mac.processes!
        ..remove(gradle)
        ..remove(kotlin);
      expect(await mac.daemons.stop(found), isEmpty);
      expect(mac.terminated, isEmpty);
    });
  });

  group('the mark in the log', () {
    test('is found however much a build printed after it', () async {
      // Pieces are read from the end; the mark lies across every border once.
      const piece = 256 * 1024;
      final mark = markLine('idle');
      for (final back in [0, 1, mark.length ~/ 2, mark.length - 1, 900000]) {
        mac = FakeGradleMac(mac.logs)
          ..addGradle(
            gradle,
            log:
                '${markLine('busy')}${'y' * 80}\n$mark'
                '${'z' * (piece - back % piece - 1)}\n${'x\n' * (back ~/ 2)}',
          );
        expect(await idlePids(), [gradle], reason: 'back $back');
      }
    });

    test('may stand before a line longer than any piece', () async {
      mac.addGradle(gradle, log: '${markLine('idle')}${'z' * 700000}\n');
      expect(await idlePids(), [gradle]);
    });

    test('is read with its time and its zone', () {
      const text =
          '2026-12-23T16:59:05.994+0700 [INFO] '
          '[org.gradle.launcher.daemon.server.DaemonRegistryUpdater] '
          'Marking the daemon as idle, address: [x]\n';
      final mark = lastMarkIn('noise\n$text')!;
      expect(mark.isIdle, isTrue);
      expect(mark.at.toUtc(), DateTime.utc(2026, 12, 23, 9, 59, 5, 994));
      expect(lastMarkIn('noise'), isNull);
    });
  });

  group('the real system', () {
    test('knows owner, start and CPU time of a process', () async {
      final process = await Process.start('/usr/bin/perl', [
        '-e',
        r'$i++ while time - $^T < 2; sleep 60',
      ]);
      addTearDown(process.kill);
      final first = processFactsOf(process.pid)!;
      expect(first.uid, currentUid());
      final started = DateTime.fromMicrosecondsSinceEpoch(first.start);
      expect(DateTime.now().difference(started).inSeconds, lessThan(5));

      await Future<void>.delayed(const Duration(milliseconds: 700));
      final second = processFactsOf(process.pid)!;
      expect(second.start, first.start);
      expect((second.cpu - first.cpu).inMilliseconds, greaterThan(200));
      // The same as the system's own tool, which counts in hundredths.
      final time = (await Process.run('/bin/ps', [
        '-o',
        'time=',
        '-p',
        '${process.pid}',
      ])).stdout.toString().trim();
      final seconds = double.parse(time.split(':').last);
      expect(
        processFactsOf(process.pid)!.cpu.inMilliseconds / 1000,
        closeTo(seconds, 0.3),
      );

      process.kill();
      await process.exitCode;
      expect(processFactsOf(process.pid), isNull);
      expect(processFactsOf(1), isNull, reason: 'it belongs to root');
    });

    test('knows who is connected to whom', () async {
      // A port that is free right now.
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = '${probe.port}';
      await probe.close();
      final server = await Process.start('/usr/bin/nc', [
        '-l',
        '127.0.0.1',
        port,
      ]);
      addTearDown(server.kill);
      final daemons = GradleDaemons(processes: () async => const []);
      Future<bool> hasOne([Set<int> kotlin = const {}]) async =>
          hasClient(server.pid, (await daemons.sockets())!, kotlin);
      final until = DateTime.now().add(const Duration(seconds: 20));
      while (await hasOne()) {
        // Not listening yet: nothing is known about it, which counts as one.
        expect(DateTime.now().isBefore(until), isTrue, reason: 'no server');
      }

      final client = await Process.start('/usr/bin/nc', ['127.0.0.1', port]);
      addTearDown(client.kill);
      // A server of nc stops listening once it has its client.
      while (!(await daemons.sockets())!.any(
        (socket) => socket.pid == client.pid && socket.isConnected,
      )) {
        expect(DateTime.now().isBefore(until), isTrue, reason: 'no client');
      }
      final sockets = [
        ...(await daemons.sockets())!,
        TcpSocket(pid: server.pid, name: '127.0.0.1:$port', state: 'LISTEN'),
      ];
      expect(hasClient(server.pid, sockets, const {}), isTrue);
      expect(
        hasClient(server.pid, sockets, {client.pid}),
        isFalse,
        reason: 'the Kotlin daemon is no client',
      );
    });

    test('ends a program with SIGTERM', () async {
      final process = await Process.start('/bin/sleep', ['60']);
      addTearDown(process.kill);
      GradleDaemons(processes: () async => const []).terminate(process.pid);
      expect(await process.exitCode, -ProcessSignal.sigterm.signalNumber);
    });
  });
}

/// A process whose start time changes between two looks.
class _Replaced extends FakeProcess {
  _Replaced(this.looks) : super(gradleDaemonLine);

  final List<int> looks;

  @override
  int get start => super.start + (looks..add(0)).length ~/ 3;
}
