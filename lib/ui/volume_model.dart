/// What the "Volume" tab knows about the disk: the fixed list of places that
/// may be taken up by caches, and the helpers that read the tools' answers.
///
/// Pure functions and values, without Flutter imports, like day_model.dart.
/// Nothing here touches the disk; volume_service.dart does, and only through
/// the fixed paths of this catalog. No path ever comes from the interface, a
/// stored file or the output of a tool.
///
/// Nearly all of them lie under the home folder. The few that do not are
/// [OutsideFolders]: only measured and shown, never cleared.
///
/// One entry has no fixed place at all: the `Library` folders of Unity
/// projects, see [UnityLibraries]. Its projects are looked for in folders
/// that the owner chose, which is the one exception to the rule about paths.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'docker_model.dart';

/// The two groups of the view.
enum VolumeGroup {
  /// Made again by itself when needed; has a "Dọn" button.
  clearNow,

  /// Holds data, settings or something to be installed again by hand: only
  /// "Mở trong Finder" and an explanation, never a clear button.
  reviewFirst,

  /// Files that macOS protects and removes itself. The app only says how
  /// much they take up, where macOS lets it measure that, and which switch
  /// of macOS makes them go. It never deletes them and never counts them as
  /// clearable.
  advice,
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
    this.downloads,
    this.dataInside = const [],
    this.heldBy = const [],
    this.versions,
    this.outside,
    this.projects,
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

  /// The entry is not a folder but the downloads of a tool in one, each a
  /// folder with a known name; see [DownloadFolders]. Everything else in
  /// that folder is never counted and never touched.
  final DownloadFolders? downloads;

  /// What some versions of the tool keep inside its cache folder although
  /// it is no cache: each a path below every folder of [paths]. Nobody can
  /// download it again, so the whole entry is refused while one of them is
  /// there, and also while nobody can tell for certain that it is not: a
  /// link or a file on the way to it, or a folder that may not be read. The
  /// deleting itself passes these paths by as well, whatever it was told.
  final List<String> dataInside;

  /// Programs that use the entry for as long as they run, whatever they have
  /// open at the moment: each is the end of the path of an executable, as
  /// the kernel knows it. Chrome reads and writes its cache without keeping
  /// its files open.
  final List<String> heldBy;

  /// The entry is not a folder to empty but single files in one: the old
  /// versions of a program; see [VersionFiles].
  final VersionFiles? versions;

  /// The entry lies outside the home folder. Such a place is only measured
  /// and shown, whatever its group says; see [OutsideFolders].
  final OutsideFolders? outside;

  /// The entry is not a place but a kind of folder, one in every Unity
  /// project below the folders the owner chose; see [UnityLibraries]. Each
  /// project has a row of its own and is cleared for itself, never by the id
  /// of the entry.
  final UnityLibraries? projects;

  /// Whether the "Dọn" button may ever stand beside this entry.
  bool get isClearable => group == VolumeGroup.clearNow && outside == null;

  /// The Docker entry has no path: its numbers come from the Docker socket,
  /// and its images are cleared through it.
  static const String dockerId = 'docker';

  bool get isDocker => id == dockerId;

  /// The models of Apple Intelligence: only macOS removes them, after its
  /// owner has turned the feature off.
  static const String appleIntelligenceId = 'apple-intelligence';

  /// Gradle's cache: the only one whose holders this app offers to stop.
  static const String gradleId = 'gradle';

  /// The `Library` folders of Unity projects: the only entry whose places
  /// the owner chooses.
  static const String unityId = 'unity-library';
}

/// What a tool downloads into a folder that is not only a cache: each
/// download is a folder of its own directly in [parent], called by its kind
/// and a number, as `chromium-1260`. Only a real folder with exactly such a
/// name belongs to the entry, and it goes as a whole. Every other name in
/// [parent] is somebody's data or the tool's own bookkeeping, and is neither
/// counted nor touched, whatever it is: nobody can list everything that may
/// ever lie there, so the downloads are listed instead.
///
/// Playwright keeps its browsers like this in `ms-playwright`, and beside
/// them the browser profiles of Playwright MCP and of `playwright-cli`, with
/// everything their owner is logged in to.
///
/// The build cache of Go is such a folder too, see [twoHexDigits]: beside
/// what it built, `go-build` holds the inputs that fuzzing found.
class DownloadFolders {
  const DownloadFolders({
    required this.parent,
    required this.kinds,
    required String this.marker,
  }) : twoHexDigits = false;

  /// The build cache of Go: 256 folders in [parent], called `00` to `ff`.
  /// They are what `go clean -cache` removes, and Go makes them again at
  /// its next run.
  const DownloadFolders.twoHexDigits({required this.parent})
    : kinds = const [],
      marker = null,
      twoHexDigits = true;

  /// The fixed folder the downloads lie in, relative to the home folder.
  final String parent;

  /// What the tool can download, as it begins the name of the folder: each
  /// kind for itself, never a pattern. A folder of a profile may be called
  /// by letters, a dash and digits as well.
  final List<String> kinds;

  /// The file in a download that tells the tool it is complete. It goes
  /// before everything else of the download: a download that was only
  /// partly deleted must not pass for one that needs no downloading. Null
  /// where the tool has no such file.
  final String? marker;

  /// The folders are not called by a kind and a number but by exactly two
  /// hexadecimal digits in small letters, which is the whole rule of Go's
  /// own `go clean -cache`: `[0-9a-f][0-9a-f]`. Together they are one
  /// cache, so whoever uses anything in [parent] keeps all of them.
  final bool twoHexDigits;

  /// Whether [name] is how the tool calls one of its downloads: a kind, a
  /// dash and the number of the build, `firefox-1589`, or between kind and
  /// dash the mark of a build that is kept for one older macOS,
  /// `webkit_mac14_arm64_special-2251`. With [twoHexDigits], whether it is
  /// two such digits and nothing else.
  bool has(String name) {
    if (twoHexDigits) return _twoHexDigits.hasMatch(name);
    final dash = name.lastIndexOf('-');
    if (dash <= 0 || !_digits.hasMatch(name.substring(dash + 1))) return false;
    final kind = name.substring(0, dash);
    return kinds.contains(_forOneMacOS.firstMatch(kind)?.group(1) ?? kind);
  }

  static final RegExp _twoHexDigits = RegExp(r'^[0-9a-f][0-9a-f]$');

  static final RegExp _forOneMacOS = RegExp(
    r'^(.+)_mac[0-9]+(?:\.[0-9]+)?(?:_arm64)?_special$',
  );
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

/// The versions of a program that keeps each one as a single file in one
/// fixed folder, and a fixed link that names the one it starts. Only regular
/// files whose whole name matches [name] belong to the entry, and never the
/// one [current] leads to, one that runs, or one that has a second hard link:
/// deleting a name of a file that has another frees nothing. Without knowing
/// which version is the current one, none is touched.
class VersionFiles {
  const VersionFiles({
    required this.folder,
    required this.current,
    required this.name,
    required this.quietFor,
  });

  /// The folder of the versions, relative to the home folder.
  final String folder;

  /// The link to the version in use, relative to the home folder. It is only
  /// read, to know which file to keep.
  final String current;

  /// The pattern for the whole name of a version.
  final String name;

  /// How long a version must have stood unchanged before it is cleared: an
  /// update writes the new one first and moves the link afterwards.
  final Duration quietFor;
}

/// Fixed folders outside the home folder, as absolute paths. They are only
/// measured and shown: nothing in them is ever cleared by this app.
class OutsideFolders {
  const OutsideFolders({required this.roots, this.largeChildren = false});

  final List<String> roots;

  /// Not the folders themselves count, but their direct subfolders that
  /// belong to the user and take up [shownThreshold] or more, each one for
  /// itself and by its name; see [LargeFolder].
  final bool largeChildren;
}

/// One large folder directly in a place of [OutsideFolders]. Its name is
/// kept in memory only, never stored or logged: it may say what its owner
/// works on.
class LargeFolder {
  const LargeFolder({required this.name, required this.bytes});

  /// The name of the folder itself, without the place it lies in.
  final String name;
  final int bytes;
}

/// The `Library` folder of every Unity project that lies in a folder the
/// owner chose, or up to [depth] folders below one. Unity makes this folder
/// again when the project is opened, so it can be cleared; everything else in
/// a project is somebody's work and is never touched.
///
/// A project is a real folder that holds the real folders [assets],
/// [packages] and [settings] with the file [version] in it, and a real
/// [library] beside them. No link is followed to find one, no other volume is
/// entered, and nothing is looked for inside a project that was found.
class UnityLibraries {
  const UnityLibraries({required this.depth, required this.quietFor});

  /// How many folders below a chosen folder a project may lie. The chosen
  /// folder itself may be one, which is 0.
  final int depth;

  /// How long the lock file of a project and the folder it lies in must have
  /// stood unchanged before the lock counts as left behind by a crash.
  final Duration quietFor;

  /// What makes a folder a Unity project.
  static const String assets = 'Assets';
  static const String packages = 'Packages';
  static const String settings = 'ProjectSettings';
  static const String version = 'ProjectSettings/ProjectVersion.txt';

  /// The one folder of a project that is cleared, and only what is in it.
  static const String library = 'Library';

  /// Where Unity keeps what belongs to one run of a project, and the file
  /// that says the project is open. Both are only looked at.
  static const String temp = 'Temp';
  static const String lockFile = 'Temp/UnityLockfile';

  /// The databases of `Library` and the files that lock them, which go
  /// before everything else in it. They say what Unity imported and where
  /// the results lie. A clearing that is stopped halfway then leaves no
  /// database that points to files that are gone, only files no database
  /// knows.
  static const List<String> databases = [
    'ArtifactDB',
    'SourceAssetDB',
    'ArtifactDB-lock',
    'SourceAssetDB-lock',
  ];
}

/// One Unity project that was found with a `Library` folder. Its name, its
/// path and its size are kept in memory only, never stored or logged: they
/// say what their owner works on.
class UnityProject {
  const UnityProject({
    required this.folder,
    required this.relative,
    required this.device,
    required this.inode,
    required this.libraryInode,
    required this.bytes,
    this.isUnreadable = false,
  });

  /// The chosen folder it was found in, relative to the home folder.
  final String folder;

  /// The folder of the project itself, relative to the home folder.
  final String relative;

  /// What tells the folder of the project and its `Library` from every other
  /// folder, also from one that later takes their names.
  final int device;
  final int inode;
  final int libraryInode;

  /// What `Library` takes up; 0 while [isUnreadable].
  final int bytes;

  /// macOS, or the permissions of the folder, did not let `Library` be
  /// listed. Nobody knows its size then, which is not the same as nothing:
  /// the project has a row that says so, without a size and without a
  /// button.
  final bool isUnreadable;

  /// Whether the project has a row: its `Library` is large enough to be
  /// shown, like every other place, or could not be read.
  bool get isShown => isUnreadable || bytes >= shownThreshold;

  /// The `Library` folder, relative to the home folder.
  String get library => '$relative/${UnityLibraries.library}';
}

/// What each of [projects] is called in its row: the end of its path, as
/// short as it can be and still tell the project from the others. Two
/// worktrees of one project have the same last folder, so they are called
/// by one folder more.
Map<UnityProject, String> unityTitles(Iterable<UnityProject> projects) {
  final all = projects.toList();
  String tail(UnityProject project, int length) {
    final segments = project.relative.split('/');
    return segments
        .sublist(length >= segments.length ? 0 : segments.length - length)
        .join('/');
  }

  final titles = <UnityProject, String>{};
  for (final project in all) {
    final segments = project.relative.split('/').length;
    var length = 1;
    while (length < segments &&
        all.any(
          (other) =>
              !identical(other, project) &&
              other.relative != project.relative &&
              tail(other, length) == tail(project, length),
        )) {
      length++;
    }
    titles[project] = tail(project, length);
  }
  return titles;
}

/// Why a folder that the owner chose is not searched for projects.
enum FolderRefusal {
  /// The home folder itself, or a folder it lies in: the app never searches
  /// the whole home folder.
  home,

  /// Outside the home folder, or on another volume. Everything this app
  /// clears lies in the home folder, on its volume.
  outside,

  /// In `~/Library` or the Trash: the data of every program, which macOS
  /// guards in many places.
  protected,

  /// Not a real folder of the user: gone, a file, or somebody else's.
  unusable,

  /// macOS, or the permissions of a folder on the way, did not let the app
  /// look at it, so nobody knows what it is. A folder that was refused is
  /// never taken for one that is fine, nor for one that is not there.
  unreadable,
}

/// Why a folder that was chosen earlier could not be searched this time.
enum FolderTrouble {
  /// It is not there any more.
  missing,

  /// macOS, or its own permissions, did not let it be read.
  unreadable,

  /// It is no longer a real folder of the user below the home folder: a link
  /// took its place or stands on the way to it, or it changed its owner or
  /// its volume.
  unsafe,
}

/// The folders directly under the home folder in which no folder can be
/// chosen: `~/Library` holds the data of every program, much of it behind a
/// question of macOS, and is itself a folder called `Library`; the Trash
/// needs Full Disk Access.
const List<String> protectedTops = ['Library', '.Trash'];

/// Folders that the search never enters, by the end of their names: the
/// photo library, which macOS guards with a question of its own.
const List<String> neverEntered = ['.photoslibrary'];

/// Whether the search for projects may enter a folder called [name]. Hidden
/// folders hold the data of tools and of version control, never a project
/// that somebody opens in Unity.
bool isSearched(String name) =>
    name.isNotEmpty &&
    !name.startsWith('.') &&
    !neverEntered.any(name.toLowerCase().endsWith);

/// What is wrong with the shape of [relative] as a chosen folder, or null:
/// 'path' unless it is a path below the home folder that names every folder
/// on the way, none of them `.` or `..`, and 'protected' when it begins in
/// one of [protectedTops]. Only the shape; whether such a folder is there,
/// and whose it is, the service asks the disk.
String? searchFolderShape(String relative) {
  if (relative.isEmpty || relative.startsWith('/')) return 'path';
  final segments = relative.split('/');
  if (segments.any((s) => s.isEmpty || s == '.' || s == '..')) return 'path';
  // In any case of its letters, as the disk of a Mac takes it.
  final top = segments.first.toLowerCase();
  return protectedTops.any((name) => name.toLowerCase() == top)
      ? 'protected'
      : null;
}

/// What the rows of [projects] take up together: only those large enough
/// to have a row count, as with every other place, and never one whose
/// `Library` could not be read.
int unityBytes(Iterable<UnityProject> projects) => projects.fold(
  0,
  (sum, project) => !project.isUnreadable && project.bytes >= shownThreshold
      ? sum + project.bytes
      : sum,
);

/// Every place the tab knows, in its groups. The view orders by size; this
/// order only decides ids.
const List<VolumeEntry> volumeCatalog = [
  // Dọn được ngay: made again by itself when needed.

  // Not the folder of Go's build cache as a whole: Go keeps the inputs
  // that fuzzing found in `fuzz` there, and no build brings those back. So
  // only what `go clean -cache` removes belongs to the entry, the folders
  // called by two hexadecimal digits. `fuzz` and the files Go keeps beside
  // them stay: README, trim.txt, testexpire.txt, and from Go 1.28 on
  // size.txt and cache.log.
  VolumeEntry(
    id: 'go-build',
    group: VolumeGroup.clearNow,
    downloads: DownloadFolders.twoHexDigits(parent: 'Library/Caches/go-build'),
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
  // Not the folder of Playwright as a whole: Playwright MCP and
  // playwright-cli keep browser profiles in it, with everything their owner
  // is logged in to, and `playwright install` does not bring those back. So
  // only what that command downloads belongs to the entry, by the names
  // Playwright gives its folders: every kind its list of browsers has had
  // since version 1.0, with dashes written as underscores.
  VolumeEntry(
    id: 'playwright',
    group: VolumeGroup.clearNow,
    downloads: DownloadFolders(
      parent: 'Library/Caches/ms-playwright',
      kinds: [
        'chromium',
        'chromium_headless_shell',
        'chromium_tip_of_tree',
        'chromium_tip_of_tree_headless_shell',
        'chromium_with_symbols',
        'firefox',
        'firefox_asan',
        'firefox_beta',
        'firefox_stable',
        'webkit',
        'webkit_technology_preview',
        'ffmpeg',
        'android',
        'winldd',
      ],
      marker: 'INSTALLATION_COMPLETE',
    ),
  ),
  // Only the cache: bookmarks, history and passwords of Chrome lie under
  // Application Support. Refused while Chrome runs, which shows only by its
  // executable, because it keeps hardly any file of the cache open.
  VolumeEntry(
    id: 'chrome',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/Google/Chrome'],
    heldBy: ['/Google Chrome.app/Contents/MacOS/Google Chrome'],
  ),
  VolumeEntry(
    id: 'puppeteer',
    group: VolumeGroup.clearNow,
    paths: ['.cache/puppeteer'],
  ),
  // Camoufox is called Camoucat now, and its packages keep the browser in a
  // folder of that name. A browser that was installed under the old name
  // stays where it is: the new packages go on using the old folder while
  // there is no new one, and camoufox-js of npm knows no other. So these are
  // two places, each with a row, its own command and a clearing of its own.
  //
  // The folder of Camoucat is not only a cache. Its paid mode keeps whole
  // browser sessions of its owner in pro/profiles there, some of them the
  // only copy, and no download brings those back. So the new row is only
  // the folder that every downloaded build lies in, browsers. The old folder
  // cannot be narrowed like that, because older builds lie in it directly:
  // it is not cleared at all while pro/profiles may be in it.
  VolumeEntry(
    id: 'camoufox',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/camoufox'],
    dataInside: ['pro/profiles'],
  ),
  VolumeEntry(
    id: 'camoucat',
    group: VolumeGroup.clearNow,
    paths: ['Library/Caches/camoucat/browsers'],
  ),
  // Claude Code keeps every version it ever updated to, each as one file of
  // some 300 MB. The one that ~/.local/bin/claude leads to stays, and so
  // does every one that still runs in some terminal.
  VolumeEntry(
    id: 'claude-code',
    group: VolumeGroup.clearNow,
    versions: VersionFiles(
      folder: '.local/share/claude/versions',
      current: '.local/bin/claude',
      name: r'^[0-9]+\.[0-9]+\.[0-9]+$',
      quietFor: Duration(minutes: 10),
    ),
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
  // Unity keeps what it imported and compiled in the Library folder of each
  // project, often several gigabytes, and makes it again at the next
  // opening. Projects can be anywhere, so the owner says where to look.
  VolumeEntry(
    id: VolumeEntry.unityId,
    group: VolumeGroup.clearNow,
    projects: UnityLibraries(depth: 4, quietFor: Duration(minutes: 10)),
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
  // What programs and scripts left in /private/tmp. Nobody can know whether
  // one of them still needs its folder, so these are only shown.
  VolumeEntry(
    id: 'tmp',
    group: VolumeGroup.reviewFirst,
    outside: OutsideFolders(roots: ['/private/tmp'], largeChildren: true),
  ),

  // Chỉ macOS dọn được: only measured, for the advice that goes with it.
  VolumeEntry(
    id: VolumeEntry.appleIntelligenceId,
    group: VolumeGroup.advice,
    outside: OutsideFolders(
      roots: [
        '/System/Library/AssetsV2/com_apple_MobileAsset_UAF_FM_GenerativeModels',
        '/System/Library/AssetsV2/com_apple_MobileAsset_UAF_FM_Visual',
      ],
    ),
  ),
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

/// Below this nothing is said about what only macOS can remove: turning off
/// a feature of macOS is not worth it for less.
const int adviceThreshold = 1000 * 1000 * 1000;

/// The first number of a version of macOS as the kernel says it, "15.3.1".
/// Null for anything else, and for none.
int? macOSMajorOf(String? version) {
  if (version == null) return null;
  final match = RegExp(r'^(\d+)(\.\d+)*$').firstMatch(version.trim());
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// Whether macOS [major] has the switch that turns Apple Intelligence off.
/// It came with macOS 15, and macOS 27 has none any more. A version nobody
/// could read counts as without: advice must not send its reader to look for
/// a switch that is not there.
bool hasAppleIntelligenceSwitch(int? major) =>
    major != null && major >= 15 && major < 27;

/// One measuring of the disk: when, the volume, and the bytes of every entry
/// that exists. Only ids and sizes, never a file name. With it goes which
/// advice its owner chose not to see, again as ids only.
class VolumeMeasurement {
  VolumeMeasurement({
    this.at,
    this.diskTotal = 0,
    this.diskFree = 0,
    Map<String, int>? bytes,
    Set<String>? unreadable,
    Set<String>? unanswered,
    Set<String>? hidden,
    this.docker,
  }) : bytes = bytes ?? {},
       unreadable = unreadable ?? {},
       unanswered = unanswered ?? {},
       hidden = hidden ?? {};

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
        // A file from before this was noted has none: for that version an
        // entry without a size was a folder that is not there.
        unanswered: {
          for (final id in json['unanswered'] as List<dynamic>? ?? const [])
            if (id is String && entryOf(id) != null) id,
        },
        hidden: hiddenIn(json['hidden']),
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
  /// folders do not exist has no key. For the `Library` folders of Unity
  /// projects it is what all the rows together take up, without a name or a
  /// size of any single project.
  final Map<String, int> bytes;

  /// The ids of entries whose folder is there but may not be read: macOS
  /// keeps the container of another program closed until the owner allows
  /// it, and lets an app see that the folders of the models of Apple
  /// Intelligence are there, but not what is in them. Such an entry has no
  /// size, never a size of zero, and its row says why.
  final Set<String> unreadable;

  /// The ids of entries this measuring has no answer for: macOS was still
  /// asking its owner whether the app may look into their folder. Such an
  /// entry has neither a size nor a refusal here, like one whose folder is
  /// not there, but for another reason, and only this tells the two apart.
  /// A folder that is not there, a small one and a refused one were looked
  /// at; this one was not, so it is looked at again when the tab opens,
  /// however fresh the rest is, also in a later run of the app.
  final Set<String> unanswered;

  /// The ids of the advice that its owner chose not to see any more. Where
  /// macOS does not let the app look into the folders of the models, the
  /// advice about Apple Intelligence cannot go away by itself: the folders
  /// are there whether the switch is on or off. Whoever turned it off, or
  /// has read enough, hides it.
  ///
  /// A choice, and no measuring. It is kept here all the same, so that it
  /// is stored with the measurement and "Xoá toàn bộ dữ liệu", which removes
  /// that, brings the advice back. Only advice is ever hidden, see
  /// [isHidden].
  final Set<String> hidden;

  DockerUsage? docker;

  int get diskUsed => diskTotal - diskFree;

  /// What the "Dọn" buttons together could free, counting only the places
  /// big enough to be shown. An estimate: shared files free less.
  int get clearableBytes {
    var sum = 0;
    for (final entry in volumeCatalog) {
      if (!entry.isClearable) continue;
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

  /// Whether the owner hid [entry]. Only advice can be hidden, whatever
  /// [hidden] holds: a place that can be cleared, or that its owner should
  /// look at, is always shown.
  bool isHidden(VolumeEntry entry) =>
      entry.group == VolumeGroup.advice && hidden.contains(entry.id);

  /// The advice that would stand in the tab had its owner not hidden it,
  /// so that the tab can offer to bring it back. Advice that there is no
  /// reason for is not among it: about that nothing is said at all.
  List<VolumeEntry> get hiddenAdvice => [
    for (final entry in volumeCatalog)
      if (isHidden(entry) &&
          (isUnreadable(entry) || _weightOf(entry) >= adviceThreshold))
        entry,
  ];

  /// The rows of one group, largest first, leaving out what does not exist
  /// or is smaller than [shownThreshold], and for [VolumeGroup.advice] than
  /// [adviceThreshold], and the advice that its owner hid. What could not be
  /// read comes before them: nobody knows its size, and it may be the
  /// largest. The `Library` folders of Unity projects are not among them:
  /// the view adds one row per project.
  List<VolumeEntry> shown(VolumeGroup group) {
    final atLeast = group == VolumeGroup.advice
        ? adviceThreshold
        : shownThreshold;
    return [
      for (final entry in volumeCatalog)
        // The projects of Unity have a row each; the entry itself has none.
        if (entry.group == group &&
            entry.projects == null &&
            !isHidden(entry) &&
            (isUnreadable(entry) || _weightOf(entry) >= atLeast))
          entry,
    ]..sort((a, b) {
      if (isUnreadable(a) != isUnreadable(b)) return isUnreadable(a) ? -1 : 1;
      final byWeight = _weightOf(b).compareTo(_weightOf(a));
      return byWeight != 0 ? byWeight : a.id.compareTo(b.id);
    });
  }

  Map<String, dynamic> toJson() => {
    'at': at?.millisecondsSinceEpoch,
    'diskTotal': diskTotal,
    'diskFree': diskFree,
    'entries': bytes,
    if (unreadable.isNotEmpty) 'unreadable': unreadable.toList()..sort(),
    if (unanswered.isNotEmpty) 'unanswered': unanswered.toList()..sort(),
    if (hidden.isNotEmpty) 'hidden': hidden.toList()..sort(),
    if (docker case final docker?) 'docker': docker.toJson(),
  };
}

/// Which advice a stored file says its owner hid, from what stands under
/// `hidden` there: a list with the ids of advice. A file from before there
/// was such a choice has none. A value that is anything else is damaged,
/// and so is an id in it that names no advice. Each then counts as not
/// hidden: the advice is shown again, which loses nothing, and the rest of
/// the file is read as it is.
Set<String> hiddenIn(Object? stored) => {
  if (stored is List)
    for (final id in stored)
      if (id is String && entryOf(id)?.group == VolumeGroup.advice) id,
};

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

/// What tells a file from every other one, also from one that has its
/// name: the device it lies on, as the unsigned number lsof prints, and its
/// inode. `StatFacts.identity` gives the same for a path.
typedef FileIdentity = (int device, int inode);

/// One open file as `lsof -F pcfDin` reports it: which program, which path,
/// and which file that is. Working directories and mapped files are in there
/// too; an open file is an open file, whatever the program does with it.
class OpenFile {
  const OpenFile({
    required this.pid,
    required this.command,
    required this.path,
    this.device,
    this.inode,
  });

  final int pid;
  final String command;

  /// The name as lsof printed it, with its own notation taken out again;
  /// see [decodeLsofName]. For a file it is the path as the kernel spells
  /// it, for a socket or a pipe whatever lsof says of it.
  final String path;

  /// Device and inode, where lsof knows them: for every file and folder of
  /// a program of the user.
  final int? device;
  final int? inode;

  /// Which file this is, whatever its name was printed as; null for what
  /// has none.
  FileIdentity? get identity => switch ((device, inode)) {
    (final device?, final inode?) => (device, inode),
    _ => null,
  };
}

/// Reads the field output of `lsof +c 0 -n -P -F pcfDin`: p is a process, c
/// its name, and for each of its files f begins a new one, D is its device,
/// i its inode and n its name. Network entries and everything else that is
/// not a path under a watched folder simply never matches.
///
/// Null when a line is not what lsof writes: a field that was not asked for,
/// a number that is none, a name with a notation lsof does not use, or a
/// file before any process. Whoever cannot read the table must not conclude
/// from it that nothing is in use.
List<OpenFile>? parseLsofOutput(String output) {
  final open = <OpenFile>[];
  int? pid;
  var command = '';
  int? device;
  int? inode;
  for (final line in output.split('\n')) {
    if (line.isEmpty) continue;
    final value = line.substring(1);
    switch (line[0]) {
      case 'p':
        pid = int.tryParse(value);
        if (pid == null) return null;
        command = '';
        device = null;
        inode = null;
      case 'c':
        command = decodeLsofName(value) ?? value;
      case 'f':
        device = null;
        inode = null;
      case 'D':
        device = value.startsWith('0x')
            ? int.tryParse(value.substring(2), radix: 16)
            : null;
        if (device == null) return null;
      case 'i':
        // Unsigned, and stat hands the same 64 bits out as a signed number.
        inode = _digits.hasMatch(value)
            ? int.tryParse(value) ?? BigInt.parse(value).toSigned(64).toInt()
            : null;
        if (inode == null) return null;
      case 'n':
        final path = decodeLsofName(value);
        if (pid == null || path == null) return null;
        open.add(
          OpenFile(
            pid: pid,
            command: command,
            path: path,
            device: device,
            inode: inode,
          ),
        );
        device = null;
        inode = null;
      default:
        return null;
    }
  }
  return open;
}

final RegExp _digits = RegExp(r'^[0-9]+$');

/// A name as lsof printed it, turned back into the name itself; null when
/// it has a notation that lsof does not write.
///
/// lsof writes a backslash as `\\`, the five usual control characters as
/// `\n`, `\t`, `\b`, `\f` and `\r`, and every byte it holds to be
/// unprintable as `\x` with two hex digits. Without a UTF-8 locale that is
/// every byte of a letter outside ASCII, so this reads such a name right
/// whatever the locale was. The other control characters lsof writes as `^A`
/// and so on, which cannot be told from a caret and a letter, so they stay as
/// printed; [lsofSpelling] writes a path the same way.
String? decodeLsofName(String printed) {
  if (!printed.contains(r'\')) return printed;
  final bytes = <int>[];
  final source = utf8.encode(printed);
  for (var at = 0; at < source.length; at++) {
    final byte = source[at];
    if (byte != 0x5C) {
      bytes.add(byte);
      continue;
    }
    if (++at >= source.length) return null;
    switch (source[at]) {
      case 0x5C: // A backslash itself.
        bytes.add(0x5C);
      case 0x6E:
        bytes.add(0x0A);
      case 0x74:
        bytes.add(0x09);
      case 0x62:
        bytes.add(0x08);
      case 0x66:
        bytes.add(0x0C);
      case 0x72:
        bytes.add(0x0D);
      case 0x78: // x and two hex digits: one byte.
        if (at + 2 >= source.length) return null;
        final high = _hexDigit(source[at + 1]);
        final low = _hexDigit(source[at + 2]);
        if (high == null || low == null) return null;
        bytes.add(high * 16 + low);
        at += 2;
      default:
        return null;
    }
  }
  return utf8.decode(bytes, allowMalformed: true);
}

/// The value of the hex digit with the code [unit], null for anything else.
int? _hexDigit(int unit) => switch (unit) {
  >= 0x30 && <= 0x39 => unit - 0x30,
  >= 0x61 && <= 0x66 => unit - 0x61 + 10,
  >= 0x41 && <= 0x46 => unit - 0x41 + 10,
  _ => null,
};

/// [path] as [decodeLsofName] gives it back when lsof prints that path: the
/// same, but with every control character other than the five that lsof
/// writes with a backslash in lsof's own `^A` notation. A folder with a
/// control character in its name is then still known again. A folder whose
/// name has a caret and a letter in that place reads the same, which can
/// only refuse more.
String lsofSpelling(String path) => path.replaceAllMapped(
  _caretInLsof,
  (match) => '^${String.fromCharCode(match[0]!.codeUnitAt(0) + 0x40)}',
);

final RegExp _caretInLsof = RegExp(r'[\x00-\x07\x0B\x0E-\x1F]');

/// [path] as ps prints it once [ProcessLine.unescaped] has taken the octal
/// notation out: tab and newline are themselves again, and every other
/// control character stands as `^A` and so on, the last one as `^?`.
String psSpelling(String path) => path.replaceAllMapped(
  _caretInPs,
  (match) => match[0] == '\x7F'
      ? '^?'
      : '^${String.fromCharCode(match[0]!.codeUnitAt(0) + 0x40)}',
);

final RegExp _caretInPs = RegExp(r'[\x00-\x08\x0B-\x1F\x7F]');

/// One running process as `ps -axww -o pid=,args=` reports it. [line] may
/// carry passwords and tokens: it is only ever searched for a cache's path
/// and for the names of Gradle's programs, never kept, shown or logged.
class ProcessLine {
  const ProcessLine({required this.pid, required this.line});

  final int pid;
  final String line;

  /// [line] with the notation of ps taken out, when it has any; null when
  /// not. ps writes a control character, and a letter its locale does not
  /// know, as a backslash and three octal digits. It writes a backslash as
  /// it is, so such a place may also be just that text: both readings are
  /// searched.
  String? get unescaped {
    if (!_octal.hasMatch(line)) return null;
    final bytes = <int>[];
    final source = utf8.encode(line);
    bool isOctal(int at) =>
        at < source.length && source[at] >= 0x30 && source[at] <= 0x37;
    for (var at = 0; at < source.length; at++) {
      if (source[at] == 0x5C &&
          isOctal(at + 1) &&
          isOctal(at + 2) &&
          isOctal(at + 3) &&
          source[at + 1] <= 0x33) {
        bytes.add(
          (source[at + 1] - 0x30) * 64 +
              (source[at + 2] - 0x30) * 8 +
              (source[at + 3] - 0x30),
        );
        at += 3;
      } else {
        bytes.add(source[at]);
      }
    }
    return utf8.decode(bytes, allowMalformed: true);
  }
}

final RegExp _octal = RegExp(r'\\[0-3][0-7]{2}');

/// Reads one process per line: its pid, then its command line. Null when a
/// line is not what ps writes; see [parseLsofOutput].
List<ProcessLine>? parsePsOutput(String output) {
  final processes = <ProcessLine>[];
  for (final line in output.split('\n')) {
    if (line.trim().isEmpty) continue;
    final match = _psLine.firstMatch(line);
    if (match == null) return null;
    processes.add(
      ProcessLine(pid: int.parse(match.group(1)!), line: match.group(2) ?? ''),
    );
  }
  return processes;
}

/// The pid, and after it the command line: all of it, whatever it holds. ps
/// writes a line separator and a paragraph separator (U+2028 and U+2029) as
/// they are, and to a dot each of them ends a line. Without `dotAll` one
/// program with such a character on its command line, or in its environment
/// where that is asked for, made the whole list unreadable, and nothing could
/// be cleared until it ended. A line of ps ends at `\n` only, which ps writes
/// inside a command line as `\012`.
final RegExp _psLine = RegExp(r'^\s*(\d+)(?:\s+(.*))?$', dotAll: true);

/// The programs started from [root]: those whose command line names a path
/// in it. Open files alone miss them, because node and python read a script
/// and close it again.
///
/// A command line is whatever somebody typed. One that names the folder in
/// another way, through a link or from where the program stands, is not
/// found here; what a program has open says more.
Set<int> pidsStartedFrom(Iterable<ProcessLine> processes, String root) {
  // The path itself or something below it, not a sibling that merely begins
  // the same. In any case of its letters, as the disk of a Mac takes it.
  final named = RegExp(
    '${RegExp.escape(psSpelling(root))}(?![^/\\s:"\'=,;])',
    caseSensitive: false,
  );
  bool isNamedBy(ProcessLine process) {
    if (named.hasMatch(process.line)) return true;
    final plain = process.unescaped;
    return plain != null && named.hasMatch(plain);
  }

  return {
    for (final process in processes)
      if (isNamedBy(process)) process.pid,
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

/// The programs holding something open under [root], or holding one of the
/// files [identities] open under whatever name.
///
/// By name a file lies under [root] when its path begins with it, which
/// needs [root] spelled as the kernel spells it. By device and inode a file
/// is known again however its name was printed, and whatever the folder is
/// called by now.
Set<int> pidsUsing(
  Iterable<OpenFile> open,
  String root, {
  Set<FileIdentity> identities = const {},
}) {
  final spelled = lsofSpelling(root);
  bool isHeld(OpenFile file) {
    if (isWithin(spelled, file.path)) return true;
    final identity = file.identity;
    return identity != null && identities.contains(identity);
  }

  return {
    for (final file in open)
      if (isHeld(file)) file.pid,
  };
}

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

  /// Something that is no cache lies in the folder, or nobody can tell for
  /// certain that it does not; see [VolumeEntry.dataInside]. Nothing was
  /// touched.
  holdsData,

  /// Docker stopped answering or failed while it was deleting; what became
  /// of it is unknown.
  dockerFailed,

  /// Nobody could tell which version of the program is the one in use, so
  /// none of them was touched.
  currentUnknown,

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

  /// The lock file of a Unity project is there, and nothing shows that a
  /// crash left it behind: no program was seen that holds it, but it was
  /// written a moment ago or is not a plain file of the user.
  unityLocked,
}
