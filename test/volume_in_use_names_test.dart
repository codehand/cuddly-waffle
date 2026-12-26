import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/tool_output.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'volume_photo_analysis_test.dart' show later;
import 'volume_service_test.dart'
    show fileOf, finished, idle, serviceOf, tempHome;
import 'volume_unity_test.dart' show lockIn, projectIn, projectOf, searching;

/// Whether a program that uses a folder is seen when the name of the folder
/// is not plain ASCII, with the real lsof and ps.
///
/// An app that macOS starts has no LANG and no LC_ variable. lsof and ps then
/// write "Dự" as `D\xe1\xbb\xb1` and `DM-aM-;M-1`, and a comparison of names
/// finds nobody: the app would clear the Library of a project that Unity has
/// open. Where these tests run a locale is set, which hides that, so every
/// test here first takes it out of the environment the tools are started
/// from. See docs/decisions/volume-tab.md.

/// "Dự án" with each accented letter as one character, and with the accents
/// as characters of their own. A disk keeps the form a name was given in.
const String composed = 'D\u1EF1 \u00E1n';
const String decomposed = 'Du\u031B\u0323 a\u0301n';

/// The environment of an app that macOS started: nothing in it says a
/// language.
Map<String, String> withoutLocale() => {
  for (final MapEntry(:key, :value) in Platform.environment.entries)
    if (key != 'LANG' && !key.startsWith('LC_')) key: value,
};

void asStartedByMacOS() {
  environmentOfApp = withoutLocale;
  addTearDown(() => environmentOfApp = () => Platform.environment);
}

/// A program that runs until the test ends. It says "ready" once it has
/// done what [script] does first.
Future<Process> program(
  String script, {
  List<String> arguments = const [],
  String directory = '/',
  Map<String, String> environment = const {},
}) async {
  final process = await Process.start(
    '/usr/bin/perl',
    ['-e', '$script syswrite(STDOUT, "ready\\n"); sleep 300', ...arguments],
    workingDirectory: directory,
    environment: environment,
  );
  addTearDown(process.kill);
  unawaited(process.stderr.drain<void>());
  final said = await process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .first
      .timeout(const Duration(seconds: 20));
  expect(said, 'ready');
  return process;
}

/// Holds [file] open and does nothing else with it: it stands elsewhere, and
/// its command line does not name the file.
Future<Process> holding(String file) => program(
  r'open(F, "<", $ENV{HELD}) or die "cannot open";',
  environment: {'HELD': file},
);

/// Works in [folder], as Unity works in the folder of its project, with
/// nothing open in it and nothing on its command line.
Future<Process> standingIn(String folder) => program('', directory: folder);

/// Was started with [path] on its command line, as Unity in batch mode is,
/// and has nothing of it open.
Future<Process> startedWith(String path) =>
    program('', arguments: ['--', '-batchmode', '-projectPath', path]);

Future<void> ended(Process process) async {
  process.kill();
  await process.exitCode;
}

/// Asks to clear the Library of the project at [relative] and says how that
/// ended.
Future<ClearRun> clearing(VolumeService service, String relative) async {
  await idle(service);
  return finished(service.startUnityClear(projectOf(service, relative)));
}

void expectInUse(ClearRun run, String library, String why) {
  expect(run.phase, ClearPhase.inUse, reason: '$why: ${run.trouble}');
  expect(run.usedBy, contains(contains('perl')), reason: why);
  expect(File('$library/ArtifactDB').existsSync(), isTrue, reason: why);
}

void main() {
  setUp(asStartedByMacOS);

  test('the premise: without a locale lsof and ps do not write the letters, '
      'and the tools of this test run without one', () async {
    expect(
      withoutLocale().keys.where((k) => k == 'LANG' || k.startsWith('LC_')),
      isEmpty,
    );
    final home = tempHome();
    final folder = Directory('${home.path}/$composed')..createSync();
    final process = await standingIn(folder.path);
    final lsof = await Process.run(
      '/usr/sbin/lsof',
      ['-n', '-P', '-F', 'pcfDin', '-p', '${process.pid}'],
      environment: withoutLocale(),
      includeParentEnvironment: false,
    );
    expect(lsof.stdout as String, contains(r'D\xe1\xbb\xb1 \xc3\xa1n'));
    expect(lsof.stdout as String, isNot(contains(composed)));
    final named = await startedWith(folder.path);
    final ps = await Process.run(
      '/bin/ps',
      ['-ww', '-o', 'pid=,command=', '-p', '${named.pid}'],
      environment: withoutLocale(),
      includeParentEnvironment: false,
      stdoutEncoding: null,
    );
    final line = utf8.decode(ps.stdout as List<int>, allowMalformed: true);
    expect(line, contains('-projectPath'));
    expect(line, isNot(contains(composed)));
    // And what the service reads, from the same bare environment, has the
    // name itself and which folder that is.
    final table = parseLsofOutput(
      (await outputOf('/usr/sbin/lsof', [
        '-n',
        '-P',
        '-F',
        'pcfDin',
        '-p',
        '${process.pid}',
      ]))!,
    )!;
    final cwd = table.firstWhere((file) => file.path == folder.path);
    expect(cwd.identity, lstatPath(folder.path)!.identity);
  });

  group('a program that uses a project is seen when the name has '
      'Vietnamese letters,', () {
    for (final (form, name) in [
      ('each as one character', composed),
      ('with accents as characters of their own', decomposed),
    ]) {
      test('$form: by the lock file it holds, the folder it works in, a '
          'file further down, and its command line', () async {
        final home = tempHome();
        final base = 'Projects/$name';
        final held = projectIn(home, '$base/lock-held');
        final stood = projectIn(home, '$base/stood-in');
        final deep = projectIn(home, '$base/file-open');
        final named = projectIn(home, '$base/on-command-line');
        final free = projectIn(home, '$base/nobody');
        await holding(lockIn(held).path);
        await standingIn(stood);
        await holding('$deep/Assets/Scenes/Main.unity');
        await startedWith(named);

        // An hour on: none of the lock files counts as written a moment
        // ago, so only the programs stand between the app and the Library.
        final service = await searching(
          home,
          ['Projects'],
          realTools: true,
          now: later,
        );
        // The disk keeps the form the name was given in.
        expect(projectOf(service, '$base/nobody').relative, contains(name));
        for (final (path, why) in [
          (held, 'holds the lock file'),
          (stood, 'works in the folder'),
          (deep, 'has a file further down open'),
          (named, 'was started with the folder'),
        ]) {
          final relative = path.substring(home.path.length + 1);
          expectInUse(await clearing(service, relative), '$path/Library', why);
        }
        // And a project that nobody uses is cleared: the app does not just
        // refuse whatever has such a name.
        final run = await clearing(service, '$base/nobody');
        expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
        expect(Directory('$free/Library').listSync(), isEmpty);
      });
    }
  });

  test('with a backslash in the name, which lsof writes twice', () async {
    final home = tempHome();
    const base = r'Projects/back\slash';
    final stood = projectIn(home, '$base/stood-in');
    final deep = projectIn(home, '$base/file-open');
    final named = projectIn(home, '$base/on-command-line');
    final free = projectIn(home, '$base/nobody');
    await standingIn(stood);
    await holding('$deep/Assets/Scenes/Main.unity');
    await startedWith(named);
    final service = await searching(
      home,
      ['Projects'],
      realTools: true,
      now: later,
    );
    for (final (path, why) in [
      (stood, 'works in the folder'),
      (deep, 'has a file further down open'),
      (named, 'was started with the folder'),
    ]) {
      final relative = path.substring(home.path.length + 1);
      expectInUse(await clearing(service, relative), '$path/Library', why);
    }
    final run = await clearing(service, '$base/nobody');
    expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
    expect(Directory('$free/Library').listSync(), isEmpty);
  });

  group('with a line separator and a paragraph separator, which ps and lsof '
      'write as they are,', () {
    // U+2028 and U+2029. To a dot in a regular expression each of them ends
    // a line. The list of programs was read with one, so a single command
    // line with such a character made the whole list unreadable, and nothing
    // at all could be cleared until that program ended.
    const marked = 'one\u2028two\u2029three';

    test('the premise: ps writes both as they are, and the list with them '
        'is read', () async {
      final named = await program('', arguments: ['--', marked]);
      final arguments = ['-ww', '-o', 'pid=,command=', '-p', '${named.pid}'];
      final ps = await Process.run(
        '/bin/ps',
        arguments,
        environment: toolEnvironment(withoutLocale()),
        includeParentEnvironment: false,
        stdoutEncoding: null,
      );
      final printed = utf8.decode(ps.stdout as List<int>, allowMalformed: true);
      expect(printed, contains(marked));
      expect('\n'.allMatches(printed), hasLength(1));
      // And what the service makes of it: one program, with all it was
      // started with.
      final read = parsePsOutput((await outputOf('/bin/ps', arguments))!);
      expect(read, hasLength(1));
      expect(read!.single.pid, named.pid);
      expect(read.single.line, endsWith(marked));
    });

    test('a program that has them on its command line is seen where it '
        'names the cache beside them, and keeps nobody from clearing what '
        'it does not use', () async {
      final home = tempHome();
      final cache = '${home.path}/Library/Caches/go-build';
      final cached = fileOf('$cache/ab/cd.bin');
      final service = serviceOf(home, realTools: true);

      // Right before the path and right after it, in one argument.
      final named = await program(
        '',
        arguments: ['--', 'note\u2028$cache\u2029more'],
      );
      final seen = await finished(service.startClear('go-build'));
      expect(seen.phase, ClearPhase.inUse, reason: '${seen.trouble}');
      expect(seen.usedBy, contains(contains('perl')));
      expect(cached.existsSync(), isTrue);
      await ended(named);

      // Somebody else's program, which says nothing about the cache.
      await program('', arguments: ['--', marked]);
      final run = await finished(service.startClear('go-build'));
      expect(
        run.phase,
        ClearPhase.done,
        reason: '${run.trouble} ${run.usedBy}',
      );
      expect(cached.existsSync(), isFalse);
    });

    test('a program that uses a project is seen when the name of its folder '
        'has both: by the lock file it holds, the folder it works in, a '
        'file further down, and its command line', () async {
      final home = tempHome();
      const base = 'Projects/$marked';
      final held = projectIn(home, '$base/lock-held');
      final stood = projectIn(home, '$base/stood-in');
      final deep = projectIn(home, '$base/file-open');
      final named = projectIn(home, '$base/on-command-line');
      final free = projectIn(home, '$base/nobody');
      await holding(lockIn(held).path);
      await standingIn(stood);
      await holding('$deep/Assets/Scenes/Main.unity');
      await startedWith(named);

      final service = await searching(
        home,
        ['Projects'],
        realTools: true,
        now: later,
      );
      for (final (path, why) in [
        (held, 'holds the lock file'),
        (stood, 'works in the folder'),
        (deep, 'has a file further down open'),
        (named, 'was started with the folder'),
      ]) {
        final relative = path.substring(home.path.length + 1);
        expectInUse(await clearing(service, relative), '$path/Library', why);
      }
      final run = await clearing(service, '$base/nobody');
      expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
      expect(Directory('$free/Library').listSync(), isEmpty);
    });

    test('a list of programs that cannot be understood still stops the '
        'clearing, whatever its other lines have', () async {
      final home = tempHome();
      final cached = fileOf('${home.path}/Library/Caches/go-build/ab/cd.bin');
      final service = serviceOf(
        home,
        processes: (_) async =>
            parsePsOutput('   41 editor $marked\nwhat is this\n'),
      );
      final run = await finished(service.startClear('go-build'));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.checkFailed);
      expect(cached.existsSync(), isTrue);
    });
  });

  test('when the chosen folder was renamed afterwards so that only upper '
      'and lower case differ', () async {
    final home = tempHome();
    final stood = projectIn(home, 'Projects/stood-in');
    final deep = projectIn(home, 'Projects/file-open');
    final held = projectIn(home, 'Projects/lock-held');
    lockIn(held);
    final service = await searching(
      home,
      ['Projects'],
      realTools: true,
      now: later,
    );
    Directory('${home.path}/Projects').renameSync('${home.path}/projects');
    if (!Directory('${home.path}/Projects').existsSync()) {
      markTestSkipped('this disk tells upper and lower case apart');
      return;
    }
    // The folder is still found under the name that was stored, but the
    // kernel, and so lsof, spells it as it is called now.
    expect(service.searchFolders, ['Projects']);
    expect(
      Directory('${home.path}/Projects').resolveSymbolicLinksSync(),
      '${home.path}/projects',
    );
    await standingIn(stood);
    await holding('$deep/Assets/Scenes/Main.unity');
    await holding('$held/Temp/UnityLockfile');
    for (final (path, why) in [
      (stood, 'works in the folder'),
      (deep, 'has a file further down open'),
      (held, 'holds the lock file'),
    ]) {
      final relative = path.substring(home.path.length + 1);
      expectInUse(await clearing(service, relative), '$path/Library', why);
    }
  });

  test('a lock file that is held under a second name, outside the project, '
      'is known by what it is', () async {
    final home = tempHome();
    final path = projectIn(home, 'Projects/$composed');
    final lock = lockIn(path);
    final second = '${home.path}/elsewhere/another-name';
    Directory('${home.path}/elsewhere').createSync();
    expect(Process.runSync('/bin/ln', [lock.path, second]).exitCode, 0);
    await holding(second);
    final service = await searching(
      home,
      ['Projects'],
      realTools: true,
      now: later,
    );
    expectInUse(
      await clearing(service, 'Projects/$composed'),
      '$path/Library',
      'holds the lock file under another name',
    );
  });

  test('the same holds for an older entry when the home folder has such '
      'letters', () async {
    final above = tempHome();
    final home = Directory('${above.path}/Nh\u00E0 c\u1EE7a $composed')
      ..createSync();
    final cache = '${home.path}/Library/Caches/go-build';
    final cached = fileOf('$cache/ab/cd.bin');
    final service = serviceOf(home, realTools: true);

    final holder = await holding(cached.path);
    final held = await finished(service.startClear('go-build'));
    expect(held.phase, ClearPhase.inUse);
    expect(held.usedBy, contains(contains('perl')));
    await ended(holder);

    final worker = await standingIn(cache);
    final stood = await finished(service.startClear('go-build'));
    expect(stood.phase, ClearPhase.inUse);
    await ended(worker);

    final named = await startedWith(cache);
    final started = await finished(service.startClear('go-build'));
    expect(started.phase, ClearPhase.inUse);
    expect(cached.existsSync(), isTrue);
    await ended(named);

    final run = await finished(service.startClear('go-build'));
    expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
    expect(cached.existsSync(), isFalse);
  });

  group('by what the file is, with a table that is made up:', () {
    test('a program that holds that very lock file, works in that very '
        'folder or holds something directly in Library or Temp is seen, '
        'whatever name was printed for it', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/$composed');
      final lock = lockIn(path);
      fileOf('$path/Temp/UnityTempFile-1a2b');
      // The name that came out is of no use at all.
      OpenFile unnamed(String file) {
        final facts = lstatPath(file)!;
        return OpenFile(
          pid: 41,
          command: 'Unity',
          path: r'/??/D\M-a??/somewhere',
          device: facts.identity.$1,
          inode: facts.identity.$2,
        );
      }

      for (final file in [
        lock.path,
        path,
        '$path/Library',
        '$path/Library/ArtifactDB',
        '$path/Temp',
        '$path/Temp/UnityTempFile-1a2b',
        '$path/Assets',
      ]) {
        final service = await searching(
          home,
          ['Projects'],
          now: later,
          lsof: () async => [unnamed(file)],
        );
        final run = await clearing(service, 'Projects/$composed');
        expect(run.phase, ClearPhase.inUse, reason: file);
        expect(run.usedBy, ['Unity'], reason: file);
        expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);
      }
    });

    test('further down a file is known by its name alone, and another file '
        'with the same inode on another device is not this one', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/$composed');
      final deep = lstatPath(
        '$path/Library/PackageCache/com.unity.render@1a2b/package.json',
      )!;
      final root = lstatPath(path)!;
      final service = await searching(
        home,
        ['Projects'],
        now: later,
        lsof: () async => [
          OpenFile(
            pid: 41,
            command: 'Unity',
            path: '/a name that is none',
            device: deep.identity.$1,
            inode: deep.identity.$2,
          ),
          OpenFile(
            pid: 42,
            command: 'other',
            path: '/elsewhere',
            device: root.identity.$1 + 1,
            inode: root.identity.$2,
          ),
        ],
      );
      final run = await clearing(service, 'Projects/$composed');
      expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
    });

    test('a table that cannot be understood stops the clearing, and so does '
        'a list of programs that cannot', () async {
      for (final failing in ['lsof', 'ps']) {
        final home = tempHome();
        final path = projectIn(home, 'Projects/$composed');
        final service = await searching(
          home,
          ['Projects'],
          now: later,
          lsof: failing == 'lsof'
              ? () async => parseLsofOutput('p41\ncUnity\nfcwd\nz?\nn/a\n')
              : null,
          processes: failing == 'ps'
              ? (_) async => parsePsOutput('  41 Unity\nwhat is this\n')
              : null,
        );
        final run = await clearing(service, 'Projects/$composed');
        expect(run.phase, ClearPhase.refused, reason: failing);
        expect(run.trouble, ClearTrouble.checkFailed, reason: failing);
        expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);
      }
    });
  });

  group('the databases of Library go first', () {
    test('in the order they are named, before everything else', () {
      final children = [
        for (final name in [
          'Artifacts',
          'SourceAssetDB-lock',
          'ArtifactDB',
          'PackageCache',
          'ArtifactDB-lock',
          'SourceAssetDB',
          'ArtifactDB.bak',
          'ScriptAssemblies',
        ])
          File('/project/Library/$name'),
      ];
      expect(
        [
          for (final child in firstThenRest(children, UnityLibraries.databases))
            child.path.split('/').last,
        ],
        [
          'ArtifactDB',
          'SourceAssetDB',
          'ArtifactDB-lock',
          'SourceAssetDB-lock',
          'Artifacts',
          'PackageCache',
          'ArtifactDB.bak',
          'ScriptAssemblies',
        ],
      );
      expect(firstThenRest(children, const []), same(children));
      expect(firstThenRest(const [], UnityLibraries.databases), isEmpty);
    });

    test('so a clearing that is stopped halfway leaves no database behind '
        'that points to files that are gone', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      final library = '$path/Library';
      for (final name in UnityLibraries.databases) {
        fileOf('$library/$name');
      }
      // Enough files that a stop arrives while some are left.
      for (var folder = 0; folder < 40; folder++) {
        Directory('$library/Artifacts/$folder').createSync(recursive: true);
        for (var file = 0; file < 250; file++) {
          File('$library/Artifacts/$folder/$file').createSync();
        }
      }
      final service = await searching(home, ['Projects'], now: later);
      final run = service.startUnityClear(
        projectOf(service, 'Projects/space-game'),
      );
      while (run.deletedFiles == 0 && !run.isFinished) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      run.requestStop();
      await finished(run);
      final left = Directory(library).listSync(recursive: true).length;
      // Whatever went, the databases were not among what stayed.
      expect(run.deletedFiles, greaterThan(0));
      for (final name in UnityLibraries.databases) {
        expect(File('$library/$name').existsSync(), isFalse, reason: name);
      }
      // Stopped or not: the test would be worth less if the stop came too
      // late, so it says which it was.
      printOnFailure('phase ${run.phase}, $left entries left');
      if (run.phase == ClearPhase.stopped) expect(left, greaterThan(0));
    });
  });
}
