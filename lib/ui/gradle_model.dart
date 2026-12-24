/// What the "Volume" tab knows about the helpers of Gradle that stay behind
/// after a build and hold its cache.
///
/// Pure functions and values, without Flutter imports, like volume_model.dart.
/// gradle_daemons.dart looks at the processes and stops them.
library;

/// The only two programs this app ever stops. Both run in the background
/// without a window, and Gradle starts both again by itself.
enum GradleHelper {
  gradle('Gradle', 'org.gradle.launcher.daemon.bootstrap.GradleDaemon'),
  kotlin('Kotlin', 'org.jetbrains.kotlin.daemon.KotlinCompileDaemon');

  const GradleHelper(this.label, this.mainClass);

  /// What to call it: its process is a "java" like many others.
  final String label;
  final String mainClass;
}

/// Which helper the command line [line] starts: the one whose main class is
/// a whole argument of it, not a part of another word or of a path.
GradleHelper? gradleHelperOf(String line) {
  final arguments = line.split(_space).toSet();
  for (final helper in GradleHelper.values) {
    if (arguments.contains(helper.mainClass)) return helper;
  }
  return null;
}

final RegExp _space = RegExp(r'\s+');

/// Whether the command line [line] is part of a running build: a worker, or
/// the gradle or gradlew that somebody waits for. Newer versions start these
/// two from a jar and do not name the class.
bool isGradleBuild(String line) => _build.hasMatch(line);

final RegExp _build = RegExp(
  r'(^|[\s.])(GradleWorkerMain|GradleWrapperMain|GradleMain)(\s|$)'
  r'|gradle-wrapper\.jar|gradle-cli-main-[^/\s]*\.jar',
);

/// What a daemon wrote about itself, and when.
typedef DaemonMark = ({bool isIdle, DateTime at});

/// The last mark in [text], a piece of a daemon's log; null when it has
/// none. Only this line is looked for: the log also has the output of
/// builds, which may print anything.
DaemonMark? lastMarkIn(String text) {
  final last = _mark.allMatches(text).lastOrNull;
  final at = DateTime.tryParse(last?.group(1) ?? '');
  return at == null ? null : (isIdle: last!.group(2) == 'idle', at: at);
}

final RegExp _mark = RegExp(
  r'^(\d[-\d]+T[\d:.]+[+-]\d+) \[\w+\] '
  r'\[org\.gradle\.launcher\.daemon\.[\w.]+\] '
  r'Marking the daemon as (idle|busy)\b',
  multiLine: true,
);

/// One TCP socket as `lsof -F pcnT` reports it.
class TcpSocket {
  const TcpSocket({required this.pid, required this.name, this.state = ''});

  final int pid;

  /// "127.0.0.1:62565" for one that listens, "127.0.0.1:62577->127.0.0.1:62565"
  /// for a connection.
  final String name;

  /// "LISTEN", "ESTABLISHED" and so on.
  final String state;

  List<String> get _ends => name.split('->');
  bool get isListening => state == 'LISTEN';
  bool get isConnected => state == 'ESTABLISHED' && _ends.length == 2;

  /// Whether the other end is on this Mac as well.
  bool get isLocal {
    if (!isConnected) return false;
    final [here, there] = [for (final end in _ends) _hostOf(end)];
    return there == here || there.startsWith('127.') || there == '[::1]';
  }

  /// Whether [other] is the other end of this connection.
  bool isOtherEndOf(TcpSocket other) =>
      isConnected &&
      other.isConnected &&
      other._ends.reversed.join('->') == name;

  static String _hostOf(String end) => end.substring(0, end.lastIndexOf(':'));
}

/// Reads the field output of `lsof -nP -iTCP -F pcnT`: p is a process, n the
/// name of a socket, and the T lines after it say its state.
List<TcpSocket> parseTcpSockets(String output) {
  final sockets = <TcpSocket>[];
  var pid = 0;
  for (final line in output.split('\n')) {
    if (line.startsWith('p')) {
      pid = int.tryParse(line.substring(1)) ?? 0;
    } else if (line.startsWith('n') && line.contains(':')) {
      sockets.add(TcpSocket(pid: pid, name: line.substring(1)));
    } else if (line.startsWith('TST=') && sockets.isNotEmpty) {
      final last = sockets.removeLast();
      sockets.add(
        TcpSocket(pid: last.pid, name: last.name, state: line.substring(4)),
      );
    }
  }
  return sockets;
}

/// Whether somebody other than the Kotlin daemons in [kotlin] is connected
/// to the Gradle daemon [daemon] from this Mac, as the client of a running
/// build is. True as well when that cannot be told: when not even the socket
/// is seen on which every daemon waits for clients, or when nobody seems to
/// hold the other end.
bool hasClient(int daemon, Iterable<TcpSocket> sockets, Set<int> kotlin) {
  final own = sockets.where((socket) => socket.pid == daemon);
  if (!own.any((socket) => socket.isListening)) return true;
  return own.where((socket) => socket.isLocal).any((socket) {
    final others = {
      for (final other in sockets)
        if (other.isOtherEndOf(socket)) other.pid,
    };
    return others.isEmpty ||
        others.any((pid) => pid != daemon && !kotlin.contains(pid));
  });
}
