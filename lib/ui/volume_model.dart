/// What the "Volume" tab knows about the disk: the fixed list of places that
/// may be taken up by caches, and the helpers that read the tools' answers.
///
/// Pure functions and values, without Flutter imports, like day_model.dart.
/// Nothing here touches the disk; volume_service.dart does, and only through
/// the fixed paths of this catalog. No path ever comes from the interface, a
/// stored file or the output of a tool.
library;

import 'dart:math' as math;
import 'docker_model.dart';

/// The two groups of the view.
enum VolumeGroup {
  /// Made again by itself when needed; has a "Dọn" button.
  clearNow,

  /// Holds data, settings or something to be installed again by hand: only
  /// "Mở trong Finder" and an explanation, never a clear button.
  reviewFirst,
}

/// One known place on the disk. The paths are fixed relative to the home
/// folder and never come from anywhere else.
class VolumeEntry {
  const VolumeEntry({
    required this.id,
    required this.group,
    this.paths = const [],
    this.patternParent,
    this.patternSuffix,
    this.perChild = false,
    this.nested,
  });

  /// Fixed id; clearing is asked for by this id and nothing else.
  final String id;

  final VolumeGroup group;

  /// Folders under the home folder, as fixed relative paths.
  final List<String> paths;

  /// Some updaters leave one folder per app: every direct child of
  /// [patternParent] whose name ends with [patternSuffix] belongs to the
  /// entry and is emptied like a fixed folder. The parent is fixed; only the
  /// filesystem says which children exist, and each is verified like a fixed
  /// path before it is touched.
  final String? patternParent;
  final String? patternSuffix;

  /// The folder holds independent subfolders ( ~/.npm/_npx ): only the
  /// subfolders no running process uses are cleared, each as a whole.
  final bool perChild;

  /// Only folders with a certain shape of name belong to the entry, some
  /// steps below one fixed folder; see [NestedPattern]. Everything else in
  /// that folder stays.
  final NestedPattern? nested;

  /// The Docker entry has no path: its numbers come from the Docker socket,
  /// and its images are cleared through it.
  static const String dockerId = 'docker';

  bool get isDocker => id == dockerId;

  /// Gradle's cache: the only one whose holders this app offers to stop.
  static const String gradleId = 'gradle';
}

/// Folders that belong to an entry by the shape of their names, a fixed
/// number of steps below one fixed folder. Only the filesystem says which
/// exist. Every step is verified like a fixed path before anything is read or
/// cleared, and whatever has another shape of name is never touched.
class NestedPattern {
  const NestedPattern({
    required this.root,
    required this.steps,
    required this.shown,
    required this.quietFor,
  });

  /// The fixed folder, relative to the home folder.
  final String root;

  /// One pattern for the names at every step below [root]. What matches the
  /// last one is cleared as a whole; the steps before it are only walked.
  final List<String> steps;

  /// The steps as the interface shows them after [root].
  final String shown;

  /// How long a folder must have stood unchanged before it is cleared. The
  /// program that writes here runs on and off, and what it is still writing
  /// has to stay.
  final Duration quietFor;
}

/// Every place the tab knows, in two groups. The view orders by size; this
/// order only decides ids.
const List<VolumeEntry> volumeCatalog = [
  // Dọn được ngay: made again by itself when needed.
  VolumeEntry(
    id: 'go-build',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/go-build'],
  ),
  VolumeEntry(id: 'go-mod', group: VolumeGroup.clearNow, paths: ['go/pkg/mod']),
  VolumeEntry(
    id: VolumeEntry.gradleId,
    group: VolumeGroup.clearNow,
    paths: ['.gradle/caches'],
  ),
  VolumeEntry(
    id: 'npm-cache',
    group: VolumeGroup.clearNow,
    paths: ['.npm/_cacache'],
  ),
  VolumeEntry(
    id: 'npx',
    group: VolumeGroup.clearNow,
    paths: ['.npm/_npx'],
    perChild: true,
  ),
  VolumeEntry(id: 'uv', group: VolumeGroup.clearNow, paths: ['.cache/uv']),
  VolumeEntry(
    id: 'bun',
    group: VolumeGroup.clearNow,
    paths: ['.bun/install/cache'],
  ),
  VolumeEntry(
    id: 'updaters',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/orca-updater', 'Library/Caches/whimsical-updater'],
    patternParent: 'Library/Caches',
    patternSuffix: '.ShipIt',
  ),
  VolumeEntry(
    id: 'homebrew',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/Homebrew'],
  ),
  VolumeEntry(
    id: 'goimports',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/goimports'],
  ),
  VolumeEntry(
    id: 'electron',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/electron'],
  ),
  VolumeEntry(
    id: 'electron-builder',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/electron-builder'],
  ),
  VolumeEntry(
    id: 'pip',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/pip'],
  ),
  VolumeEntry(
    id: 'pnpm',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/pnpm'],
  ),
  VolumeEntry(
    id: 'xcode-derived',
    group: VolumeGroup.clearNow,
    paths: ['Library/Developer/Xcode/DerivedData'],
  ),
  VolumeEntry(
    id: 'playwright',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/ms-playwright'],
  ),
  // The photo analysis of macOS (mediaanalysisd) compiles its models into a
  // cache in its own container and never removes a copy it did not finish:
  // <macOS build>/<hash>/<hash>.tmp.<number>.bundle. Only those belong to the
  // entry. The finished <hash>.bundle beside them is in use and stays.
  VolumeEntry(
    id: 'photo-analysis',
    group: VolumeGroup.clearNow,
    nested: NestedPattern(
      root:
          'Library/Containers/com.apple.mediaanalysisd/Data/Library/Caches'
          '/com.apple.mediaanalysisd/com.apple.e5rt.e5bundlecache',
      steps: [
        r'^[0-9]{2}[A-Z][0-9]{1,5}[a-z]?$',
        r'^[0-9A-Fa-f]{64}$',
        r'^[0-9A-Fa-f]{64}\.tmp\.[0-9]+\.bundle$',
      ],
      shown: '*/*/*.tmp.*.bundle',
      quietFor: Duration(minutes: 10),
    ),
  ),

  // Cần bạn xem trước: data, settings, or installed again only by hand.
  VolumeEntry(
    id: 'claude-vm',
    group: VolumeGroup.reviewFirst,
    paths: ['Library/Application Support/Claude/vm_bundles'],
  ),
  VolumeEntry(
    id: 'android-avd',
    group: VolumeGroup.reviewFirst,
    paths: ['.android/avd'],
  ),
  VolumeEntry(
    id: 'codex-runtimes',
    group: VolumeGroup.reviewFirst,
    paths: ['.cache/codex-runtimes'],
  ),
  VolumeEntry(
    id: 'codebase-memory',
    group: VolumeGroup.reviewFirst,
    paths: ['.cache/codebase-memory-mcp'],
  ),
  VolumeEntry(
    id: 'simulators',
    group: VolumeGroup.reviewFirst,
    paths: ['Library/Developer/CoreSimulator/Devices'],
  ),
  VolumeEntry(id: VolumeEntry.dockerId, group: VolumeGroup.reviewFirst),
];

/// The entry with [id], or null; clearing refuses an id it does not know.
VolumeEntry? entryOf(String id) {
  for (final entry in volumeCatalog) {
    if (entry.id == id) return entry;
  }
  return null;
}

/// Below this a place is left out of the view: too small to matter.
const int shownThreshold = 50 * 1000 * 1000;

/// One measuring of the disk: when, the volume, and the bytes of every entry
/// that exists. Only ids and sizes, never a file name.
class VolumeMeasurement {
  VolumeMeasurement({
    this.at,
    this.diskTotal = 0,
    this.diskFree = 0,
    Map<String, int>? bytes,
    Set<String>? unreadable,
    this.docker,
  }) : bytes = bytes ?? {},
       unreadable = unreadable ?? {};

  /// Throws on a damaged file; the caller treats that as never measured.
  factory VolumeMeasurement.fromJson(Map<String, dynamic> json) =>
      VolumeMeasurement(
        at: json['at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
        diskTotal: json['diskTotal'] as int? ?? 0,
        diskFree: json['diskFree'] as int? ?? 0,
        bytes: {
          for (final MapEntry(:key, :value)
              in (json['entries'] as Map<String, dynamic>).entries)
            if (value is int && entryOf(key) != null) key: value,
        },
        unreadable: {
          for (final id in json['unreadable'] as List<dynamic>? ?? const [])
            if (id is String && entryOf(id) != null) id,
        },
        docker: json['docker'] == null
            ? null
            : DockerUsage.fromJson(json['docker'] as Map<String, dynamic>),
      );

  /// When the last full measuring finished; null while none has.
  DateTime? at;

  /// The volume the home folder lies on, in bytes.
  int diskTotal;
  int diskFree;

  /// Allocated bytes per entry id, hard links counted once. An entry whose
  /// folders do not exist has no key.
  final Map<String, int> bytes;

  /// The ids of entries whose folder is there but may not be read: macOS
  /// keeps the container of another program closed until the owner allows
  /// it. Such an entry has no size, and its row says why.
  final Set<String> unreadable;

  DockerUsage? docker;

  int get diskUsed => diskTotal - diskFree;

  /// What the "Dọn" buttons together could free, counting only the places
  /// big enough to be shown. An estimate: shared files free less.
  int get clearableBytes {
    var sum = 0;
    for (final entry in volumeCatalog) {
      if (entry.group != VolumeGroup.clearNow) continue;
      final size = bytes[entry.id] ?? 0;
      if (size >= shownThreshold) sum += size;
    }
    return sum;
  }

  /// What the row of [entry] shows as its size; 0 for none.
  int sizeOf(VolumeEntry entry) =>
      (entry.isDocker ? docker?.clearable : bytes[entry.id]) ?? 0;

  /// What puts [entry] into the list and orders it: its size, or for a
  /// Docker with hardly anything to clear what its volumes hold. They are
  /// worth knowing about, although the row never counts them.
  int _weightOf(VolumeEntry entry) {
    final size = sizeOf(entry);
    if (!entry.isDocker || size >= shownThreshold) return size;
    return math.max(size, docker?.unusedVolumes ?? 0);
  }

  /// Whether the folder of [entry] could not be read when it was measured.
  bool isUnreadable(VolumeEntry entry) => unreadable.contains(entry.id);

  /// The rows of one group, largest first, leaving out what does not exist
  /// or is smaller than [shownThreshold]. What could not be read comes
  /// before them: nobody knows its size, and it may be the largest.
  List<VolumeEntry> shown(VolumeGroup group) =>
      [
        for (final entry in volumeCatalog)
          if (entry.group == group &&
              (isUnreadable(entry) || _weightOf(entry) >= shownThreshold))
            entry,
      ]..sort((a, b) {
        if (isUnreadable(a) != isUnreadable(b)) return isUnreadable(a) ? -1 : 1;
        final byWeight = _weightOf(b).compareTo(_weightOf(a));
        return byWeight != 0 ? byWeight : a.id.compareTo(b.id);
      });

  Map<String, dynamic> toJson() => {
    'at': at?.millisecondsSinceEpoch,
    'diskTotal': diskTotal,
    'diskFree': diskFree,
    'entries': bytes,
    if (unreadable.isNotEmpty) 'unreadable': unreadable.toList()..sort(),
    if (docker case final docker?) 'docker': docker.toJson(),
  };
}

/// Total size and free space of the volume [path] lies on, from `df -k`.
/// Null when the answer makes no sense.
({int total, int free})? parseDfOutput(String output) {
  final lines = output.trim().split('\n');
  if (lines.length < 2) return null;
  final fields = lines[1].split(RegExp(r'\s+'));
  if (fields.length < 4) return null;
  final total = int.tryParse(fields[1]);
  final free = int.tryParse(fields[3]);
  if (total == null || free == null) return null;
  return (total: total * 1024, free: free * 1024);
}

/// One open file as `lsof -F pcn` reports it: which program, which path.
/// Working directories and mapped files are in there too; an open file is an
/// open file, whatever the program does with it.
class OpenFile {
  const OpenFile({
    required this.pid,
    required this.command,
    required this.path,
  });

  final int pid;
  final String command;
  final String path;
}

/// Reads the field output of `lsof +c 0 -n -P -F pcn`: p is a process, c its
/// name, n a path. Network entries and everything else that is not a path
/// under a watched folder simply never matches.
List<OpenFile> parseLsofOutput(String output) {
  final open = <OpenFile>[];
  var pid = 0;
  var command = '';
  for (final line in output.split('\n')) {
    if (line.isEmpty) continue;
    final value = line.substring(1);
    switch (line[0]) {
      case 'p':
        pid = int.tryParse(value) ?? 0;
        command = '';
      case 'c':
        command = value;
      case 'n':
        open.add(OpenFile(pid: pid, command: command, path: value));
    }
  }
  return open;
}

/// One running process as `ps -axww -o pid=,args=` reports it. [line] may
/// carry passwords and tokens: it is only ever searched for a cache's path
/// and for the names of Gradle's programs, never kept, shown or logged.
class ProcessLine {
  const ProcessLine({required this.pid, required this.line});

  final int pid;
  final String line;
}

/// Reads one process per line: its pid, then its command line.
List<ProcessLine> parsePsOutput(String output) => [
  for (final match in _psLine.allMatches(output))
    ProcessLine(pid: int.parse(match.group(1)!), line: match.group(2)!),
];
final RegExp _psLine = RegExp(r'^\s*(\d+)\s+(.*)$', multiLine: true);

/// The programs started from [root]: those whose command line names a path
/// in it. Open files alone miss them, because node and python read a script
/// and close it again.
Set<int> pidsStartedFrom(Iterable<ProcessLine> processes, String root) {
  // The path itself or something below it, not a sibling that merely begins
  // the same. In any case of its letters, as the disk of a Mac takes it.
  final named = RegExp(
    '${RegExp.escape(root)}(?![^/\\s:"\'=,;])',
    caseSensitive: false,
  );
  return {
    for (final process in processes)
      if (named.hasMatch(process.line)) process.pid,
  };
}

/// Whether [executable] is one of macOS's own services, such as Notification
/// Center or Spotlight. They look at files of every app and hold some open
/// for days, but need none of them, and nobody can close them.
///
/// Tools in a bin folder keep counting: /System/Library also contains Ruby,
/// which runs other people's scripts. So does an unknown executable.
bool isServiceOfMacOS(String? executable) =>
    executable != null &&
    (executable.startsWith('/System/Library/') ||
        executable.startsWith('/usr/libexec/')) &&
    !executable.contains('/bin/');

/// Whether [path] is [root] or lies inside it.
bool isWithin(String root, String path) =>
    path == root || path.startsWith('$root/');

/// The programs holding something open under [root].
Set<int> pidsUsing(Iterable<OpenFile> open, String root) => {
  for (final file in open)
    if (isWithin(root, file.path)) file.pid,
};

/// What the programs [pids] are called, sorted, each name once. The names
/// come from the table of open files, never from a command line. One without
/// a name there comes last, as "pid 789"; [pidOfUnnamed] knows it again.
List<String> namesOf(Set<int> pids, Iterable<OpenFile> open) {
  if (pids.isEmpty) return const [];
  final names = {for (final file in open) file.pid: file.command};
  final named = <String>{};
  final unnamed = <String>{};
  for (final pid in pids) {
    final name = names[pid] ?? '';
    name.isEmpty ? unnamed.add('$_unnamed$pid') : named.add(name);
  }
  return [...named.toList()..sort(), ...unnamed.toList()..sort()];
}

const String _unnamed = 'pid ';

/// The process number in a name that [namesOf] made up, and null for a real
/// one.
int? pidOfUnnamed(String name) => name.startsWith(_unnamed)
    ? int.tryParse(name.substring(_unnamed.length))
    : null;

/// Why a clearing refused before touching anything; the strings file turns
/// these into words.
enum ClearTrouble {
  /// The folder is not what it must be: a link somewhere along the way,
  /// another owner, another volume, or not a folder at all. Nothing is
  /// deleted then; something is wrong.
  unsafePath,

  /// Running programs hold it open; the run says which.
  inUse,

  /// What is in use could not be read, so nothing was touched.
  checkFailed,

  /// macOS does not let this app read the folder, which lies in the
  /// container of another program. Nothing was touched.
  unreadable,

  /// Docker stopped answering or failed while it was deleting; what became
  /// of it is unknown.
  dockerFailed,

  /// Docker did not answer the questions before deleting an image, so
  /// nothing was deleted.
  dockerSilent,

  /// The image is no longer the one the dialog asked about.
  imageChanged,

  /// Docker itself refused to delete the image, and no container explains it.
  imageRefused,

  /// Gradle is building, or it is not certain that it is not.
  gradleBuilding,

  /// Gradle was asked to stop and did not; the run says which helper.
  gradleStays,
}
