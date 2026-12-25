import 'dart:io';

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
VolumeService newService() => VolumeService.forTesting(
  home: home,
  folder: Directory('${top.path}/store'),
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

Future<ClearRun> clear(String id) async {
  final run = newService().startClear(id);
  final until = DateTime.now().add(const Duration(seconds: 60));
  while (!run.isFinished) {
    expect(DateTime.now().isBefore(until), isTrue, reason: '$id never ended');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  return run;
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
      // Not the folder but some folders or files in it: see the tests below.
      if (entry.nested != null || entry.versions != null) continue;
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
    final cache = '$home/Library/Caches/go-build';
    setTraps(cache);
    put('$cache/locked/file', 'x');
    shell("chflags uchg '$cache/locked/file'");
    final before = snapshot([cache]);
    final run = await clear('go-build');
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
