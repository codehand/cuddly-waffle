import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../ui/docker_model.dart';
import '../ui/volume_model.dart';
import 'docker_socket.dart';
import 'gradle_daemons.dart';
import 'tool_output.dart';
import 'volume_stat.dart';

/// Measures what the known caches of volume_model.dart take up and clears
/// the ones that are safe to clear. The "Volume" tab shows it.
///
/// Everything happens under one home folder, which the constructor takes:
/// the real one in the app, a made-up one in tests. A test run can never
/// reach the real home, because [instance] refuses a home while FLUTTER_TEST
/// is set. Measuring is read-only; clearing deletes only inside the fixed,
/// verified folders of the catalog, never follows a link, never leaves the
/// volume, and refuses whatever any running program still uses.
class VolumeService extends ChangeNotifier {
  static VolumeService? _instance;
  static VolumeService get instance => _instance ??= VolumeService._app();

  /// Puts [service] in the place of the real one; null brings a new real one.
  @visibleForTesting
  static void useForTesting(VolumeService? service) => _instance = service;

  VolumeService._app()
    : this.forTesting(
        // A test build must not be able to reach the real home folder, so
        // under flutter test the service has no home at all and the tab says
        // it cannot measure. Tests that mean it build their own service, and
        // a careful run of a real build points BRAINROT_VOLUME_HOME at a
        // made-up home while the rest of the app lives in the real one.
        home: Platform.environment.containsKey('FLUTTER_TEST')
            ? null
            : Platform.environment['BRAINROT_VOLUME_HOME'] ??
                  Platform.environment['HOME'],
        resolveFolder: _folderFromChannel,
        // For a careful run of a test build against a real home: with this
        // set, the service refuses every clearing before it begins.
        clearingEnabled:
            Platform.environment['BRAINROT_VOLUME_READONLY'] != '1',
      );

  /// Lets tests stand in for the home folder, the storage, the clock and
  /// the tools. What is not given behaves like the real thing, except that
  /// [dockerSocket] replaces the fixed sockets and their daemon check, so a
  /// test can serve a made-up Docker and the real one is never pruned.
  /// [processes] gets whether the environment is asked for as well.
  @visibleForTesting
  VolumeService.forTesting({
    required String? home,
    Directory? folder,
    Future<String?> Function()? resolveFolder,
    DateTime Function()? now,
    Future<int?> Function(VolumeEntry entry)? sizer,
    Future<({int total, int free})?> Function()? df,
    Future<List<OpenFile>?> Function()? lsof,
    Future<List<ProcessLine>?> Function(bool withEnvironment)? processes,
    String? Function(int pid) executable = executableOf,
    Future<DockerState?> Function()? docker,
    String? dockerSocket,
    this.dockerLimit = DockerSocket.defaultChangeLimit,
    GradleDaemons? gradle,
    this.clearingEnabled = true,
  }) : _home = _normalizeHome(home),
       _homeAsGiven = home,
       _resolveFolder = resolveFolder ?? (() async => folder?.path),
       _now = now ?? DateTime.now,
       _sizer = sizer,
       _df = df,
       _lsof = lsof,
       _processes = processes,
       _executable = executable,
       _docker = docker,
       _dockerSocket = dockerSocket {
    _gradle =
        gradle ??
        GradleDaemons(processes: () => _readProcesses(withEnvironment: false));
  }

  /// Home as the checks expect it: absolute, no trailing slash, and resolved
  /// once, so a temp folder under /var (a link to /private/var) works. Below
  /// home no link is ever accepted.
  static String? _normalizeHome(String? home) {
    if (home == null || !home.startsWith('/')) return null;
    var path = home;
    try {
      path = Directory(home).resolveSymbolicLinksSync();
    } catch (_) {
      return null;
    }
    while (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return path;
  }

  /// The channel of BackgroundSampler.swift; `storageDirectory` answers with
  /// Application Support of this bundle id, so a build under another id
  /// never touches the real measurements.
  static const MethodChannel _channel = MethodChannel(
    'brainrot/background_apps',
  );

  /// A measurement older than this is measured again when the tab opens.
  static const Duration staleAfter = Duration(hours: 1);

  /// At most this many folders are measured at once: the tab may be slow,
  /// the Mac may not.
  static const int measureConcurrency = 2;

  final String? _home;

  /// Home before links in it were resolved. The command lines of programs
  /// carry this spelling.
  final String? _homeAsGiven;
  final Future<String?> Function() _resolveFolder;
  final DateTime Function() _now;
  final Future<int?> Function(VolumeEntry entry)? _sizer;
  final Future<({int total, int free})?> Function()? _df;
  final Future<List<OpenFile>?> Function()? _lsof;
  final Future<List<ProcessLine>?> Function(bool withEnvironment)? _processes;
  final String? Function(int pid) _executable;
  final Future<DockerState?> Function()? _docker;
  final String? _dockerSocket;
  late final GradleDaemons _gradle;

  /// How long each request to Docker that deletes something may take.
  final Duration dockerLimit;

  /// False on a build that may only measure, never clear.
  final bool clearingEnabled;

  /// Whether this build knows a home folder to measure; under flutter test
  /// it never does.
  bool get available => _home != null;

  /// The home folder every path lies under, for the view and for tests.
  String? get home => _home;

  /// The last known sizes; null until the tab was first opened.
  VolumeMeasurement? get measurement => _measurement;
  VolumeMeasurement? _measurement;

  /// The entry ids being measured right now or waiting their turn.
  Set<String> get measuring => {..._queue, ..._active};
  final List<String> _queue = [];
  final Set<String> _active = {};
  final Map<String, Isolate> _isolates = {};

  /// Grows when the tab is left or a new round starts: answers of an older
  /// round are thrown away.
  int _generation = 0;
  bool _fullRound = false;
  bool _roundAnswered = false;

  /// The socket that gave the numbers of the Docker row since the tab was
  /// opened, null while none has. Only through this one is anything ever
  /// deleted: another Docker would lose what nobody was shown.
  DockerSocket? _answeringSocket;

  /// What Docker holds, null while it does not answer. The names of images
  /// in it are only ever kept here, in memory.
  DockerState? get docker => _dockerState;
  DockerState? _dockerState;

  /// Counts the readings of Docker, so that a late answer never replaces
  /// what a later question found out.
  int _dockerReading = 0;

  bool _loaded = false;
  Directory? _folder;

  /// The running clearing, finished or not; null before the first one.
  ClearRun? get clearing => _clearing;
  ClearRun? _clearing;

  /// The view calls this when the tab opens: show what is stored, and when
  /// it is older than [staleAfter], measure again in the background.
  Future<void> openTab() async {
    if (_home == null) return;
    _answeringSocket = null;
    _dockerState = null;
    final generation = _generation;
    await _loadStored();
    if (generation != _generation) return; // Left again in the meantime.
    final at = _measurement?.at;
    if (at == null || _now().difference(at) > staleAfter) {
      _startRound();
    } else {
      unawaited(_refreshDocker());
    }
  }

  /// "Đo lại": measures everything again.
  void remeasure() {
    if (_home == null) return;
    _startRound();
  }

  /// The view calls this when the tab is left: measuring stops, what is
  /// known stays.
  void closeTab() {
    _generation++;
    _fullRound = false;
    _queue.clear();
    _active.clear();
    for (final isolate in _isolates.values) {
      isolate.kill(priority: Isolate.immediate);
    }
    _isolates.clear();
  }

  void _startRound() {
    _generation++;
    for (final isolate in _isolates.values) {
      isolate.kill(priority: Isolate.immediate);
    }
    _isolates.clear();
    _active.clear();
    _measurement ??= VolumeMeasurement();
    _fullRound = true;
    _roundAnswered = false;
    _queue
      ..clear()
      ..addAll([
        for (final entry in volumeCatalog)
          if (!entry.isDocker) entry.id,
      ]);
    final generation = _generation;
    unawaited(
      _readDisk().then((disk) {
        if (generation != _generation || disk == null) return;
        _measurement!
          ..diskTotal = disk.total
          ..diskFree = disk.free;
        _saveStored();
        notifyListeners();
      }),
    );
    unawaited(_refreshDocker());
    _pump();
    notifyListeners();
  }

  /// Asks Docker what it holds. Without an answer the row goes away.
  Future<DockerState?> _refreshDocker() async {
    final generation = _generation;
    final reading = ++_dockerReading;
    final answer = await _readDocker();
    if (generation == _generation && reading == _dockerReading) {
      _answeringSocket = answer?.socket;
      _dockerState = answer?.state;
      (_measurement ??= VolumeMeasurement()).docker = answer?.state.usage;
      _saveStored();
      notifyListeners();
    }
    return answer?.state;
  }

  /// Measures one entry again, after its clearing.
  void _remeasureEntry(String id) {
    if (_home == null) return;
    _measurement ??= VolumeMeasurement();
    // Also when it is being measured right now: that began before the
    // clearing and ends with a number from before it.
    if (!_queue.contains(id)) _queue.add(id);
    final generation = _generation;
    unawaited(
      _readDisk().then((disk) {
        if (generation != _generation || disk == null) return;
        _measurement!
          ..diskTotal = disk.total
          ..diskFree = disk.free;
        notifyListeners();
      }),
    );
    _pump();
    notifyListeners();
  }

  void _pump() {
    while (_active.length < measureConcurrency) {
      final next = _queue.indexWhere((id) => !_active.contains(id));
      if (next < 0) break;
      final id = _queue.removeAt(next);
      _active.add(id);
      final generation = _generation;
      unawaited(
        _measureEntry(entryOf(id)!, generation).then((answer) {
          if (generation != _generation) return;
          _active.remove(id);
          final measurement = _measurement!;
          if (answer != null) {
            _roundAnswered = true;
            if (answer.bytes case final bytes?) {
              measurement.bytes[id] = bytes;
            } else {
              measurement.bytes.remove(id);
            }
            answer.unreadable
                ? measurement.unreadable.add(id)
                : measurement.unreadable.remove(id);
          }
          if (_fullRound && _queue.isEmpty && _active.isEmpty) {
            _fullRound = false;
            // A round where every measuring failed is none: without a time
            // it does not count as fresh, so the next open tries again.
            if (_roundAnswered) measurement.at = _now();
          }
          _saveStored();
          notifyListeners();
          _pump();
        }),
      );
    }
  }

  /// The size of [entry], with null bytes when none of its folders exists
  /// or macOS does not let them be read, which [unreadable] tells apart.
  /// The answer itself is null when measuring failed or was called off.
  Future<({int? bytes, bool unreadable})?> _measureEntry(
    VolumeEntry entry,
    int generation,
  ) async {
    if (_sizer case final sizer?) {
      return (bytes: await sizer(entry), unreadable: false);
    }
    final home = _home!;
    final relatives = _resolveRelatives(entry);
    if (relatives.isEmpty && entry.nested == null) {
      return (bytes: null, unreadable: false);
    }
    final port = ReceivePort();
    try {
      final isolate = await Isolate.spawn(measureIsolate, (
        port.sendPort,
        home,
        relatives,
        entry.nested,
      ), onExit: port.sendPort);
      if (generation != _generation) {
        // The tab was left while the isolate was being born; nobody else
        // can kill it any more, so it ends here.
        isolate.kill(priority: Isolate.immediate);
        return null;
      }
      _isolates[entry.id] = isolate;
      final answer = await port.first;
      _isolates.remove(entry.id);
      // Null is only the notice that the isolate ended without an answer.
      return answer is List
          ? (bytes: answer[0] as int?, unreadable: answer[1] as bool)
          : null;
    } catch (e) {
      debugPrint('Measuring ${entry.id} failed: $e');
      return null;
    } finally {
      port.close();
    }
  }

  /// The folders of [entry] as relative paths: the fixed ones that exist,
  /// and for an entry with a pattern the matching children of its fixed
  /// parent. Every one of them is verified again before anything reads or
  /// clears it. The folders of a [NestedPattern] are not among them:
  /// [findNested] looks for those, and never on this thread.
  List<String> _resolveRelatives(VolumeEntry entry) {
    final home = _home!;
    final relatives = [
      for (final path in entry.paths)
        if (lstatPath('$home/$path') != null) path,
    ];
    if (entry.patternParent case final parent?) {
      final suffix = entry.patternSuffix!;
      if (verifyRoot(home, parent) == null) {
        try {
          for (final child in Directory(
            '$home/$parent',
          ).listSync(followLinks: false)) {
            final name = child.path.substring(child.path.lastIndexOf('/') + 1);
            final relative = '$parent/$name';
            if (name.endsWith(suffix) && !relatives.contains(relative)) {
              relatives.add(relative);
            }
          }
        } catch (_) {}
      }
    }
    return relatives;
  }

  Future<({int total, int free})?> _readDisk() async {
    if (_df case final df?) return df();
    try {
      final result = await Process.run('/bin/df', [
        '-k',
        _home!,
      ]).timeout(const Duration(seconds: 10));
      if (result.exitCode != 0) return null;
      return parseDfOutput(result.stdout as String);
    } catch (_) {
      return null;
    }
  }

  /// The Docker sockets worth asking. Without a running daemon process they
  /// are not even tried.
  Future<List<String>> _dockerSockets() async {
    if (_dockerSocket case final socket?) return [socket];
    final home = _home;
    if (home == null) return const [];
    final daemon = await Process.run('/usr/bin/pgrep', [
      '-f',
      'OrbStack|com.docker.backend',
    ]);
    if (daemon.exitCode != 0) return const [];
    return [
      for (final relative in [
        '.orbstack/run/docker.sock',
        '.docker/run/docker.sock',
      ])
        if (lstatPath('$home/$relative') != null) '$home/$relative',
    ];
  }

  /// The first Docker that answers, and what it holds.
  Future<({DockerState state, DockerSocket socket})?> _readDocker() async {
    if (_docker case final docker?) {
      final state = await docker();
      return state == null ? null : (state: state, socket: DockerSocket(''));
    }
    try {
      for (final path in await _dockerSockets()) {
        final socket = DockerSocket(path, changeLimit: dockerLimit);
        final state = await socket.readState();
        if (state != null) return (state: state, socket: socket);
      }
    } catch (_) {}
    return null;
  }

  /// Starts pruning Docker's untagged images and build cache, after the
  /// view has asked the owner. Volumes and containers are never touched.
  /// Throws while Docker does not answer; the view shows no button then.
  ClearRun startDockerPrune() {
    final socket = _answeringSocket;
    if (socket == null) throw StateError('Docker does not answer');
    final run = _begin(VolumeEntry.dockerId, _dockerState?.usage.prunable ?? 0);
    unawaited(_runDockerPrune(socket, run));
    return run;
  }

  Future<void> _runDockerPrune(DockerSocket socket, ClearRun run) async {
    run._startDeleting();
    final freed = await socket.prune();
    if (freed == null) {
      run._refuse(ClearTrouble.dockerFailed);
    } else {
      run._finish(stopped: false, freed: freed);
    }
    unawaited(_refreshDocker()); // What the row says is stale now.
    notifyListeners();
  }

  /// Starts deleting one image that no container uses, after the view has
  /// asked the owner about exactly this [image] with exactly these names.
  /// Throws while Docker does not answer; the view shows no button then.
  ClearRun startImageDelete(DockerImage image) {
    final socket = _answeringSocket;
    if (socket == null) throw StateError('Docker does not answer');
    final run = _begin(VolumeEntry.dockerId, image.ownBytes);
    unawaited(_runImageDelete(socket, image, run));
    return run;
  }

  Future<void> _runImageDelete(
    DockerSocket socket,
    DockerImage image,
    ClearRun run,
  ) async {
    // Docker does not say what a deleted image freed, only what all of them
    // hold together, everything shared counted once.
    final before = (await socket.readState())?.totalBytes;
    final isDeleted = await _deleteNames(socket, image, run);
    final after = (await _refreshDocker())?.totalBytes;
    if (isDeleted) {
      run._finish(
        stopped: false,
        freed: before == null || after == null
            ? null
            : math.max(0, before - after),
      );
    }
    notifyListeners();
  }

  /// Takes the names of [image] away one by one; Docker deletes the image
  /// with its last one. Returns whether none is left; if not, [run] knows
  /// why.
  ///
  /// Before every single name it looks again. Docker protects an image in
  /// use only from losing its last name, and a name may have moved on to a
  /// newer image since the owner said yes.
  Future<bool> _deleteNames(
    DockerSocket socket,
    DockerImage image,
    ClearRun run,
  ) async {
    final expected = {...image.names};
    try {
      while (true) {
        final names = (await socket.readNames())[image.id];
        // At first exactly the names that the dialog showed. Later some may
        // be gone, because Docker takes the digest of a name along with its
        // last tag, but never may there be another one.
        final isAsShown = run.removedNames.isEmpty
            ? names != null && setEquals(names.toSet(), expected)
            : names == null || expected.containsAll(names);
        if (!isAsShown) {
          run._refuse(ClearTrouble.imageChanged);
          return false;
        }
        if (names == null || names.isEmpty) return true;

        if (await _isUsed(socket, image, run)) return false;
        if (run._stopWished && run.phase == ClearPhase.checking) {
          run._finish(stopped: true, freed: 0);
          return false;
        }
        if (run.phase == ClearPhase.checking) run._startDeleting();
        switch (await socket.deleteImage(names.first)) {
          case HttpStatus.ok:
            expected.remove(names.first);
            run.removedNames.add(names.first);
          case HttpStatus.notFound:
            run._refuse(ClearTrouble.imageChanged);
            return false;
          case HttpStatus.conflict:
            // A container that came in between, most likely.
            if (!await _isUsed(socket, image, run)) {
              run._refuse(ClearTrouble.imageRefused);
            }
            return false;
          case final status:
            throw HttpException('answered $status');
        }
      }
    } catch (e) {
      // Only the kind of trouble: the message could name the image.
      debugPrint('Deleting an image failed: ${e.runtimeType}');
      run._refuse(
        run.phase == ClearPhase.checking
            ? ClearTrouble.dockerSilent
            : ClearTrouble.dockerFailed,
      );
      return false;
    }
  }

  /// Whether a container needs [image], running or not; [run] then says
  /// which.
  Future<bool> _isUsed(
    DockerSocket socket,
    DockerImage image,
    ClearRun run,
  ) async {
    final users = [
      for (final container in await socket.readContainers())
        if (container.uses(image.id, image.names)) container.name,
    ];
    if (users.isEmpty) return false;
    run.usedBy = users..sort();
    run._refuse(ClearTrouble.inUse);
    return true;
  }

  /// Every open file, mapped file and working directory; null when that
  /// could not be read. The whole table is far cheaper than walking a cache
  /// of a million files and asking about each.
  Future<List<OpenFile>?> _readOpenFiles() async {
    if (_lsof case final lsof?) return lsof();
    // +c 0 keeps command names whole; -n and -P skip every lookup.
    final text = await outputOf('/usr/sbin/lsof', const [
      '+c',
      '0',
      '-n',
      '-P',
      '-F',
      'pcn',
    ]);
    if (text == null) return null;
    // Its exit code says nothing: it is 1 whenever some process refused.
    // An empty table is a failure, because this app itself has files open.
    final open = parseLsofOutput(text);
    return open.isEmpty ? null : open;
  }

  /// The command line of every process; null when that could not be read.
  ///
  /// [withEnvironment] adds the environment of the user's own processes: a
  /// server may overwrite its command line, but the PATH that npx gave it
  /// still names its package.
  Future<List<ProcessLine>?> _readProcesses({
    required bool withEnvironment,
  }) async {
    if (_processes case final processes?) return processes(withEnvironment);
    final text = await outputOf('/bin/ps', [
      withEnvironment ? '-axwwE' : '-axww',
      '-o',
      'pid=,command=',
    ]);
    if (text == null) return null;
    final processes = parsePsOutput(text);
    return processes.isEmpty ? null : processes;
  }

  /// Starts clearing the entry with [id], after the view has asked the
  /// owner. Throws on an id that is not clearable and while another
  /// clearing runs; the view never offers either.
  ///
  /// [stopGradle] is the button "Dừng Gradle rồi dọn": when only idle helpers
  /// of Gradle hold its cache, they are asked to end first. No other entry
  /// has that.
  ClearRun startClear(String id, {bool stopGradle = false}) {
    final entry = entryOf(id);
    if (entry == null || entry.group != VolumeGroup.clearNow) {
      throw ArgumentError.value(id, 'id', 'not a clearable entry');
    }
    if (stopGradle && id != VolumeEntry.gradleId) {
      throw ArgumentError.value(id, 'id', 'nothing to stop for this entry');
    }
    if (_home == null) throw StateError('no home folder');
    final run = _begin(id, _measurement?.bytes[id] ?? 0);
    unawaited(_runClear(entry, run, stopGradle: stopGradle));
    return run;
  }

  /// The way every clearing begins, whatever it deletes: never on a build
  /// that may only look, and never while another one runs.
  ClearRun _begin(String entryId, int expectedBytes) {
    if (!clearingEnabled) {
      throw StateError('clearing is disabled in this build');
    }
    if (_clearing case final running? when !running.isFinished) {
      throw StateError('another clearing is running');
    }
    final run = ClearRun._(entryId, expectedBytes);
    _clearing = run;
    notifyListeners();
    return run;
  }

  Future<void> _runClear(
    VolumeEntry entry,
    ClearRun run, {
    bool stopGradle = false,
  }) async {
    final home = _home!;
    try {
      // The fixed folders, each verified: really a folder, no link anywhere
      // below home, same volume, owned by the user. One bad folder refuses
      // the whole entry; something is wrong then, and nothing gets touched.
      final relatives = _resolveRelatives(entry);
      final roots = <({String relative, bool removeRoot})>[];
      for (final relative in relatives) {
        final reason = verifyRoot(home, relative);
        if (reason != null) {
          run._refuse(ClearTrouble.unsafePath);
          return;
        }
        roots.add((relative: relative, removeRoot: false));
      }
      // The copies that photo analysis left behind: each is cleared whole,
      // and only when nothing uses it and nothing wrote to it for a while.
      final nested = entry.nested;
      final changedAt = <String, int>{};
      int? quietBefore;
      if (nested != null) {
        final search = await _searchInIsolate(home, nested);
        if (search.unreadable) {
          run._refuse(ClearTrouble.unreadable);
          return;
        }
        if (search.unsafe) {
          run._refuse(ClearTrouble.unsafePath);
          return;
        }
        for (final folder in search.found) {
          roots.add((relative: folder.relative, removeRoot: true));
          changedAt[folder.relative] = folder.changedAt;
        }
        quietBefore =
            _now().subtract(nested.quietFor).millisecondsSinceEpoch ~/ 1000;
      }
      if (entry.perChild) {
        // ~/.npm/_npx holds independent subfolders; each is cleared whole,
        // and only when no running process uses it or was started from it.
        final parent = roots.isEmpty ? null : roots.first;
        roots.clear();
        if (parent != null) {
          try {
            for (final child in Directory(
              '$home/${parent.relative}',
            ).listSync(followLinks: false)) {
              final facts = lstatPath(child.path);
              if (facts == null || !facts.isDirectory) continue;
              final name = child.path.substring(
                child.path.lastIndexOf('/') + 1,
              );
              roots.add((
                relative: '${parent.relative}/$name',
                removeRoot: true,
              ));
            }
          } catch (_) {}
        }
      }
      if (roots.isEmpty) {
        run._finish(stopped: false, freed: 0);
        return;
      }

      // What is in use is not cleared, and it is looked up right before
      // deleting: open and mapped files, working directories, and programs
      // started from there.
      final allOpen = await _readOpenFiles();
      final all = await _readProcesses(withEnvironment: entry.perChild);
      if (allOpen == null || all == null) {
        run._refuse(ClearTrouble.checkFailed);
        return;
      }
      // Services of macOS look at the files of every app and need none of
      // them. In its own cache one of them is the writer, so there it counts
      // like any other program.
      final services = nested != null
          ? const <int>{}
          : {
              for (final pid in {
                for (final file in allOpen) file.pid,
                for (final process in all) process.pid,
              })
                if (isServiceOfMacOS(_executable(pid))) pid,
            };
      final open = [
        for (final file in allOpen)
          if (!services.contains(file.pid)) file,
      ];
      final processes = [
        for (final process in all)
          if (!services.contains(process.pid)) process,
      ];
      // There may be hundreds of copies. Asking about each one goes through
      // what is open in their folder, not through every open file of the Mac.
      var openThere = open;
      var startedThere = processes;
      if (nested != null) {
        final there = {
          for (final spelling in {home, ?_homeAsGiven})
            ...pidsStartedFrom(processes, '$spelling/${nested.root}'),
        };
        openThere = [
          for (final file in open)
            if (isWithin('$home/${nested.root}', file.path)) file,
        ];
        startedThere = [
          for (final process in processes)
            if (there.contains(process.pid)) process,
        ];
      }
      // One entry is cleared as a whole or not at all, except where its
      // folders are independent of each other: there those in use stay.
      final isPerFolder = entry.perChild || nested != null;
      final cleared = <({String relative, bool removeRoot})>[];
      final holders = <int>{};
      for (final root in roots) {
        final pids = {
          ...pidsUsing(openThere, '$home/${root.relative}'),
          for (final spelling in {home, ?_homeAsGiven})
            ...pidsStartedFrom(startedThere, '$spelling/${root.relative}'),
        };
        final isJustWritten =
            quietBefore != null && changedAt[root.relative]! > quietBefore;
        if (pids.isEmpty && !isJustWritten) cleared.add(root);
        holders.addAll(pids);
      }
      run.usedBy = namesOf(holders, open);
      if (cleared.isEmpty || (holders.isNotEmpty && !isPerFolder)) {
        if (entry.id != VolumeEntry.gradleId) {
          run._refuse(ClearTrouble.inUse);
        } else if (await _isGradleStopped(
          holders,
          open,
          run,
          stopGradle: stopGradle,
        )) {
          // Everything again from the beginning, but this time without
          // stopping anything: whatever uses the cache now is somebody new.
          await _runClear(entry, run);
        }
        return;
      }
      run.skippedInUse = roots.length - cleared.length;

      if (run._stopWished) {
        // Stopped while still checking: nothing was deleted yet.
        run._finish(stopped: true, freed: 0);
        return;
      }
      final before = await _readDisk();
      run._startDeleting();

      final stopped = await _deleteInIsolate(
        home,
        cleared,
        run,
        quietBefore: quietBefore,
      );

      final after = await _readDisk();
      int? freed;
      if (before != null && after != null) {
        freed = after.free - before.free;
        if (freed < 0) freed = 0;
        _measurement
          ?..diskTotal = after.total
          ..diskFree = after.free;
      }
      // Without both df answers nobody knows what became free; the dialog
      // then reports what was deleted instead of claiming zero.
      run._finish(stopped: stopped, freed: freed);
      _remeasureEntry(entry.id);
    } catch (e) {
      debugPrint('Clearing ${entry.id} failed: $e');
      run._refuse(ClearTrouble.unsafePath);
    } finally {
      notifyListeners();
    }
  }

  /// What to do about the programs [holders] that hold Gradle's cache. True
  /// once they were stopped, which only [stopGradle] allows and only when
  /// they are idle helpers of Gradle; otherwise [run] says why not.
  Future<bool> _isGradleStopped(
    Set<int> holders,
    List<OpenFile> open,
    ClearRun run, {
    required bool stopGradle,
  }) async {
    switch (await _gradle.examine(holders, open)) {
      case HeldByOthers(:final helpers):
        // Not every java is the same: say which of them is Gradle's.
        final others = holders.difference({
          for (final helper in helpers) helper.pid,
        });
        run.usedBy = {
          ...namesOf(others, open),
          for (final helper in helpers) helper.helper.label,
        }.toList();
        run._refuse(ClearTrouble.inUse);
      case HeldByBuild():
        run._refuse(ClearTrouble.gradleBuilding);
      case HeldByIdle() when !stopGradle:
        run.canStopGradle = true;
        run._refuse(ClearTrouble.inUse);
      case HeldByIdle() when run._stopWished:
        run._finish(stopped: true, freed: 0);
      case HeldByIdle(:final helpers):
        run._changePhase(ClearPhase.stoppingGradle);
        final left = await _gradle.stop(helpers);
        if (left.isEmpty) {
          run._changePhase(ClearPhase.checking);
          return true;
        }
        run.usedBy = {for (final helper in left) helper.helper.label}.toList();
        run._refuse(ClearTrouble.gradleStays);
    }
    return false;
  }

  /// Runs the deletion off the main thread, feeding progress back and
  /// passing a stop wish on. Returns whether it was stopped. With
  /// [quietBefore], a folder that changed after that second stays.
  Future<bool> _deleteInIsolate(
    String home,
    List<({String relative, bool removeRoot})> roots,
    ClearRun run, {
    int? quietBefore,
  }) async {
    final port = ReceivePort();
    final done = Completer<bool>();
    Isolate? isolate;
    SendPort? control;
    port.listen((message) {
      if (message is! Map) {
        // The exit notice. Without a result before it the work broke off,
        // which must not look like a stop the owner asked for.
        if (!done.isCompleted) {
          run
            ..leftBehind += 1
            ..leftReasons = {...run.leftReasons, 'other'};
          done.complete(true);
        }
        return;
      }
      if (message['port'] case final SendPort stopPort) {
        control = stopPort;
        if (run._stopWished) stopPort.send('stop');
      }
      if (message['files'] case final int files) {
        run.deletedFiles = files;
        run.deletedBytes = message['bytes'] as int;
        run.notifyListeners();
      }
      if (message['done'] case final Map<dynamic, dynamic> result) {
        run.deletedFiles = result['files'] as int;
        run.deletedBytes = result['bytes'] as int;
        run.leftBehind = result['left'] as int;
        run.leftReasons = {
          for (final reason in result['reasons'] as List<dynamic>)
            reason as String,
        };
        if (!done.isCompleted) done.complete(result['stopped'] as bool);
      }
    });
    run._onStop = () => control?.send('stop');
    try {
      isolate = await Isolate.spawn(clearIsolate, (
        port.sendPort,
        home,
        roots,
        quietBefore,
      ), onExit: port.sendPort);
      return await done.future;
    } catch (e) {
      debugPrint('Clearing in isolate failed: $e');
      isolate?.kill(priority: Isolate.immediate);
      return true;
    } finally {
      run._onStop = null;
      port.close();
    }
  }

  /// Shows the first folder of [id] in the Finder, for the entries the
  /// owner wants to look at before deciding anything.
  Future<void> revealInFinder(String id) async {
    final entry = entryOf(id);
    final home = _home;
    if (entry == null || home == null) return;
    for (final relative in _resolveRelatives(entry)) {
      if (lstatPath('$home/$relative') == null) continue;
      await Process.run('/usr/bin/open', ['-R', '$home/$relative']);
      return;
    }
  }

  // Storage: one small file with ids and sizes only, never a file name.
  // "Xoá toàn bộ dữ liệu" removes it through deleteRecorded.

  Future<File?> _storedFile() async {
    if (_folder == null) {
      final path = await _resolveFolder();
      if (path == null) return null;
      try {
        _folder = Directory(path)..createSync(recursive: true);
      } catch (e) {
        debugPrint('Volume folder failed: $e');
        return null;
      }
    }
    return File('${_folder!.path}/volume.json');
  }

  Future<void> _loadStored() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = await _storedFile();
      if (file == null || !file.existsSync()) return;
      _measurement = VolumeMeasurement.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      );
      notifyListeners();
    } catch (e) {
      // Damaged: as if never measured; the next round writes it anew.
      debugPrint('Stored measurement is unreadable: $e');
      _measurement = null;
    }
  }

  void _saveStored() {
    final measurement = _measurement;
    if (measurement == null) return;
    unawaited(
      _storedFile().then((file) {
        if (file == null) return;
        try {
          // Never in place: a crash in the middle would damage the file,
          // and a damaged file counts as never measured.
          File('${file.path}.tmp')
            ..writeAsStringSync(jsonEncode(measurement.toJson()))
            ..renameSync(file.path);
        } catch (e) {
          debugPrint('Writing measurement failed: $e');
        }
      }),
    );
  }

  /// Forgets the stored measurement, for "Xoá toàn bộ dữ liệu". It touches
  /// only the app's own file; no cache anywhere is cleared by deleting
  /// recorded data.
  Future<void> deleteRecorded() async {
    // Whatever is being measured right now would write the forgotten
    // numbers right back — and dereference a measurement that is gone.
    closeTab();
    _measurement = null;
    _answeringSocket = null;
    _dockerState = null;
    _loaded = false;
    // A build without a home never measured anything, and under flutter
    // test the channel behind the folder would wait forever.
    if (_home != null) {
      try {
        final file = await _storedFile();
        if (file != null && file.existsSync()) file.deleteSync();
      } catch (e) {
        debugPrint('Deleting measurement failed: $e');
      }
    }
    notifyListeners();
  }

  static Future<String?> _folderFromChannel() async {
    try {
      return await _channel.invokeMethod<String>('storageDirectory');
    } catch (_) {
      return null;
    }
  }
}

/// One clearing from the owner's yes to the result. The dialog listens.
class ClearRun extends ChangeNotifier {
  ClearRun._(this.entryId, this.expectedBytes);

  /// Builds a run in any state, for the golden images of the dialog.
  @visibleForTesting
  ClearRun.forTesting({
    required this.entryId,
    required ClearPhase phase,
    this.expectedBytes = 0,
    this.trouble,
    this.usedBy = const [],
    this.deletedFiles = 0,
    this.deletedBytes = 0,
    this.freedBytes,
    this.leftBehind = 0,
    this.leftReasons = const {},
    this.skippedInUse = 0,
    this.removedNames = const [],
    this.canStopGradle = false,
  }) : _phase = phase;

  final String entryId;

  /// The size the list showed, as the denominator of the progress.
  final int expectedBytes;

  ClearPhase get phase => _phase;
  ClearPhase _phase = ClearPhase.checking;

  /// Why the run refused, when [phase] is [ClearPhase.refused].
  ClearTrouble? trouble;

  /// Who holds the entry open, when something does: programs, or for an
  /// image containers.
  List<String> usedBy = [];

  int deletedFiles = 0;
  int deletedBytes = 0;

  /// What really became free: the difference in free space, which shared
  /// files make smaller than the size in the list.
  int? freedBytes;

  /// What could not be deleted, and why, in the words of ClearTrouble-like
  /// reason keys of volume_strings.dart.
  int leftBehind = 0;
  Set<String> leftReasons = {};

  /// Folders of an entry with independent folders that stayed: packages of
  /// npx that something uses, and copies of photo analysis that something
  /// uses or that were written a moment ago.
  int skippedInUse = 0;

  /// The names that an image has lost already. When the deleting broke off
  /// after the first, the dialog has to say so.
  List<String> removedNames = [];

  /// Whether only idle helpers of Gradle are in the way, so that the dialog
  /// may offer to stop them.
  bool canStopGradle = false;

  bool get isFinished => switch (_phase) {
    ClearPhase.checking ||
    ClearPhase.stoppingGradle ||
    ClearPhase.running => false,
    _ => true,
  };

  bool _stopWished = false;
  VoidCallback? _onStop;

  /// The stop button: what is already gone stays gone, the rest stays put.
  void requestStop() {
    _stopWished = true;
    _onStop?.call();
  }

  void _changePhase(ClearPhase phase) {
    _phase = phase;
    notifyListeners();
  }

  void _startDeleting() => _changePhase(ClearPhase.running);

  void _refuse(ClearTrouble why) {
    trouble = why;
    _phase = ClearPhase.refused;
    if (why == ClearTrouble.inUse) _phase = ClearPhase.inUse;
    notifyListeners();
  }

  void _finish({required bool stopped, required int? freed}) {
    freedBytes = freed;
    _phase = stopped ? ClearPhase.stopped : ClearPhase.done;
    notifyListeners();
  }
}

/// Where a clearing stands.
enum ClearPhase {
  checking,
  stoppingGradle,
  inUse,
  refused,
  running,
  done,
  stopped,
}

/// Why a path under home is not to be trusted; null means it passed. Used
/// by the service before it starts and by the isolates again right before
/// they touch anything.
String? verifyRoot(String home, String relative) {
  if (relative.isEmpty || relative.startsWith('/')) return 'path';
  final segments = relative.split('/');
  if (segments.any((s) => s.isEmpty || s == '.' || s == '..')) return 'path';
  final homeFacts = lstatPath(home);
  if (homeFacts == null || !homeFacts.isDirectory) return 'home';
  final uid = currentUid();
  var path = home;
  // Every step between home and the folder: a link anywhere, and the path
  // means something else than it says.
  for (final segment in segments) {
    path = '$path/$segment';
    final facts = lstatPath(path);
    if (facts == null) return 'missing';
    if (facts.isLink) return 'link';
    if (!facts.isDirectory) return 'notDir';
    if (facts.device != homeFacts.device) return 'device';
    if (facts.ownerUid != uid) return 'owner';
  }
  return null;
}

/// What [findNested] saw below the fixed folder of a [NestedPattern]:
/// the folders that belong to the entry, as paths relative to home, each with
/// the second it last changed. [unreadable] means the fixed folder is there
/// but may not be read, [unsafe] that a link, another owner or another volume
/// stands where a folder of the user was expected.
typedef NestedSearch = ({
  List<({String relative, int changedAt})> found,
  bool unreadable,
  bool unsafe,
});

/// Looks for the folders of [nested] under [home]. The fixed folder and
/// every step below it are verified like a fixed path, no link is followed,
/// and nothing is changed. A folder that does not exist is an empty answer.
///
/// The first look into the container of another program may wait until the
/// owner has answered a question of macOS, so this belongs in an isolate.
NestedSearch findNested(String home, NestedPattern nested) {
  NestedSearch answer({bool unreadable = false, bool unsafe = false}) =>
      (found: const [], unreadable: unreadable, unsafe: unsafe);
  final root = '$home/${nested.root}';
  switch (verifyRoot(home, nested.root)) {
    case null:
      break;
    case 'missing':
      // Not there, or not even lstat was allowed on the way: listing it
      // tells the two apart.
      return answer(unreadable: _refusesListing(root));
    default:
      return answer(unsafe: true);
  }
  final homeFacts = lstatPath(home);
  if (homeFacts == null) return answer();
  final uid = currentUid();
  var isUnsafe = false;
  var folders = [nested.root];
  for (final (index, step) in nested.steps.indexed) {
    final name = RegExp(step);
    final below = <String>[];
    for (final folder in folders) {
      final List<FileSystemEntity> children;
      try {
        children = Directory('$home/$folder').listSync(followLinks: false);
      } on FileSystemException catch (error) {
        if (index == 0 && _isRefusal(error)) return answer(unreadable: true);
        continue; // Gone meanwhile, or closed further down: nothing there.
      }
      for (final child in children) {
        final childName = child.path.substring(child.path.lastIndexOf('/') + 1);
        if (!name.hasMatch(childName)) continue;
        final facts = lstatPath(child.path);
        if (facts == null) continue; // Gone meanwhile.
        if (facts.isLink ||
            facts.isDirectory &&
                (facts.device != homeFacts.device || facts.ownerUid != uid)) {
          // Never followed and never counted, and no clearing goes on
          // beside it.
          isUnsafe = true;
          continue;
        }
        // A file of that name is nothing this entry knows.
        if (facts.isDirectory) below.add('$folder/$childName');
      }
    }
    folders = below;
  }
  return (
    found: [
      for (final folder in folders..sort())
        if (lastChangeUnder('$home/$folder') case final changedAt?)
          (relative: folder, changedAt: changedAt),
    ],
    unreadable: false,
    unsafe: isUnsafe,
  );
}

/// [findNested] off the main thread, for a clearing. Up here, so that
/// nothing but the two arguments travels to the isolate.
Future<NestedSearch> _searchInIsolate(String home, NestedPattern nested) =>
    Isolate.run(() => findNested(home, nested));

/// Whether the folder [path] is there but may not be listed.
bool _refusesListing(String path) {
  try {
    Directory(path).listSync(followLinks: false);
    return false;
  } on FileSystemException catch (error) {
    return _isRefusal(error);
  }
}

/// "Operation not permitted", as macOS answers for the container of another
/// program, or "Permission denied".
bool _isRefusal(FileSystemException error) =>
    error.osError?.errorCode == 1 || error.osError?.errorCode == 13;

/// When the folder [root] or anything in it last changed, in seconds since
/// 1970; null when it is gone. No link is followed and no other volume
/// entered. A folder that cannot be listed counts by its own times.
int? lastChangeUnder(String root) {
  final facts = lstatPath(root);
  if (facts == null) return null;
  var latest = facts.changedAt;
  final stack = <String>[root];
  while (stack.isNotEmpty) {
    final dir = stack.removeLast();
    List<FileSystemEntity> children;
    try {
      children = Directory(dir).listSync(followLinks: false);
    } catch (_) {
      continue;
    }
    for (final child in children) {
      final childFacts = lstatPath(child.path);
      if (childFacts == null) continue;
      if (childFacts.changedAt > latest) latest = childFacts.changedAt;
      if (childFacts.isDirectory && childFacts.device == facts.device) {
        stack.add(child.path);
      }
    }
  }
  return latest;
}

/// Measures the folders of an entry in an isolate: [relatives], or what
/// [findNested] finds for [nested]. Answers with `[bytes, unreadable]`; the
/// bytes are null when none of the folders can be measured.
void measureIsolate(
  (SendPort, String home, List<String> relatives, NestedPattern? nested)
  request,
) {
  final (answer, home, relatives, nested) = request;
  answer.send(
    atLowPriority(() {
      if (nested == null) return [_allocatedBytes(home, relatives), false];
      final search = findNested(home, nested);
      if (search.unreadable) return [null, true];
      return [
        _allocatedBytes(home, [
          for (final folder in search.found) folder.relative,
        ]),
        false,
      ];
    }),
  );
}

/// Allocated blocks, each hard link once, never following a link, never
/// crossing to another volume.
int? _allocatedBytes(String home, List<String> relatives) {
  int? total;
  final seen = <(int, int)>{};
  for (final relative in relatives) {
    if (verifyRoot(home, relative) != null) continue;
    final root = '$home/$relative';
    final facts = lstatPath(root);
    if (facts == null) continue;
    total = (total ?? 0) + facts.allocatedBytes;
    final stack = <String>[root];
    while (stack.isNotEmpty) {
      final dir = stack.removeLast();
      List<FileSystemEntity> children;
      try {
        children = Directory(dir).listSync(followLinks: false);
      } catch (_) {
        continue; // Unreadable or gone meanwhile: counts as nothing.
      }
      for (final child in children) {
        final childFacts = lstatPath(child.path);
        if (childFacts == null) continue;
        if (childFacts.device != facts.device) continue;
        if (childFacts.isDirectory) {
          total = total! + childFacts.allocatedBytes;
          stack.add(child.path);
        } else {
          if (childFacts.hardLinks > 1 &&
              !seen.add((childFacts.device, childFacts.inode))) {
            continue;
          }
          total = total! + childFacts.allocatedBytes;
        }
      }
    }
  }
  return total;
}

/// Deletes in an isolate what is inside the verified folders — the folders
/// themselves only where [removeRoot] says the folder is itself a child of
/// the entry, as with npx packages. Links are removed as links, other
/// volumes left alone, errors counted and passed by. Listens for 'stop'.
///
/// With [quietBefore], a folder that changed after that second is left
/// alone: somebody is writing to it again.
Future<void> clearIsolate(
  (
    SendPort,
    String home,
    List<({String relative, bool removeRoot})> roots,
    int? quietBefore,
  )
  request,
) async {
  final (progress, home, roots, quietBefore) = request;
  final control = ReceivePort();
  progress.send({'port': control.sendPort});
  var stop = false;
  control.listen((message) {
    if (message == 'stop') stop = true;
  });

  final state = _DeleteState(progress, () => stop);
  for (final root in roots) {
    if (stop) break;
    // Checked here again, moments before deleting: the window between the
    // service's check and this one is as small as it gets.
    final reason = verifyRoot(home, root.relative);
    if (reason == 'missing') continue; // Gone meanwhile: nothing to do.
    if (reason != null) {
      state.left++;
      state.reasons.add('unsafe');
      continue;
    }
    final path = '$home/${root.relative}';
    final facts = lstatPath(path);
    if (facts == null) continue; // Gone between the check and here.
    if (quietBefore != null) {
      final changedAt = lastChangeUnder(path);
      if (changedAt == null) continue;
      if (changedAt > quietBefore) {
        state.left++;
        state.reasons.add('busy');
        continue;
      }
    }
    await state.deleteContents(path, facts);
    if (root.removeRoot && !stop) {
      state.deleteDirectory(path, facts);
    }
  }
  progress.send({
    'done': {
      'files': state.files,
      'bytes': state.bytes,
      'left': state.left,
      'reasons': state.reasons.toList(),
      'stopped': stop,
    },
  });
  control.close();
}

class _DeleteState {
  _DeleteState(this.progress, this.stopRequested);

  final SendPort progress;
  final bool Function() stopRequested;

  int files = 0;
  int bytes = 0;
  int left = 0;
  final Set<String> reasons = {};
  final Set<(int, int)> seenLinks = {};
  int _sinceYield = 0;
  int _sinceReport = 0;

  /// Lets the stop message arrive, and reports progress, without paying for
  /// it on every single file.
  Future<void> _breathe() async {
    if (++_sinceReport >= 500) {
      _sinceReport = 0;
      progress.send({'files': files, 'bytes': bytes});
    }
    if (++_sinceYield >= 200) {
      _sinceYield = 0;
      await Future<void>.delayed(Duration.zero);
    }
  }

  void _trouble(Object error) {
    left++;
    if (error is FileSystemException) {
      reasons.add(switch (error.osError?.errorCode) {
        1 || 13 => 'permission',
        16 => 'busy',
        _ => 'other',
      });
    } else {
      reasons.add('other');
    }
  }

  /// Deletes everything inside [dir], not [dir] itself. A failing file is
  /// counted and left; the rest goes on.
  Future<void> deleteContents(String dir, StatFacts dirFacts) async {
    // The Go module cache keeps its folders read-only; emptying one needs
    // the write bit, on a folder that is doomed anyway.
    if (!dirFacts.ownerHasAccess) addOwnerAccess(dir, dirFacts.mode);
    List<FileSystemEntity> children;
    try {
      children = Directory(dir).listSync(followLinks: false);
    } catch (error) {
      if (lstatPath(dir) == null) return; // Disappeared meanwhile: fine.
      _trouble(error);
      return;
    }
    // Listing goes by path. If another folder, or a link to one, took the
    // place of the one that was checked, these children are not ours.
    final now = lstatPath(dir);
    if (now == null) return;
    if (!now.isDirectory || !now.isSameFileAs(dirFacts)) {
      left++;
      reasons.add('unsafe');
      return;
    }
    for (final child in children) {
      if (stopRequested()) return;
      await _breathe();
      final path = child.path;
      final facts = lstatPath(path);
      if (facts == null) continue; // Disappeared meanwhile.
      if (facts.isLink) {
        // The link goes, whatever it points at; the target is not ours.
        try {
          Link(path).deleteSync();
          files++;
          bytes += facts.allocatedBytes;
        } catch (error) {
          _trouble(error);
        }
      } else if (facts.isDirectory) {
        if (facts.device != dirFacts.device) {
          // Another volume mounted inside: never crossed, never deleted.
          left++;
          reasons.add('otherVolume');
          continue;
        }
        await deleteContents(path, facts);
        if (stopRequested()) return;
        deleteDirectory(path, facts);
      } else {
        try {
          File(path).deleteSync();
          files++;
          if (facts.hardLinks > 1 &&
              !seenLinks.add((facts.device, facts.inode))) {
            // Another name of a file already counted frees nothing new.
          } else {
            bytes += facts.allocatedBytes;
          }
        } catch (error) {
          _trouble(error);
        }
      }
    }
  }

  /// Removes the emptied folder itself. When children had to stay, the
  /// folder stays with them, without counting that again.
  void deleteDirectory(String path, StatFacts facts) {
    try {
      Directory(path).deleteSync();
      files++;
      bytes += facts.allocatedBytes;
    } catch (error) {
      if (error is FileSystemException &&
          (error.osError?.errorCode == 66 || lstatPath(path) == null)) {
        return; // Not empty because of counted leftovers, or already gone.
      }
      _trouble(error);
    }
  }
}
