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
///
/// The few places outside the home folder are only measured and shown. The
/// constructor takes the folder that stands for `/` as well, so that a test
/// has its own /private/tmp, and without one none of them is looked at.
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
        // The places outside the home folder are the real ones, and like
        // the home there are none under flutter test.
        outside: Platform.environment.containsKey('FLUTTER_TEST') ? null : '',
        macOS: macOSMajorOf(macOSVersion()),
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
  ///
  /// [outside] is the folder that stands for `/`: the places outside the
  /// home folder are looked for below it, and without it not at all. [macOS]
  /// is the first number of the version of macOS; without it nothing is said
  /// about Apple Intelligence. [open] stands in for the Finder.
  @visibleForTesting
  VolumeService.forTesting({
    required String? home,
    String? outside,
    int? macOS,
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
    Future<void> Function(List<String> arguments)? open,
    this.clearingEnabled = true,
  }) : _home = _normalizeHome(home),
       _homeAsGiven = home,
       _outside = outside == null || outside.isEmpty
           ? outside
           : _normalizeHome(outside),
       _macOS = macOS,
       _open = open ?? _openWithFinder,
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

  /// What stands before the absolute paths of the catalog: nothing in the
  /// app, a made-up folder in tests. Null when no place outside the home
  /// folder is looked at.
  final String? _outside;

  /// The first number of the version of macOS, null when unknown.
  final int? _macOS;
  final Future<void> Function(List<String> arguments) _open;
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

  /// The large folders of the places that are shown folder by folder, by
  /// entry id, largest first. Their names are only ever kept here, in
  /// memory, and only since the tab was opened.
  Map<String, List<LargeFolder>> get largeFolders => _largeFolders;
  final Map<String, List<LargeFolder>> _largeFolders = {};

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
    _largeFolders.clear();
    final generation = _generation;
    await _loadStored();
    if (generation != _generation) return; // Left again in the meantime.
    final at = _measurement?.at;
    if (at == null || _now().difference(at) > staleAfter) {
      _startRound();
    } else {
      unawaited(_refreshDocker());
      // The stored measurement has sizes only. A row that lists its folders
      // by name has to look for them again.
      for (final entry in volumeCatalog) {
        if (entry.outside?.largeChildren == true &&
            _isMeasured(entry) &&
            _measurement!.bytes.containsKey(entry.id)) {
          _remeasureEntry(entry.id);
        }
      }
    }
  }

  /// Whether this build looks at [entry] at all. Docker is asked over its
  /// socket instead, a place outside the home folder needs a folder that
  /// stands for `/`, and what only macOS can remove is worth a word only
  /// while macOS has the switch for it.
  bool _isMeasured(VolumeEntry entry) =>
      !entry.isDocker &&
      (entry.outside == null || _outside != null) &&
      (entry.group != VolumeGroup.advice || hasAppleIntelligenceSwitch(_macOS));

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
          if (_isMeasured(entry)) entry.id,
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
            if (answer.folders case final folders?) {
              _largeFolders[id] = folders;
            } else {
              _largeFolders.remove(id);
            }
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
  /// [folders] are the large folders of a place that is shown folder by
  /// folder. The answer itself is null when measuring failed or was called
  /// off.
  Future<({int? bytes, bool unreadable, List<LargeFolder>? folders})?>
  _measureEntry(VolumeEntry entry, int generation) async {
    if (_sizer case final sizer?) {
      return (bytes: await sizer(entry), unreadable: false, folders: null);
    }
    final home = _home!;
    final relatives = _resolveRelatives(entry);
    final outside = entry.outside;
    final slash = _outside;
    if (outside == null
        ? relatives.isEmpty && entry.nested == null && entry.versions == null
        : slash == null) {
      return (bytes: null, unreadable: false, folders: null);
    }
    final port = ReceivePort();
    try {
      final isolate = await Isolate.spawn(measureIsolate, (
        port.sendPort,
        (
          home: home,
          relatives: relatives,
          nested: entry.nested,
          versions: entry.versions,
          outside: [
            if (outside != null)
              for (final root in outside.roots) '$slash$root',
          ],
          largeChildren: outside?.largeChildren ?? false,
        ),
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
      if (answer is! List) return null;
      final names = (answer[2] as List?)?.cast<String>();
      final sizes = (answer[3] as List?)?.cast<int>();
      return (
        bytes: answer[0] as int?,
        unreadable: answer[1] as bool,
        folders: names == null || sizes == null
            ? null
            : [
                for (final (index, name) in names.indexed)
                  LargeFolder(name: name, bytes: sizes[index]),
              ],
      );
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
    if (entry == null || !entry.isClearable) {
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
      // Single files instead of folders to empty: a check of their own.
      if (entry.versions case final versions?) {
        await _runClearVersions(entry, versions, run);
        return;
      }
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
      // started from there. Services of macOS look at the files of every app
      // and need none of them. In its own cache one of them is the writer,
      // so there it counts like any other program.
      final users = await _readUsers(
        withEnvironment: entry.perChild,
        withServices: nested != null,
        withExecutables: entry.heldBy.isNotEmpty,
      );
      if (users == null) {
        run._refuse(ClearTrouble.checkFailed);
        return;
      }
      final open = users.open;
      final processes = users.processes;
      // A program that uses the entry for as long as it runs, whatever it
      // has open right now.
      final running = {
        for (final MapEntry(key: pid, value: executable)
            in users.executables.entries)
          if (entry.heldBy.any(executable.endsWith)) pid,
      };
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
          ...running,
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
        run,
        (progress) => Isolate.spawn(clearIsolate, (
          progress,
          home,
          cleared,
          quietBefore,
        ), onExit: progress),
      );
      await _finishDeleting(entry, run, before, stopped: stopped);
    } catch (e) {
      debugPrint('Clearing ${entry.id} failed: $e');
      run._refuse(ClearTrouble.unsafePath);
    } finally {
      notifyListeners();
    }
  }

  /// Clears the old versions of a program that keeps each one as a single
  /// file. The one its link leads to stays, and so does every one that a
  /// running process uses, each for itself as with the packages of npx.
  /// Without knowing which one is the current, nothing is touched.
  Future<void> _runClearVersions(
    VolumeEntry entry,
    VersionFiles versions,
    ClearRun run,
  ) async {
    final home = _home!;
    final search = findOldVersions(home, versions);
    switch (search.trouble) {
      case null:
        break;
      case 'current':
        run._refuse(ClearTrouble.currentUnknown);
        return;
      case 'unreadable':
        run._refuse(ClearTrouble.unreadable);
        return;
      default:
        run._refuse(ClearTrouble.unsafePath);
        return;
    }
    if (search.found.isEmpty) {
      run._finish(stopped: false, freed: 0);
      return;
    }
    // Who runs a version shows in three ways: the file is open or mapped,
    // which is how a program started through the link is found; the command
    // line names it; or the kernel says it is the executable.
    final users = await _readUsers(
      withEnvironment: false,
      withExecutables: true,
    );
    if (users == null) {
      run._refuse(ClearTrouble.checkFailed);
      return;
    }
    final quietBefore =
        _now().subtract(versions.quietFor).millisecondsSinceEpoch ~/ 1000;
    final cleared = <OldVersion>[];
    final holders = <int>{};
    for (final file in search.found) {
      final path = '$home/${file.relative}';
      final pids = {
        ...pidsUsing(users.open, path),
        for (final spelling in {home, ?_homeAsGiven})
          ...pidsStartedFrom(users.processes, '$spelling/${file.relative}'),
        for (final MapEntry(key: pid, value: executable)
            in users.executables.entries)
          if (executable == path) pid,
      };
      // An update writes the new version first and moves the link after.
      if (pids.isEmpty && file.changedAt <= quietBefore) cleared.add(file);
      holders.addAll(pids);
    }
    run.usedBy = namesOf(holders, users.open);
    if (cleared.isEmpty) {
      run._refuse(ClearTrouble.inUse);
      return;
    }
    run.skippedInUse = search.found.length - cleared.length;
    if (run._stopWished) {
      run._finish(stopped: true, freed: 0);
      return;
    }
    final before = await _readDisk();
    run._startDeleting();
    final stopped = await _deleteInIsolate(
      run,
      (progress) => Isolate.spawn(clearVersionsIsolate, (
        progress,
        home,
        versions,
        cleared,
        quietBefore,
      ), onExit: progress),
    );
    await _finishDeleting(entry, run, before, stopped: stopped);
  }

  /// Everything that is open and every program that runs, right now; null
  /// when either could not be read. The services of macOS are left out
  /// unless [withServices]. They are known by their executable, asked from
  /// the kernel, because lsof and ps repeat whatever a program calls itself.
  /// [executables] has the others', where the kernel says them.
  Future<
    ({
      List<OpenFile> open,
      List<ProcessLine> processes,
      Map<int, String> executables,
    })?
  >
  _readUsers({
    required bool withEnvironment,
    bool withServices = false,
    bool withExecutables = false,
  }) async {
    final allOpen = await _readOpenFiles();
    final all = await _readProcesses(withEnvironment: withEnvironment);
    if (allOpen == null || all == null) return null;
    final executables = <int, String>{
      if (!withServices || withExecutables)
        for (final pid in {
          for (final file in allOpen) file.pid,
          for (final process in all) process.pid,
        })
          pid: ?_executable(pid),
    };
    final services = withServices
        ? const <int>{}
        : {
            for (final MapEntry(key: pid, value: executable)
                in executables.entries)
              if (isServiceOfMacOS(executable)) pid,
          };
    return (
      open: [
        for (final file in allOpen)
          if (!services.contains(file.pid)) file,
      ],
      processes: [
        for (final process in all)
          if (!services.contains(process.pid)) process,
      ],
      executables: {
        for (final MapEntry(key: pid, value: executable) in executables.entries)
          if (!services.contains(pid)) pid: executable,
      },
    );
  }

  /// How every deleting of files ends: with what became free, which is the
  /// growth of the free space, and a new measuring of the entry.
  Future<void> _finishDeleting(
    VolumeEntry entry,
    ClearRun run,
    ({int total, int free})? before, {
    required bool stopped,
  }) async {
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
  /// passing a stop wish on. Returns whether it was stopped. [spawn] starts
  /// the isolate that deletes, which reports to the port it is given and
  /// lets it know when it ends.
  Future<bool> _deleteInIsolate(
    ClearRun run,
    Future<Isolate> Function(SendPort progress) spawn,
  ) async {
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
      isolate = await spawn(port.sendPort);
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
  /// owner wants to look at before deciding anything. Of a place that is
  /// shown folder by folder it is the largest one, selected in the window of
  /// the place itself.
  Future<void> revealInFinder(String id) async {
    final entry = entryOf(id);
    final home = _home;
    if (entry == null || home == null) return;
    if (entry.outside case final outside?) {
      final place = _placeOf(outside);
      if (place == null || !outside.largeChildren) return;
      for (final folder in _largeFolders[id] ?? const <LargeFolder>[]) {
        if (!_isFolderOfUser('$place/${folder.name}')) continue;
        await _open(['-R', '$place/${folder.name}']);
        return;
      }
      // No folder is known, or none is left: the place as a whole.
      if (lstatPath(place)?.isDirectory ?? false) await _open([place]);
      return;
    }
    for (final relative in _resolveRelatives(entry)) {
      if (lstatPath('$home/$relative') == null) continue;
      await _open(['-R', '$home/$relative']);
      return;
    }
  }

  /// Shows one large folder of [id] in the Finder. [folder] has to be one
  /// that this service found itself: no name ever comes from the interface.
  Future<void> revealLargeFolder(String id, LargeFolder folder) async {
    final outside = entryOf(id)?.outside;
    final place = outside == null ? null : _placeOf(outside);
    if (place == null) return;
    if (!(_largeFolders[id]?.contains(folder) ?? false)) return;
    final path = '$place/${folder.name}';
    if (_isFolderOfUser(path)) await _open(['-R', path]);
  }

  /// The first folder of [outside] on this Mac, or in the made-up one of a
  /// test; null when this build looks at no place outside the home folder.
  String? _placeOf(OutsideFolders outside) =>
      _outside == null ? null : '$_outside${outside.roots.first}';

  /// Whether [path] is, right now, a real folder that belongs to the user.
  static bool _isFolderOfUser(String path) {
    final facts = lstatPath(path);
    return facts != null && facts.isDirectory && facts.ownerUid == currentUid();
  }

  static Future<void> _openWithFinder(List<String> arguments) async {
    await Process.run('/usr/bin/open', arguments);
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
      final stored = VolumeMeasurement.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      );
      // Measured on a macOS that still had the switch: there is nothing to
      // advise any more.
      if (!hasAppleIntelligenceSwitch(_macOS)) {
        for (final entry in volumeCatalog) {
          if (entry.group != VolumeGroup.advice) continue;
          stored.bytes.remove(entry.id);
          stored.unreadable.remove(entry.id);
        }
      }
      _measurement = stored;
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
    _largeFolders.clear();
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

  /// Parts of an entry with independent parts that stayed: packages of npx
  /// that something uses, and copies of photo analysis or old versions of a
  /// program that something uses or that were written a moment ago.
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
/// program and for the folders it keeps to itself, or "Permission denied".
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

/// One old version of a program: a single file, as a path relative to home,
/// with what tells it from every other file, what it takes up and the second
/// it last changed.
typedef OldVersion = ({
  String relative,
  int device,
  int inode,
  int bytes,
  int changedAt,
});

/// What [findOldVersions] saw in the folder of a [VersionFiles]. [trouble] is
/// null when all is well, 'current' when nobody can tell which version is the
/// one in use, 'unreadable' when the folder is there but may not be listed,
/// and 'unsafe' when it is not a real folder of the user or a link stands in
/// it under the name of a version. With any trouble nothing is found, so
/// nothing is counted and nothing cleared.
typedef VersionSearch = ({List<OldVersion> found, String? trouble});

/// Looks for the old versions of [versions] under [home]: regular files of
/// the user in the fixed folder whose whole name has the shape of a version.
/// Left out are the one that the link leads to, and every file with a second
/// hard link, because deleting one name of it frees nothing. No link is
/// followed, except the one that says which version is in use, and that one
/// only to know the file it names. Nothing is changed. A folder that does not
/// exist is an empty answer.
VersionSearch findOldVersions(String home, VersionFiles versions) {
  VersionSearch answer([String? trouble]) =>
      (found: const [], trouble: trouble);
  final folder = '$home/${versions.folder}';
  switch (verifyRoot(home, versions.folder)) {
    case null:
      break;
    case 'missing':
      return answer();
    default:
      return answer('unsafe');
  }
  final folderFacts = lstatPath(folder);
  if (folderFacts == null) return answer();
  final List<FileSystemEntity> children;
  try {
    children = Directory(folder).listSync(followLinks: false);
  } on FileSystemException catch (error) {
    return answer(_isRefusal(error) ? 'unreadable' : 'unsafe');
  }
  // If the link cannot be read, no version is safe to delete.
  final current = statFollowing('$home/${versions.current}');
  if (current == null) return answer('current');
  final uid = currentUid();
  final name = RegExp(versions.name);
  final found = <OldVersion>[];
  var isCurrentHere = false;
  var isUnsafe = false;
  for (final child in children) {
    final facts = lstatPath(child.path);
    if (facts == null) continue; // Gone meanwhile.
    if (facts.isRegularFile && facts.isSameFileAs(current)) {
      isCurrentHere = true;
      continue;
    }
    final childName = child.path.substring(child.path.lastIndexOf('/') + 1);
    if (!name.hasMatch(childName)) continue;
    if (facts.isLink) {
      // Never followed and never deleted, and no clearing goes on beside it.
      isUnsafe = true;
      continue;
    }
    // A folder of that name is nothing this entry knows, and neither is a
    // file of somebody else. One with a second name would free nothing.
    if (!facts.isRegularFile ||
        facts.ownerUid != uid ||
        facts.device != folderFacts.device ||
        facts.hardLinks != 1) {
      continue;
    }
    found.add((
      relative: '${versions.folder}/$childName',
      device: facts.device,
      inode: facts.inode,
      bytes: facts.allocatedBytes,
      changedAt: facts.changedAt,
    ));
  }
  if (isUnsafe) return answer('unsafe');
  // The link has to lead to a file in this very folder. If it leads somewhere
  // else, another installation is in use, and nobody knows what the files
  // here are to it.
  if (!isCurrentHere) return answer('current');
  return (
    found: found..sort((a, b) => a.relative.compareTo(b.relative)),
    trouble: null,
  );
}

/// The direct subfolders of the folder [place] that belong to the user and
/// take up [atLeast] or more, largest first. [place] is an absolute path
/// outside the home folder, so this only reads: no link is followed, no other
/// volume entered, and nothing is changed. A place that is not a real folder
/// has none.
List<LargeFolder> findLargeFolders(String place, int atLeast) {
  final placeFacts = lstatPath(place);
  if (placeFacts == null || !placeFacts.isDirectory) return const [];
  final List<FileSystemEntity> children;
  try {
    children = Directory(place).listSync(followLinks: false);
  } catch (_) {
    return const [];
  }
  final uid = currentUid();
  final seen = <(int, int)>{};
  final found = <LargeFolder>[];
  for (final child in children) {
    final facts = lstatPath(child.path);
    // A link is a link here, never the folder it leads to. What others left
    // there is none of the owner's business.
    if (facts == null ||
        !facts.isDirectory ||
        facts.ownerUid != uid ||
        facts.device != placeFacts.device) {
      continue;
    }
    final bytes = _allocatedUnder(child.path, facts, seen);
    if (bytes < atLeast) continue;
    found.add(
      LargeFolder(
        name: child.path.substring(child.path.lastIndexOf('/') + 1),
        bytes: bytes,
      ),
    );
  }
  return found..sort((a, b) {
    final bySize = b.bytes.compareTo(a.bytes);
    return bySize != 0 ? bySize : a.name.compareTo(b.name);
  });
}

/// What the measuring isolate is asked for: the folders [relatives] under
/// [home], or what [findNested] finds for [nested], or the old versions of
/// [versions], or the absolute folders [outside], of which only the large
/// subfolders count with [largeChildren].
typedef MeasureRequest = ({
  String home,
  List<String> relatives,
  NestedPattern? nested,
  VersionFiles? versions,
  List<String> outside,
  bool largeChildren,
});

/// Measures an entry in an isolate. Answers with `[bytes, unreadable, names,
/// sizes]`: the bytes are null when there is nothing to measure or macOS did
/// not let the folders be listed, which `unreadable` tells apart, and the
/// last two are the large folders of a place that is shown folder by folder,
/// null for every other.
void measureIsolate((SendPort, MeasureRequest) message) {
  final (answer, request) = message;
  answer.send(atLowPriority(() => _measure(request)));
}

List<Object?> _measure(MeasureRequest request) {
  final home = request.home;
  if (request.nested case final nested?) {
    final search = findNested(home, nested);
    if (search.unreadable) return [null, true, null, null];
    final measured = _allocatedBytes(home, [
      for (final folder in search.found) folder.relative,
    ]);
    return [measured.bytes, measured.unreadable, null, null];
  }
  if (request.versions case final versions?) {
    final search = findOldVersions(home, versions);
    if (search.trouble == 'unreadable') return [null, true, null, null];
    return [
      search.found.isEmpty
          ? null
          : search.found.fold<int>(0, (sum, file) => sum + file.bytes),
      false,
      null,
      null,
    ];
  }
  if (request.largeChildren) {
    final folders = [
      for (final place in request.outside)
        ...findLargeFolders(place, shownThreshold),
    ];
    // A place that is not there has no row. One that is there but closed has
    // a row that says so.
    final isClosed =
        folders.isEmpty &&
        request.outside.any(
          (place) =>
              (lstatPath(place)?.isDirectory ?? false) &&
              _refusesListing(place),
        );
    return [
      folders.isEmpty
          ? null
          : folders.fold<int>(0, (sum, folder) => sum + folder.bytes),
      isClosed,
      <String>[for (final folder in folders) folder.name],
      <int>[for (final folder in folders) folder.bytes],
    ];
  }
  final measured = request.outside.isNotEmpty
      ? _allocatedOutside(request.outside)
      : _allocatedBytes(home, request.relatives);
  return [measured.bytes, measured.unreadable, null, null];
}

/// Where macOS did not let a folder be listed while it was measured. Such a
/// folder is not empty: what it holds is unknown, and whoever measures has to
/// say so. It must never become a size of zero.
class _Refused {
  /// The folder that was to be measured could not be listed itself.
  bool atRoot = false;

  /// A folder somewhere below it could not.
  bool below = false;

  bool get anywhere => atRoot || below;
}

/// What a measuring found: bytes, or with [unreadable] that the folders are
/// there but macOS did not let them be listed. Bytes are null then, and also
/// when there is nothing to measure.
typedef _Measured = ({int? bytes, bool unreadable});

/// Allocated blocks, each hard link once, never following a link, never
/// crossing to another volume.
///
/// A folder of the entry that may not be listed adds nothing, not even a
/// zero. When none of them gave a number and one was refused, the entry is
/// unreadable. A folder further down that may not be listed is only left out:
/// the rest is still worth showing and clearing.
_Measured _allocatedBytes(String home, List<String> relatives) {
  int? total;
  var isRefused = false;
  final seen = <(int, int)>{};
  for (final relative in relatives) {
    if (verifyRoot(home, relative) != null) continue;
    final root = '$home/$relative';
    final facts = lstatPath(root);
    if (facts == null) continue;
    final refused = _Refused();
    final bytes = _allocatedUnder(root, facts, seen, refused);
    if (refused.atRoot) {
      isRefused = true;
      continue;
    }
    total = (total ?? 0) + bytes;
  }
  return total == null && isRefused
      ? (bytes: null, unreadable: true)
      : (bytes: total, unreadable: false);
}

/// The same for fixed folders outside the home folder, which belong to
/// macOS: each has to be a real folder, whoever owns it. Only for showing a
/// size; nothing there is ever touched.
///
/// macOS lets an app without Full Disk Access see that such a folder is
/// there, but not list it or anything in it. A refusal anywhere makes the
/// whole size unknown: a sum of the rest would be a number that is too small,
/// and below the threshold it would hide what it is about.
_Measured _allocatedOutside(List<String> roots) {
  int? total;
  final refused = _Refused();
  final seen = <(int, int)>{};
  for (final root in roots) {
    final facts = lstatPath(root);
    if (facts == null || !facts.isDirectory) continue;
    total = (total ?? 0) + _allocatedUnder(root, facts, seen, refused);
  }
  return refused.anywhere
      ? (bytes: null, unreadable: true)
      : (bytes: total, unreadable: false);
}

/// What the folder [root] with the facts [facts] and everything in it takes
/// up. A file with several names counts once among all the folders that
/// share [seen]. A folder that is gone meanwhile counts as nothing; one that
/// macOS does not let be listed counts as nothing too, but [refused] then
/// says where that happened.
int _allocatedUnder(
  String root,
  StatFacts facts,
  Set<(int, int)> seen, [
  _Refused? refused,
]) {
  var total = facts.allocatedBytes;
  final stack = <String>[root];
  while (stack.isNotEmpty) {
    final dir = stack.removeLast();
    List<FileSystemEntity> children;
    try {
      children = Directory(dir).listSync(followLinks: false);
    } on FileSystemException catch (error) {
      if (refused != null && _isRefusal(error)) {
        if (dir == root) {
          refused.atRoot = true;
        } else {
          refused.below = true;
        }
      }
      continue;
    } catch (_) {
      continue;
    }
    for (final child in children) {
      final childFacts = lstatPath(child.path);
      if (childFacts == null) continue;
      if (childFacts.device != facts.device) continue;
      if (childFacts.isDirectory) {
        total += childFacts.allocatedBytes;
        stack.add(child.path);
      } else {
        if (childFacts.hardLinks > 1 &&
            !seen.add((childFacts.device, childFacts.inode))) {
          continue;
        }
        total += childFacts.allocatedBytes;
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

/// Deletes old versions of a program in an isolate, each a single file.
/// Right before every one it looks at everything again: the folder, which
/// version is the current one, and the file itself, which has to be the very
/// one that was checked. Listens for 'stop'.
Future<void> clearVersionsIsolate(
  (
    SendPort,
    String home,
    VersionFiles versions,
    List<OldVersion> files,
    int quietBefore,
  )
  request,
) async {
  final (progress, home, versions, files, quietBefore) = request;
  final control = ReceivePort();
  progress.send({'port': control.sendPort});
  var stop = false;
  control.listen((message) {
    if (message == 'stop') stop = true;
  });

  final state = _DeleteState(progress, () => stop);
  for (final file in files) {
    // Lets a stop arrive between two files.
    await Future<void>.delayed(Duration.zero);
    if (stop) break;
    state.deleteVersion(home, versions, file, quietBefore);
    progress.send({'files': state.files, 'bytes': state.bytes});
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

  /// Deletes the single file [file], an old version of [versions], unless
  /// anything about it is no longer as it was checked. Whatever stays is
  /// counted.
  void deleteVersion(
    String home,
    VersionFiles versions,
    OldVersion file,
    int quietBefore,
  ) {
    final path = '$home/${file.relative}';
    // The whole search again: without a folder of the user or a link that
    // says which version is in use, nothing goes.
    final search = findOldVersions(home, versions);
    if (search.trouble != null) {
      left++;
      reasons.add('unsafe');
      return;
    }
    OldVersion? now;
    for (final found in search.found) {
      if (found.relative == file.relative) now = found;
    }
    if (now == null) {
      // Gone meanwhile, which is fine. Or no old version any more: the link
      // leads to it now, or it has a second name.
      if (lstatPath(path) != null) {
        left++;
        reasons.add('unsafe');
      }
      return;
    }
    if (now.device != file.device || now.inode != file.inode) {
      // Another file took the name of the one that was checked.
      left++;
      reasons.add('unsafe');
      return;
    }
    if (now.changedAt > quietBefore) {
      // Somebody is writing to it again.
      left++;
      reasons.add('busy');
      return;
    }
    try {
      File(path).deleteSync();
      files++;
      bytes += now.bytes;
    } catch (error) {
      _trouble(error);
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
