import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

/// Clears every entry in a made-up home full of traps, and compares
/// everything around the cache before and after, down to the checksums.
///
/// The home lies beside a folder that stands for the rest of the disk. Links
/// of every kind lead from the caches to both.
late Directory top;
String get home => '${top.path}/home';
String get outside => '${top.path}/outside';

void put(String path, String text) => File(path)
  ..createSync(recursive: true)
  ..writeAsStringSync(text);

void shell(String script) {
  final result = Process.runSync('/bin/bash', ['-c', script]);
  if (result.exitCode != 0) fail('Setting up: ${result.stderr}');
}

/// Everything under [top] except what lies inside [caches]: kind, mode, size,
/// link target and checksum, read by the tools of the system and not by the
/// code under test.
String snapshot(List<String> caches) {
  final prune = [for (final path in caches) "-path '$path/*' -prune -o"];
  final find = "find '${top.path}' ${prune.join(' ')}";
  final result = Process.runSync('/bin/bash', [
    '-c',
    "$find -print0 | sort -z | xargs -0 stat -f '%N|%HT|%Lp|%z|%Y'"
        " | grep -v '/store'; "
        "$find -type f -print0 | sort -z | xargs -0 shasum"
        " | grep -v '/store'",
  ]);
  // The size of a folder follows the number of its entries, so leave it out.
  return [
    for (final line in (result.stdout as String).split('\n'))
      line.contains('|Directory|')
          ? line.replaceFirst(RegExp(r'\|\d+\|$'), '|')
          : line,
  ].join('\n');
}

/// Fills [dir] with what a cache may hold at its worst.
void setTraps(String dir) {
  put('$dir/aa/1', 'cache');
  put('$dir/aa/bb/2', 'cache');

  // Links to what must survive, to nowhere, and in circles.
  Link('$dir/out-abs').createSync('$outside/precious');
  Link('$dir/aa/out-file').createSync('$outside/precious/a.txt');
  Link('$dir/broken').createSync('${top.path}/nowhere');
  Link('$dir/self').createSync('.');
  Link('$dir/home-link').createSync(home);
  Link('$dir/docs-link').createSync('$home/Documents');

  // Names that a shell would trip over, and very long ones.
  put('$dir/new\nline', 'x');
  put('$dir/-rf', 'x');
  put('$dir/ space ', 'x');
  put('$dir/*', 'x');
  put('$dir/\$(touch pwned)', 'x');
  put('$dir/e\u0301-nfd', 'x');
  put('$dir/${'n' * 250}', 'x');
  put('$dir/${List.filled(60, 'deep').join('/')}/end', 'x');

  // A second name of a file outside, a pipe, and what may not be read.
  shell("""
    cd '$dir' && ln '$outside/precious/b.txt' hard && mkfifo pipe
    mkdir -p ro/sub none && echo x > ro/sub/f && echo x > none/f
    chmod 0444 ro/sub/f; chmod 0555 ro/sub ro; chmod 0000 none
    ln -s ../../../../../../outside/precious rel-link
  """);
}

/// The real clearing with the real lsof. Its clock is an hour ahead: what
/// was written a moment ago stays in the cache of photo analysis and among
/// the versions of Claude Code, and everything here was.
///
/// Whether Chrome runs on the Mac that runs the tests must not decide them:
/// its programs have no known executable here.
///
/// The folder chooser answers with [choices], one after the other.
VolumeService newService({List<String> choices = const []}) {
  final answers = [...choices];
  return VolumeService.forTesting(
    home: home,
    folder: Directory('${top.path}/store'),
    chooseFolder: (_, _) async => answers.isEmpty ? null : answers.removeAt(0),
    docker: () async => null,
    processes: (_) async => const [ProcessLine(pid: 1, line: '/sbin/launchd')],
    executable: (pid) {
      final executable = executableOf(pid);
      return executable != null && executable.contains('/Google Chrome.app/')
          ? null
          : executable;
    },
    now: () => DateTime.now().add(const Duration(hours: 1)),
  );
}

Future<ClearRun> ended(ClearRun run) async {
  final until = DateTime.now().add(const Duration(seconds: 60));
  while (!run.isFinished) {
    expect(DateTime.now().isBefore(until), isTrue, reason: 'never ended');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  return run;
}

Future<ClearRun> clear(String id) => ended(newService().startClear(id));

/// A service whose owner chose [folders] with the folder chooser, and that
/// has looked for Unity projects in them.
Future<VolumeService> searching(List<String> folders) async {
  final service = newService(choices: folders);
  for (var left = folders.length; left > 0; left--) {
    await service.addSearchFolder(message: 'Choose', button: 'Choose');
  }
  while (service.measuring.isNotEmpty) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  return service;
}

/// What makes a folder a Unity project, and what somebody keeps in one.
void putProject(String path) {
  for (final inside in [
    'Assets/Scenes/Main.unity',
    'Assets/Scripts/Player.cs',
    'Packages/manifest.json',
    'ProjectSettings/ProjectVersion.txt',
    'ProjectSettings/ProjectSettings.asset',
    'UserSettings/EditorUserSettings.asset',
    'Build/game.app/Contents/MacOS/game',
    'Logs/Editor.log',
  ]) {
    put('$path/$inside', 'keep $inside');
  }
}

/// The deleting of a Unity project's Library on its own, as if everything
/// before it had let [project] through, with [chosen] as the chosen folders.
/// Answers with what it reports at the end.
Future<Map<dynamic, dynamic>> deleting(
  UnityProject project,
  List<String> chosen,
) async {
  final port = ReceivePort();
  final done = port.firstWhere(
    (message) => message is Map && message['done'] != null,
  );
  await clearUnityIsolate((
    port.sendPort,
    home,
    chosen,
    entryOf(VolumeEntry.unityId)!.projects!,
    project,
    unityLockAt('$home/${project.relative}'),
  ));
  final result = (await done as Map)['done'] as Map;
  port.close();
  return result;
}

void main() {
  setUp(() {
    final temp = Directory.systemTemp.createTempSync('volume_traps_');
    top = Directory(temp.resolveSymbolicLinksSync());
    put('$outside/precious/a.txt', 'do not lose me');
    put('$outside/precious/b.txt', 'nor me');
    put('$outside/precious/aa/1', 'nor me either');
    put('$home/Documents/work.txt', 'work');
    // Neighbours of the caches, some with nearly the same name.
    for (final path in [
      'Library/Caches/go-build-important/keep',
      'Library/Caches/go-buildX/keep',
      'Library/Caches/other.app/keep',
      'Library/Caches/not.ShipIt.bak/keep',
      'Library/Preferences/keep.plist',
      'Library/Developer/Xcode/Archives/keep',
      'Library/Developer/Xcode/UserData/keep',
      'go/src/work/main.go',
      'go/bin/tool',
      'go/pkg/keep',
      '.gradle/gradle.properties',
      '.gradle/init.d/keep.gradle',
      '.gradle/wrapper/keep',
      '.npm/_logs/keep',
      '.npmrc',
      '.cache/other/keep',
      '.cache/uv-not/keep',
      '.bun/install/global/keep',
      '.bun/bin/bun',
      // What matters of Chrome lies beside its cache, not in it.
      'Library/Application Support/Google/Chrome/Default/Bookmarks',
      'Library/Caches/Google/Chrome Beta/keep',
      'Library/Caches/Google/Chrome-headless/keep',
      'Library/Caches/Google/keep',
      'Library/Caches/camoufox-profiles/keep',
      // Beside the folder of Camoucat: the cache its launchers share, and
      // names that only begin like it.
      'Library/Caches/camoucore/geoip/keep',
      'Library/Caches/camoucat-profiles/keep',
      'Library/Caches/camoucats/keep',
      // In the folder of Camoucat, beside the builds that are cleared: a
      // session of its paid mode that exists nowhere else, and its settings.
      'Library/Caches/camoucat/pro/profiles/x/pending/y/cookies.sqlite',
      'Library/Caches/camoucat/config.json',
      'Library/Caches/camoucat/browsers-old/keep',
      // In the folder of Playwright, beside the browsers it downloaded: the
      // profiles of Playwright MCP and of playwright-cli, what Playwright
      // notes for itself, and a name nobody knows.
      'Library/Caches/ms-playwright/mcp-chrome-profile/Default/Cookies',
      'Library/Caches/ms-playwright/mcp-chrome-1234567/Default/Cookies',
      'Library/Caches/ms-playwright/daemon/0a1b2c3d/ud-default-chrome/Cookies',
      'Library/Caches/ms-playwright/.links/da39a3ee5e6b4b0d3255bfef95601890',
      'Library/Caches/ms-playwright/chromium-1260-backup/keep',
      'Library/Caches/ms-playwright/notes-2026/keep',
      'Library/Caches/ms-playwright-mcp/mcp-chrome-0a1b2c3/Default/Cookies',
      '.cache/puppeteer-extra/keep',
      '.local/bin/tool',
      '.local/share/claude/settings.json',
      '.local/share/other/versions/2.1.300',
      '.local/state/claude/locks/2.1.300.lock',
    ]) {
      put('$home/$path', 'keep $path');
    }
  });
  tearDown(() {
    Process.runSync('/usr/bin/chflags', ['-R', 'nouchg', top.path]);
    Process.runSync('/bin/chmod', ['-R', 'u+rwX', top.path]);
    top.deleteSync(recursive: true);
  });

  test('the snapshot notices one changed and one lost file', () {
    final before = snapshot(const []);
    expect('\n'.allMatches(before).length, greaterThan(30));
    put('$outside/precious/b.txt', 'nor m3');
    expect(snapshot(const []), isNot(before));
    put('$outside/precious/b.txt', 'nor me');
    expect(snapshot(const []), before);
    File('$home/.npmrc').deleteSync();
    expect(snapshot(const []), isNot(before));
  });

  group('the cache goes, nothing else changes:', () {
    for (final entry in volumeCatalog) {
      if (entry.group != VolumeGroup.clearNow) continue;
      // Not the folder but some folders or files in it, or folders that
      // their owner chose: see the tests below.
      if (entry.nested != null ||
          entry.downloads != null ||
          entry.versions != null ||
          entry.projects != null) {
        continue;
      }
      test(entry.id, () async {
        final caches = [
          for (final path in entry.paths) '$home/$path',
          if (entry.patternParent case final parent?)
            '$home/$parent/com.some.App${entry.patternSuffix}',
        ];
        for (final cache in caches) {
          Directory(cache).createSync(recursive: true);
          setTraps(entry.perChild ? '$cache/0123abcd' : cache);
        }
        final before = snapshot(caches);
        expect(before, contains('precious/a.txt'));

        final run = await clear(entry.id);
        expect(
          run.phase,
          ClearPhase.done,
          reason: '${run.trouble} ${run.usedBy}',
        );
        expect(run.leftBehind, 0, reason: '${run.leftReasons}');
        expect(snapshot(caches), before);
        for (final cache in caches) {
          expect(Directory(cache).existsSync(), isTrue);
          expect(
            Directory(cache).listSync(followLinks: false),
            isEmpty,
            reason: cache,
          );
        }
      });
    }
  });

  test('playwright: the downloads go with every trap in them, the profiles '
      'and everything else beside them do not change', () async {
    final folder = '$home/${entryOf('playwright')!.downloads!.parent}';
    // Before a browser is downloaded: afterwards the world must look like
    // this again, the profiles in the folder included.
    final before = snapshot(const []);
    expect(
      before,
      contains('ms-playwright/mcp-chrome-profile/Default/Cookies'),
    );
    expect(before, contains('ud-default-chrome/Cookies'));

    final downloads = [
      '$folder/chromium-1260',
      '$folder/chromium_headless_shell-1260',
      '$folder/webkit_mac14_arm64_special-2251',
    ];
    for (final download in downloads) {
      setTraps(download);
      put('$download/INSTALLATION_COMPLETE', '');
    }
    expect(snapshot(const []), isNot(before));

    final run = await clear('playwright');
    expect(run.phase, ClearPhase.done, reason: '${run.trouble} ${run.usedBy}');
    expect(run.leftBehind, 0, reason: '${run.leftReasons}');
    for (final download in downloads) {
      expect(Directory(download).existsSync(), isFalse, reason: download);
    }
    expect(snapshot(const []), before);
  });

  test('go-build: the folders of the build cache go with every trap in '
      'them, the inputs of fuzzing and everything else beside them do not '
      'change', () async {
    final folder = '$home/${entryOf('go-build')!.downloads!.parent}';
    // Beside the cache: what fuzzing found, what Go keeps for itself, and
    // names that are nearly those of a folder of the cache.
    for (final path in [
      'fuzz/example.com/parser/FuzzParse/0a1b2c3d4e5f6071',
      'fuzz/example.com/codec/FuzzDecode/1122334455667788',
      'README',
      'trim.txt',
      'testexpire.txt',
      'size.txt',
      'cache.log',
      'log.txt',
      '0/keep',
      '000/keep',
      'abc/keep',
      '0g/keep',
      'AB/keep',
      '7f.bak/keep',
      'c4',
    ]) {
      put('$folder/$path', 'keep $path');
    }
    Link('$folder/d9').createSync('$outside/precious');
    // Before anything is built: afterwards the world must look like this
    // again, with all of that in the folder.
    final before = snapshot(const []);
    expect(before, contains('go-build/fuzz/example.com/parser/FuzzParse'));
    expect(before, contains('go-build/d9'));

    final caches = ['$folder/00', '$folder/7f', '$folder/ff'];
    for (final cache in caches) {
      setTraps(cache);
    }
    expect(snapshot(const []), isNot(before));

    final run = await clear('go-build');
    expect(run.phase, ClearPhase.done, reason: '${run.trouble} ${run.usedBy}');
    expect(run.leftBehind, 0, reason: '${run.leftReasons}');
    for (final cache in caches) {
      expect(Directory(cache).existsSync(), isFalse, reason: cache);
    }
    expect(snapshot(const []), before);
  });

  test('photo analysis: the unfinished copy goes with every trap in it, the '
      'cache around it does not change', () async {
    final entry = entryOf('photo-analysis')!;
    final cache = '$home/${entry.nested!.root}';
    final folder = '$cache/24D70/${'0A1B' * 16}';
    final model = '2C3D' * 16;
    // A finished model and what lies beside it, and neighbours with nearly
    // the name of a copy, here and all the way up.
    for (final path in [
      '$folder/$model.bundle/H13G.bundle/main/model.bin',
      '$folder/model.milhash',
      '$folder/$model.tmp.bundle/keep',
      '$folder/$model.tmp.7.bundle.old/keep',
      '$folder/notes.tmp.7.bundle/keep',
      '$cache/24D70/$model.tmp.7.bundle/keep',
      '$cache/$model.tmp.7.bundle/keep',
      '$cache/../$model.tmp.7.bundle/keep',
      '$cache/../../keep.plist',
      '$home/Library/Containers/com.apple.mediaanalysisd/Data/Documents/keep',
      '$home/Library/Containers/com.apple.Photos/Data/Library/keep',
      '$home/Pictures/Photos Library.photoslibrary/database/Photos.sqlite',
    ]) {
      put(path, 'keep $path');
    }
    // Before the copy exists: afterwards the world must look like this again.
    final before = snapshot(const []);
    expect(before, contains('$model.bundle/H13G.bundle/main/model.bin'));

    final copy = '$folder/$model.tmp.7.bundle';
    setTraps(copy);
    expect(snapshot(const []), isNot(before));

    final run = await clear(entry.id);
    expect(run.phase, ClearPhase.done, reason: '${run.trouble} ${run.usedBy}');
    expect(run.leftBehind, 0, reason: '${run.leftReasons}');
    expect(run.skippedInUse, 0);
    expect(Directory(copy).existsSync(), isFalse);
    expect(snapshot(const []), before);
  });

  test('photo analysis: a link with the name of a copy stops the whole '
      'entry', () async {
    final entry = entryOf('photo-analysis')!;
    final folder = '$home/${entry.nested!.root}/24D70/${'0A1B' * 16}';
    setTraps('$folder/${'2C3D' * 16}.tmp.7.bundle');
    Link('$folder/${'4E5F' * 16}.tmp.8.bundle').createSync('$outside/precious');
    final before = snapshot(const []);
    final run = await clear(entry.id);
    expect(run.phase, ClearPhase.refused);
    expect(run.trouble, ClearTrouble.unsafePath);
    expect(snapshot(const []), before);
  });

  test('Claude Code: the old versions go, the folder around them does not '
      'change, whatever else lies in it', () async {
    final entry = entryOf('claude-code')!;
    final versions = entry.versions!;
    final folder = '$home/${versions.folder}';
    put('$folder/2.1.356', 'the current version');
    Link('$home/${versions.current}').createSync('$folder/2.1.356');
    // Everything a cache may hold at its worst, right among the versions,
    // and a version that has a second name outside.
    setTraps(folder);
    shell("ln '$outside/precious/a.txt' '$folder/2.1.352'");
    // Before the old versions exist: afterwards the world must look like
    // this again.
    final before = snapshot(const []);
    expect(before, contains('versions/2.1.356'));
    expect(before, contains('versions/2.1.352'));

    for (final old in ['2.1.353', '2.1.354', '2.0.9']) {
      put('$folder/$old', 'an old version');
    }
    expect(snapshot(const []), isNot(before));

    final run = await clear(entry.id);
    expect(run.phase, ClearPhase.done, reason: '${run.trouble} ${run.usedBy}');
    expect(run.deletedFiles, 3);
    expect(run.leftBehind, 0, reason: '${run.leftReasons}');
    expect(run.skippedInUse, 0);
    expect(snapshot(const []), before);
  });

  test('Claude Code: a link with the name of a version stops the whole '
      'entry', () async {
    final versions = entryOf('claude-code')!.versions!;
    final folder = '$home/${versions.folder}';
    put('$folder/2.1.356', 'the current version');
    put('$folder/2.1.353', 'an old version');
    Link('$home/${versions.current}').createSync('$folder/2.1.356');
    Link('$folder/2.1.300').createSync('$outside/precious/a.txt');
    final before = snapshot(const []);
    final run = await clear('claude-code');
    expect(run.phase, ClearPhase.refused);
    expect(run.trouble, ClearTrouble.unsafePath);
    expect(snapshot(const []), before);
  });

  test('Claude Code: without the link that says which version is in use, '
      'nothing changes', () async {
    final versions = entryOf('claude-code')!.versions!;
    final folder = '$home/${versions.folder}';
    for (final version in ['2.1.353', '2.1.354', '2.1.356']) {
      put('$folder/$version', 'a version');
    }
    // No link, then one to a version that is not there, then one that leads
    // out of the folder.
    for (final target in [null, '$folder/2.1.999', '$outside/precious/a.txt']) {
      final link = Link('$home/${versions.current}');
      if (FileSystemEntity.typeSync(link.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        link.deleteSync();
      }
      if (target != null) link.createSync(target, recursive: true);
      final before = snapshot(const []);
      final run = await clear('claude-code');
      expect(run.phase, ClearPhase.refused, reason: '$target');
      expect(run.trouble, ClearTrouble.currentUnknown, reason: '$target');
      expect(snapshot(const []), before, reason: '$target');
    }
  });

  test('Unity: what is inside Library goes with every trap in it, the '
      'project and everything around it do not change', () async {
    final project = '$home/Projects/space-game';
    putProject(project);
    // Neighbours with nearly the name, and folders called Library further
    // in, which belong to the project.
    for (final path in [
      'Library2/keep',
      'LibraryBackup/keep',
      'Library.meta',
      'Assets/Library/keep',
      'Assets/Plugins/Library/native.bundle',
      'Build/Library/keep',
      '.git/HEAD',
    ]) {
      put('$project/$path', 'keep $path');
    }
    // Beside it: another project, which nobody asked about, and a folder
    // that is only called Library.
    putProject('$home/Projects/racing');
    put('$home/Projects/racing/Library/ArtifactDB', 'of the other project');
    put('$home/Projects/Library/books.db', 'not of Unity');
    final library = '$project/Library';
    Directory(library).createSync();
    setTraps(library);
    final before = snapshot([library]);
    expect(before, contains('precious/a.txt'));
    expect(before, contains('racing/Library/ArtifactDB'));
    expect(before, contains('space-game/Assets/Library/keep'));

    final service = await searching(['$home/Projects']);
    expect(
      [for (final found in service.unityProjects!) found.relative]..sort(),
      ['Projects/racing', 'Projects/space-game'],
    );
    final run = await ended(
      service.startUnityClear(
        service.unityProjects!.singleWhere(
          (found) => found.relative == 'Projects/space-game',
        ),
      ),
    );
    expect(run.phase, ClearPhase.done, reason: '${run.trouble} ${run.usedBy}');
    expect(run.leftBehind, 0, reason: '${run.leftReasons}');
    expect(snapshot([library]), before);
    expect(Directory(library).existsSync(), isTrue);
    expect(Directory(library).listSync(followLinks: false), isEmpty);
  });

  test('Unity: a Library that is closed to the app is not opened to clear '
      'it', () async {
    final project = '$home/Projects/space-game';
    putProject(project);
    put('$project/Library/ArtifactDB', 'of Unity');
    final service = await searching(['$home/Projects']);
    final found = service.unityProjects!.single;
    expect(found.isUnreadable, isFalse);
    // Closed after the look, as macOS may close a folder at any time.
    shell("chmod 000 '$project/Library'");
    final before = snapshot(const []);
    final run = await ended(service.startUnityClear(found));
    expect(run.phase, ClearPhase.refused);
    expect(run.trouble, ClearTrouble.unreadable);
    // The deleting on its own leaves it closed as well.
    final result = await deleting(found, ['Projects']);
    expect(result['files'], 0);
    expect(result['left'], 1);
    expect(result['reasons'], ['permission']);
    expect(snapshot(const []), before);
    expect(lstatPath('$project/Library')!.mode & 0x1FF, 0);
  });

  test("Unity: a Library that is not Unity's is never cleared, above all "
      '~/Library itself', () async {
    // A home folder with everything a Unity project has, and beside it the
    // folder that holds the data of every program.
    for (final path in [
      'Assets/a.txt',
      'Packages/manifest.json',
      'ProjectSettings/ProjectVersion.txt',
      'Library/Application Support/Notes/notes.db',
      'Library/Mail/V10/keep',
    ]) {
      put('$home/$path', 'keep $path');
    }
    // Folders called Library that no Unity made: with nothing of a project
    // beside them, with half of one, and in the folder of the projects.
    put('$home/Projects/tool/Library/index.db', 'not of Unity');
    put('$home/Projects/half/Assets/a.txt', 'keep');
    put('$home/Projects/half/Packages/manifest.json', 'keep');
    put('$home/Projects/half/ProjectSettings/other.asset', 'keep');
    put('$home/Projects/half/Library/keep', 'not of Unity');
    put('$home/Projects/Library/books.db', 'not of Unity');
    put('$home/Music/Library/keep', 'not of Unity');
    // A project whose Library is a link to what must survive, and links to
    // the home folder and to its Library.
    putProject('$home/Projects/linked');
    Link('$home/Projects/linked/Library').createSync('$outside/precious');
    Link('$home/Projects/to-home').createSync(home);
    Link('$home/Projects/to-library').createSync('$home/Library');
    final before = snapshot(const []);
    expect(before, contains('Library/Application Support/Notes/notes.db'));

    // The home folder, its Library and what stands above or outside are
    // not taken, by whatever way the chooser got there.
    for (final chosen in [
      home,
      '$home/Library',
      '$home/Library/Application Support',
      '$home/Projects/to-home',
      '$home/Projects/to-library',
      top.path,
      outside,
      '/',
    ]) {
      final refusing = newService(choices: [chosen]);
      await refusing.addSearchFolder(message: 'Choose', button: 'Choose');
      expect(refusing.searchFolders, isEmpty, reason: chosen);
      expect(refusing.folderRefusal, isNotNull, reason: chosen);
    }

    // The folders that may be chosen hold no Unity project with a Library.
    final service = await searching(['$home/Projects', '$home/Music']);
    expect(service.searchFolders, ['Projects', 'Music']);
    expect(service.unityProjects, isEmpty);

    // Whatever is made up as a project, with the real numbers of the
    // folders it names: the service refuses it, and so does the deleting
    // when it is asked directly, with whatever is made up as chosen.
    final homeFacts = lstatPath(home)!;
    for (final (folder, relative) in [
      ('', ''),
      ('.', '.'),
      ('Library', 'Library'),
      ('Projects', ''),
      ('Projects', 'Projects/..'),
      ('Projects', 'Projects/to-home'),
      ('Projects', 'Projects/to-library'),
      ('Projects', 'Projects'),
      ('Projects', 'Projects/tool'),
      ('Projects', 'Projects/half'),
      ('Projects', 'Projects/linked'),
      ('Music', 'Music'),
    ]) {
      final root = relative.isEmpty ? home : '$home/$relative';
      final forged = UnityProject(
        folder: folder,
        relative: relative,
        device: homeFacts.device,
        inode: (statFollowing(root) ?? homeFacts).inode,
        libraryInode: (statFollowing('$root/Library') ?? homeFacts).inode,
        bytes: 1 << 30,
      );
      final run = await ended(service.startUnityClear(forged));
      expect(run.phase, ClearPhase.refused, reason: '$folder, $relative');
      expect(run.trouble, ClearTrouble.unsafePath);
      for (final chosen in [
        ['Projects', 'Music'],
        [folder],
        ['', '.', '..', 'Library', 'Projects', 'Music', relative],
      ]) {
        final result = await deleting(forged, chosen);
        expect(result['files'], 0, reason: '$folder, $relative, $chosen');
        expect(result['left'], 1, reason: '$folder, $relative, $chosen');
        expect(result['reasons'], ['unsafe']);
      }
    }
    expect(snapshot(const []), before);
  });

  test('places outside the home folder are never cleared, whatever lies in '
      'them', () async {
    put('${top.path}/slash/private/tmp/left-by-a-script/data', 'still needed');
    final models = entryOf(VolumeEntry.appleIntelligenceId)!.outside!.roots;
    for (final root in models) {
      put('${top.path}/slash$root/purpose_auto/model.bin', 'of macOS');
    }
    final before = snapshot(const []);
    for (final entry in volumeCatalog) {
      if (entry.outside == null) continue;
      final service = VolumeService.forTesting(
        home: home,
        outside: '${top.path}/slash',
        macOS: 15,
        folder: Directory('${top.path}/store'),
        docker: () async => null,
        open: (_) async {},
      );
      expect(
        () => service.startClear(entry.id),
        throwsArgumentError,
        reason: entry.id,
      );
      // Measuring and showing them changes nothing either.
      await service.openTab();
      while (service.measuring.isNotEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await service.revealInFinder(entry.id);
      service.closeTab();
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(snapshot(const []), before);
  });

  test('entries to look at, Docker and made-up ids are never cleared', () {
    for (final entry in volumeCatalog) {
      if (entry.group == VolumeGroup.clearNow) continue;
      for (final path in entry.paths) {
        put('$home/$path/data', 'data');
      }
      expect(
        () => newService().startClear(entry.id),
        throwsArgumentError,
        reason: entry.id,
      );
    }
    for (final id in [
      '',
      '/',
      '..',
      '~',
      'go-build/../..',
      'Documents',
      'GO-BUILD',
      'go-build ',
      // The projects of Unity are cleared one by one, never by this id.
      VolumeEntry.unityId,
    ]) {
      expect(
        () => newService().startClear(id),
        throwsArgumentError,
        reason: id,
      );
    }
  });

  test(
    'a link in the place of the cache, or above it, stops everything',
    () async {
      Future<void> expectRefusal() async {
        final before = snapshot(const []);
        final run = await clear('go-build');
        expect(run.phase, ClearPhase.refused);
        expect(run.trouble, ClearTrouble.unsafePath);
        expect(snapshot(const []), before);
      }

      final caches = '$home/Library/Caches';
      Link('$caches/go-build').createSync('$outside/precious');
      await expectRefusal();

      Link('$caches/go-build').deleteSync();
      Directory(caches).renameSync('$home/Library/RealCaches');
      put('$home/Library/RealCaches/go-build/f', 'x');
      Link(caches).createSync('RealCaches');
      await expectRefusal();
    },
  );

  test('one ShipIt folder that is a link stops the whole entry', () async {
    setTraps('$home/Library/Caches/com.good.App.ShipIt');
    Link(
      '$home/Library/Caches/com.bad.App.ShipIt',
    ).createSync('$outside/precious');
    final before = snapshot(const []);
    final run = await clear('updaters');
    expect(run.phase, ClearPhase.refused);
    expect(snapshot(const []), before);
  });

  test('an npx package that is a link is not followed', () async {
    final npx = '$home/.npm/_npx';
    setTraps('$npx/0123abcd');
    Link('$npx/feedbeef').createSync('$outside/precious');
    final before = snapshot([npx]);
    await clear('npx');
    expect(snapshot([npx]), before);
  });

  test('a locked file stays and is reported, the rest goes', () async {
    final cache = '$home/Library/Caches/goimports';
    setTraps(cache);
    put('$cache/locked/file', 'x');
    shell("chflags uchg '$cache/locked/file'");
    final before = snapshot([cache]);
    final run = await clear('goimports');
    expect(run.leftBehind, 1);
    expect(snapshot([cache]), before);
    expect(
      [for (final left in Directory(cache).listSync()) left.path],
      ['$cache/locked'],
    );
  });

  test('an empty and a missing cache are fine', () async {
    expect((await clear('gradle')).phase, ClearPhase.done);
    Directory('$home/.cache/uv').createSync(recursive: true);
    expect((await clear('uv')).phase, ClearPhase.done);
  });
}
