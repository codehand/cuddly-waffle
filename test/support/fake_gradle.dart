import 'dart:io';

import 'package:cuddly_waffle/services/gradle_daemons.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/gradle_model.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

const String gradleDaemonLine =
    '/opt/jdk/bin/java -Xmx512m -cp /x/gradle-daemon-main-8.14.3.jar '
    'org.gradle.launcher.daemon.bootstrap.GradleDaemon 8.14.3';
const String kotlinDaemonLine =
    '/opt/jdk/bin/java -cp /x/kotlin-compiler-embeddable-2.1.0.jar '
    'org.jetbrains.kotlin.daemon.KotlinCompileDaemon --daemon-runFilesPath /y';

/// One line of a daemon's log as Gradle writes it.
String markLine(String state, {DateTime? at}) {
  final time = (at ?? DateTime(2026, 12, 23, 10)).toUtc().toIso8601String();
  return '${time.substring(0, 23)}+0000 [INFO] '
      '[org.gradle.launcher.daemon.server.DaemonRegistryUpdater] '
      'Marking the daemon as $state, address: [port:62565]\n';
}

class FakeProcess {
  FakeProcess(
    this.line, {
    int? uid,
    this.executable = '/opt/jdk/bin/java',
    DateTime? start,
    this.obeys = true,
  }) : uid = uid ?? currentUid(),
       start = (start ?? DateTime(2026, 12, 23, 9)).microsecondsSinceEpoch;

  String line;
  int uid;
  String? executable;
  int start;

  /// Whether it ends when it is asked to.
  bool obeys;
  Duration cpu = const Duration(minutes: 3);

  /// Added every time somebody looks: a program at work.
  Duration cpuPerLook = Duration.zero;
}

/// A made-up Mac on which Gradle runs, or something like it. No signal ever
/// leaves it.
class FakeGradleMac {
  FakeGradleMac(this.logs);

  /// Where the daemons write their logs, really on the disk.
  final Directory logs;

  /// Null when ps or lsof fail.
  Map<int, FakeProcess>? processes = {};
  List<TcpSocket>? sockets = [];
  final List<OpenFile> open = [];

  /// The pids that were asked to end.
  final List<int> terminated = [];

  /// Runs before the sockets are read, which is after the CPU time.
  void Function()? later;

  late final GradleDaemons daemons = GradleDaemons(
    processes: () async => processes == null
        ? null
        : [
            for (final MapEntry(:key, :value) in processes!.entries)
              ProcessLine(pid: key, line: value.line),
          ],
    sockets: () async {
      later?.call();
      return sockets;
    },
    facts: (pid) {
      final process = processes?[pid];
      // The kernel says nothing about the processes of somebody else.
      if (process == null || process.uid != currentUid()) return null;
      process.cpu += process.cpuPerLook;
      return ProcessFacts(
        uid: process.uid,
        start: process.start,
        cpu: process.cpu,
      );
    },
    executable: (pid) => processes?[pid]?.executable,
    terminate: (pid) {
      terminated.add(pid);
      if (processes![pid]!.obeys) processes!.remove(pid);
    },
    cpuWindow: const Duration(milliseconds: 20),
    stopLimit: const Duration(milliseconds: 250),
    logLimit: 2 * 1024 * 1024,
  );

  File logOf(int pid) => File('${logs.path}/daemon/8.14.3/daemon-$pid.out.log');

  /// A Gradle daemon that has built something and waits for more.
  FakeProcess addGradle(int pid, {int port = 62565, String? log}) {
    logOf(pid)
      ..createSync(recursive: true)
      ..writeAsStringSync(log ?? markLine('busy') + markLine('idle'));
    open.add(OpenFile(pid: pid, command: 'java', path: logOf(pid).path));
    sockets!.add(TcpSocket(pid: pid, name: '127.0.0.1:$port', state: 'LISTEN'));
    return processes![pid] = FakeProcess(gradleDaemonLine);
  }

  FakeProcess addKotlin(int pid) =>
      processes![pid] = FakeProcess(kotlinDaemonLine);

  /// Both ends of one connection on this Mac.
  void connect(int from, int to, {int port = 62565, int by = 62577}) {
    sockets!.addAll([
      TcpSocket(
        pid: to,
        name: '127.0.0.1:$port->127.0.0.1:$by',
        state: 'ESTABLISHED',
      ),
      TcpSocket(
        pid: from,
        name: '127.0.0.1:$by->127.0.0.1:$port',
        state: 'ESTABLISHED',
      ),
    ]);
  }
}
