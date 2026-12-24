import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import '../ui/gradle_model.dart';
import '../ui/volume_model.dart';
import 'tool_output.dart';
import 'volume_stat.dart';

/// One helper of Gradle that may be stopped. The pid alone could belong to
/// another program a moment later; with the start time it cannot.
class RunningHelper {
  const RunningHelper(this.helper, {required this.pid, required this.start});

  final GradleHelper helper;
  final int pid;
  final int start;
}

/// Who holds Gradle's cache, as far as stopping is concerned.
sealed class GradleHold {
  const GradleHold();
}

/// Only idle helpers do: stopping [helpers] would set the cache free.
class HeldByIdle extends GradleHold {
  const HeldByIdle(this.helpers);
  final List<RunningHelper> helpers;
}

/// A build is running, or it is not certain that none is.
class HeldByBuild extends GradleHold {
  const HeldByBuild();
}

/// Something else holds it too, so stopping Gradle would not be enough.
class HeldByOthers extends GradleHold {
  const HeldByOthers(this.helpers);

  /// Those of the holders that are Gradle's helpers after all.
  final List<RunningHelper> helpers;
}

/// Tells an idle Gradle from a running build, and stops the idle one.
///
/// This app stops no other program. It may stop these because Gradle leaves
/// them running for hours without a window, needs neither of them while it
/// does not build, and starts both again by itself.
///
/// Everything is asked from the system: the command lines from ps, the
/// sockets from lsof, the executable, owner, start and CPU time from the
/// kernel. Idle takes every sign; a single doubt means that a build runs.
class GradleDaemons {
  GradleDaemons({
    required this.processes,
    Future<List<TcpSocket>?> Function()? sockets,
    this.facts = processFactsOf,
    this.executable = executableOf,
    this.terminate = _terminate,
    this.cpuWindow = const Duration(seconds: 2),
    this.stopLimit = const Duration(seconds: 15),
    this.logLimit = 64 * 1024 * 1024,
  }) : sockets = sockets ?? _readSockets;

  /// The command line of every process; null when that could not be read.
  final Future<List<ProcessLine>?> Function() processes;
  final Future<List<TcpSocket>?> Function() sockets;
  final ProcessFacts? Function(int pid) facts;
  final String? Function(int pid) executable;
  final void Function(int pid) terminate;

  /// How long the CPU time is watched.
  final Duration cpuWindow;

  /// How long a helper gets to end by itself.
  final Duration stopLimit;

  /// How far back in a daemon's log the mark is searched, in bytes. A build
  /// may print a lot after it.
  final int logLimit;

  /// The share of one core below which a helper counts as standing still. An
  /// idle Java is never quite idle: here it takes about 1 %. A build that
  /// waits takes as little, so this is the weakest of the signs.
  static const double idleShare = 0.05;

  /// Asked politely, never forced: SIGTERM lets Gradle finish its files.
  static void _terminate(int pid) => Process.killPid(pid);

  static Future<List<TcpSocket>?> _readSockets() async {
    final text = await outputOf('/usr/sbin/lsof', const [
      '-nP',
      '-iTCP',
      '-F',
      'pcnT',
    ]);
    return text == null ? null : parseTcpSockets(text);
  }

  /// Looks at the processes [holders] that hold the cache. [open] is the
  /// table of open files, which knows where a daemon writes its log.
  Future<GradleHold> examine(Set<int> holders, List<OpenFile> open) async {
    final before = await _table();
    if (before == null) return const HeldByBuild();
    final helpers = [for (final pid in holders) ?_helperAt(pid, before[pid])];
    final rest = holders.difference({for (final held in helpers) held.pid});
    if (!rest.every((pid) => isGradleBuild(before[pid] ?? ''))) {
      return HeldByOthers(helpers);
    }
    if (rest.isNotEmpty) return const HeldByBuild();

    // The Kotlin daemon works for every Gradle daemon there is, so then all
    // of them have to be idle, also those that have another cache.
    final daemons = _pidsOf(GradleHelper.gradle, before);
    if (!helpers.any((held) => held.helper == GradleHelper.kotlin)) {
      daemons.retainAll(holders);
    }
    final watched = {for (final helper in helpers) helper.pid, ...daemons};
    final watch = Stopwatch()..start();
    final factsBefore = {for (final pid in watched) pid: facts(pid)};
    await Future<void>.delayed(cpuWindow);
    final allowed = math.max(
      1,
      (watch.elapsedMicroseconds * idleShare).round(),
    );
    for (final MapEntry(key: pid, value: before) in factsBefore.entries) {
      final now = facts(pid);
      if (before == null || now == null || now.start != before.start) {
        return const HeldByBuild();
      }
      if ((now.cpu - before.cpu).inMicroseconds > allowed) {
        return const HeldByBuild();
      }
    }

    // The rest changes the moment a build begins, so it is asked last, and
    // what shows a build first comes at the very end: the client that starts
    // it is running before it connects, and long before the log knows.
    final connections = await sockets();
    for (final pid in daemons) {
      if (!await _saysIdle(pid, open)) return const HeldByBuild();
    }
    final after = await _table();
    if (after == null || connections == null) return const HeldByBuild();
    if (after.values.any(isGradleBuild)) return const HeldByBuild();
    if (helpers.any((held) => held.helper == GradleHelper.kotlin) &&
        !daemons.containsAll(_pidsOf(GradleHelper.gradle, after))) {
      return const HeldByBuild();
    }
    final kotlin = _pidsOf(GradleHelper.kotlin, after);
    if (daemons.any((pid) => hasClient(pid, connections, kotlin))) {
      return const HeldByBuild();
    }
    return HeldByIdle(helpers);
  }

  /// Asks [helpers] to end and waits. Returns those that did not; one that is
  /// gone already, or whose pid belongs to another program now, is no longer
  /// touched.
  Future<List<RunningHelper>> stop(List<RunningHelper> helpers) async {
    for (final helper in helpers) {
      if (_isStillThere(helper) && _isJava(helper.pid)) terminate(helper.pid);
    }
    final watch = Stopwatch()..start();
    while (true) {
      final left = helpers.where(_isStillThere).toList();
      if (left.isEmpty || watch.elapsed >= stopLimit) return left;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  bool _isStillThere(RunningHelper helper) {
    final now = facts(helper.pid);
    return now != null && now.start == helper.start && now.uid == currentUid();
  }

  /// The helper that runs as [pid], when it is one and may be stopped: the
  /// class in its command line, a java according to the kernel, and the
  /// user's own.
  RunningHelper? _helperAt(int pid, String? line) {
    final helper = gradleHelperOf(line ?? '');
    final known = facts(pid);
    if (helper == null || known == null || known.uid != currentUid()) {
      return null;
    }
    if (!_isJava(pid)) return null;
    return RunningHelper(helper, pid: pid, start: known.start);
  }

  bool _isJava(int pid) => executable(pid)?.split('/').last == 'java';

  Future<Map<int, String>?> _table() async {
    final lines = await processes();
    if (lines == null) return null;
    return {for (final process in lines) process.pid: process.line};
  }

  Set<int> _pidsOf(GradleHelper helper, Map<int, String> table) => {
    for (final MapEntry(key: pid, value: line) in table.entries)
      if (gradleHelperOf(line) == helper && _isJava(pid)) pid,
  };

  /// Whether the last thing the daemon [pid] wrote about itself is that it is
  /// idle. It keeps its log open, which lies in the folder of its version in
  /// `daemon` in its Gradle home.
  Future<bool> _saysIdle(int pid, List<OpenFile> open) async {
    final name = RegExp('/daemon/[^/]+/daemon-$pid\\.out\\.log\$');
    final logs = {
      for (final file in open)
        if (file.pid == pid && name.hasMatch(file.path)) file.path,
    };
    final start = facts(pid)?.start;
    if (logs.length != 1 || start == null) return false;
    try {
      final mark = await _lastMark(File(logs.single));
      // An older one was left by another daemon that had the same pid.
      return mark != null &&
          mark.isIdle &&
          mark.at.microsecondsSinceEpoch >= start;
    } catch (_) {
      return false; // Nothing of what is in the log may get out, not even so.
    }
  }

  /// Reads the log backwards, piece by piece, until a mark turns up.
  Future<DaemonMark?> _lastMark(File log) async {
    const piece = 256 * 1024;
    final file = await log.open();
    try {
      var end = await file.length();
      final stopAt = math.max(0, end - logLimit);
      // The beginning of a line whose rest was in the piece before.
      var rest = '';
      while (end > stopAt) {
        final start = math.max(stopAt, end - piece);
        await file.setPosition(start);
        final text = latin1.decode(await file.read(end - start)) + rest;
        // The first line may have begun before this piece; it waits.
        final firstBreak = start == 0 ? -1 : text.indexOf('\n');
        if (start > 0 && firstBreak < 0) {
          rest = text.length > piece ? '' : text;
        } else {
          final mark = lastMarkIn(text.substring(firstBreak + 1));
          if (mark != null) return mark;
          rest = text.substring(0, firstBreak + 1);
        }
        end = start;
      }
      return null;
    } finally {
      await file.close();
    }
  }
}
