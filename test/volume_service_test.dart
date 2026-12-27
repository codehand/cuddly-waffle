import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/gradle_daemons.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/docker_model.dart';
import 'package:cuddly_waffle/ui/gradle_model.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'support/fake_docker.dart';
import 'support/fake_gradle.dart';

/// A made-up home folder; everything in these tests lives and dies in here.
/// The clearing code itself is the real one — that is the point.
Directory tempHome() {
  final dir = Directory.systemTemp.createTempSync('volume_home_');
  final resolved = Directory(dir.resolveSymbolicLinksSync());
  addTearDown(() {
    // Tests leave read-only and uchg leftovers on purpose.
    Process.runSync('/usr/bin/chflags', ['-R', 'nouchg', resolved.path]);
    Process.runSync('/bin/chmod', ['-R', 'u+rwX', resolved.path]);
    resolved.deleteSync(recursive: true);
  });
  return resolved;
}

File fileOf(String path, {int size = 4096}) => File(path)
  ..createSync(recursive: true)
  ..writeAsBytesSync(List.filled(size, 7));

VolumeService serviceOf(
  Directory home, {
  Future<List<OpenFile>?> Function()? lsof,
  Future<List<ProcessLine>?> Function(bool withEnvironment)? processes,
  String? Function(int pid)? executable,
  bool realTools = false,
  Future<({int total, int free})?> Function()? df,
  DateTime Function()? now,
  Future<int?> Function(VolumeEntry entry)? sizer,
  String? dockerSocket,
  Duration dockerLimit = const Duration(seconds: 10),
  GradleDaemons? gradle,
  bool clearingEnabled = true,
  String? outside,
  int? macOS,
  Future<void> Function(List<String> arguments)? open,
  Future<String?> Function(String message, String button)? chooseFolder,
  // No test waits for a question of macOS unless it says so: a runner that
  // is busy for two seconds must not be taken for macOS asking.
  Duration askingAfter = const Duration(seconds: 30),
  void Function(String path)? beforeLook,
}) {
  final service = VolumeService.forTesting(
    home: home.path,
    // How long a first look may take before macOS counts as asking, and
    // what stands in for its question.
    askingAfter: askingAfter,
    beforeLook: beforeLook,
    // The folder that stands for `/`, for the places outside the home folder.
    outside: outside,
    macOS: macOS,
    // Never the real Finder, and never the real folder chooser.
    open: open ?? (_) async {},
    chooseFolder: chooseFolder,
    folder: Directory('${home.path}/.volume-store'),
    // The real lsof and ps, where a process of the test uses something.
    lsof: realTools ? null : (lsof ?? () async => const []),
    processes: realTools ? null : (processes ?? (_) async => const []),
    df: df ?? () async => (total: 1000, free: 500),
    executable: executable ?? executableOf,
    docker: dockerSocket == null ? () async => null : null,
    dockerSocket: dockerSocket,
    dockerLimit: dockerLimit,
    gradle: gradle,
    now: now,
    sizer: sizer,
    clearingEnabled: clearingEnabled,
  );
  addTearDown(service.closeTab);
  return service;
}

Future<ClearRun> finished(ClearRun run) async {
  final until = DateTime.now().add(const Duration(seconds: 30));
  while (!run.isFinished) {
    expect(DateTime.now().isBefore(until), isTrue, reason: 'never finished');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  return run;
}

Future<void> measured(VolumeService service) async {
  await service.openTab();
  await idle(service);
}

Future<void> idle(VolumeService service) async {
  final until = DateTime.now().add(const Duration(seconds: 60));
  while (service.measuring.isNotEmpty) {
    expect(DateTime.now().isBefore(until), isTrue, reason: 'still measuring');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Waits until the Docker of [service] has answered.
Future<void> answered(VolumeService service) async {
  await measured(service);
  final until = DateTime.now().add(const Duration(seconds: 10));
  while (service.docker == null) {
    expect(DateTime.now().isBefore(until), isTrue, reason: 'no answer');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  group('measuring', () {
    test('counts allocated blocks and every hard link once', () async {
      final home = tempHome();
      final root = '${home.path}/Library/Caches/goimports';
      fileOf('$root/one.bin', size: 8192);
      fileOf('$root/deep/two.bin', size: 4096);
      // A second name for the same file takes no second space.
      Process.runSync('/bin/ln', ['$root/one.bin', '$root/also-one.bin']);
      // A link away is a few bytes of link, never the target.
      fileOf('${home.path}/outside.bin', size: 1 << 20);
      Link('$root/away').createSync('${home.path}/outside.bin');

      final service = serviceOf(home);
      await measured(service);

      final expected =
          lstatPath(root)!.allocatedBytes +
          lstatPath('$root/deep')!.allocatedBytes +
          lstatPath('$root/one.bin')!.allocatedBytes +
          lstatPath('$root/deep/two.bin')!.allocatedBytes +
          lstatPath('$root/away')!.allocatedBytes;
      expect(service.measurement!.bytes['goimports'], expected);
      // What does not exist has no number at all.
      expect(service.measurement!.bytes.containsKey('gradle'), isFalse);
      expect(service.measurement!.at, isNotNull);
      expect(service.measurement!.diskTotal, 1000);
    });

    test('a folder reached through a link is not measured', () async {
      final home = tempHome();
      fileOf('${home.path}/elsewhere/big.bin', size: 1 << 20);
      Directory('${home.path}/Library/Caches').createSync(recursive: true);
      Link(
        '${home.path}/Library/Caches/goimports',
      ).createSync('${home.path}/elsewhere');

      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes.containsKey('goimports'), isFalse);
    });

    test(
      'the pattern finds updater leftovers next to the fixed ones',
      () async {
        final home = tempHome();
        fileOf('${home.path}/Library/Caches/com.foo.ShipIt/update.zip');
        fileOf('${home.path}/Library/Caches/orca-updater/pending.zip');
        fileOf('${home.path}/Library/Caches/innocent/bystander.bin');

        final service = serviceOf(home);
        await measured(service);
        final expected =
            lstatPath(
              '${home.path}/Library/Caches/com.foo.ShipIt',
            )!.allocatedBytes +
            lstatPath(
              '${home.path}/Library/Caches/com.foo.ShipIt/update.zip',
            )!.allocatedBytes +
            lstatPath(
              '${home.path}/Library/Caches/orca-updater',
            )!.allocatedBytes +
            lstatPath(
              '${home.path}/Library/Caches/orca-updater/pending.zip',
            )!.allocatedBytes;
        expect(service.measurement!.bytes['updaters'], expected);
      },
    );

    test(
      'a fresh stored measuring is shown, a stale one measured again',
      () async {
        final home = tempHome();
        var measures = 0;
        Future<int?> counting(VolumeEntry entry) async {
          measures++;
          return 60 * 1000 * 1000;
        }

        var now = DateTime(2026, 12, 23, 9, 0);
        final first = serviceOf(home, now: () => now, sizer: counting);
        await measured(first);
        expect(measures, greaterThan(0));
        expect(first.measurement!.at, now);
        final afterFirst = measures;

        // Half an hour later the stored answer is fresh enough.
        now = DateTime(2026, 12, 23, 9, 30);
        final second = serviceOf(home, now: () => now, sizer: counting);
        await measured(second);
        expect(second.measurement!.bytes['goimports'], 60 * 1000 * 1000);
        expect(measures, afterFirst, reason: 'nothing measured again');

        // Two hours later it is stale.
        now = DateTime(2026, 12, 23, 11, 0);
        final third = serviceOf(home, now: () => now, sizer: counting);
        await measured(third);
        expect(measures, greaterThan(afterFirst));

        // Đo lại never waits for staleness.
        final again = measures;
        third.remeasure();
        await measured(third);
        expect(measures, greaterThan(again));
      },
    );

    test('leaving the tab stops the round and keeps what was known', () async {
      final home = tempHome();
      final gate = Completer<int?>();
      final service = serviceOf(home, sizer: (_) => gate.future);
      unawaited(service.openTab());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(service.measuring, isNotEmpty);
      service.closeTab();
      expect(service.measuring, isEmpty);
      gate.complete(123);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        service.measurement!.bytes.containsKey('goimports'),
        isFalse,
        reason: 'an answer of a left tab is thrown away',
      );
    });
  });

  group('refusing to clear', () {
    test('an id nobody knows, a review entry, docker', () {
      final service = serviceOf(tempHome());
      expect(() => service.startClear('nope'), throwsArgumentError);
      expect(() => service.startClear('claude-vm'), throwsArgumentError);
      expect(() => service.startClear('docker'), throwsArgumentError);
    });

    test('a build that may only look', () {
      final home = tempHome();
      fileOf('${home.path}/Library/Caches/goimports/a.bin');
      final service = serviceOf(home, clearingEnabled: false);
      expect(() => service.startClear('goimports'), throwsStateError);
      expect(
        File('${home.path}/Library/Caches/goimports/a.bin').existsSync(),
        isTrue,
      );
    });

    test('two clearings at once', () async {
      final home = tempHome();
      fileOf('${home.path}/Library/Caches/goimports/a.bin');
      final gate = Completer<List<OpenFile>?>();
      final service = serviceOf(home, lsof: () => gate.future);
      final first = service.startClear('goimports');
      expect(() => service.startClear('goimports'), throwsStateError);
      gate.complete(const []);
      await finished(first);
      // Once it is done, the next one may start.
      expect(service.startClear('goimports'), isNotNull);
    });

    test('the folder itself is a link: nothing happens', () async {
      final home = tempHome();
      fileOf('${home.path}/real/keep.bin');
      Directory('${home.path}/Library/Caches').createSync(recursive: true);
      Link(
        '${home.path}/Library/Caches/goimports',
      ).createSync('${home.path}/real');

      final service = serviceOf(home);
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(File('${home.path}/real/keep.bin').existsSync(), isTrue);
      expect(
        Link('${home.path}/Library/Caches/goimports').existsSync(),
        isTrue,
        reason: 'not even the link is touched',
      );
    });

    test('a link on the way there: nothing happens', () async {
      final home = tempHome();
      fileOf('${home.path}/elsewhere/goimports/keep.bin');
      Directory('${home.path}/Library').createSync();
      Link('${home.path}/Library/Caches').createSync('${home.path}/elsewhere');

      final service = serviceOf(home);
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(
        File('${home.path}/elsewhere/goimports/keep.bin').existsSync(),
        isTrue,
      );
    });

    test('not knowing the running programs means nothing is cleared', () async {
      final home = tempHome();
      final kept = fileOf('${home.path}/Library/Caches/goimports/a.bin');
      final service = serviceOf(home, processes: (_) async => null);
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.checkFailed);
      expect(kept.existsSync(), isTrue);
    });

    test('lsof saying nothing means nothing is cleared', () async {
      final home = tempHome();
      fileOf('${home.path}/Library/Caches/goimports/a.bin');
      final service = serviceOf(home, lsof: () async => null);
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.checkFailed);
      expect(
        File('${home.path}/Library/Caches/goimports/a.bin').existsSync(),
        isTrue,
      );
    });
  });

  group('clearing', () {
    test('empties the folder, keeps the folder, frees what df says', () async {
      final home = tempHome();
      final root = '${home.path}/Library/Caches/goimports';
      fileOf('$root/a.bin');
      fileOf('$root/deep/b.bin');
      fileOf('$root/deep/deeper/c.bin');
      var free = 500;
      final service = serviceOf(
        home,
        df: () async => (total: 1000, free: free += 250),
      );
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.done);
      expect(Directory(root).existsSync(), isTrue);
      expect(Directory(root).listSync(), isEmpty);
      expect(run.deletedFiles, 5, reason: '3 files and 2 folders');
      expect(run.freedBytes, 250, reason: 'the growth of free space');
      expect(run.leftBehind, 0);
    });

    test('a link inside goes, what it points at survives', () async {
      final home = tempHome();
      final root = '${home.path}/Library/Caches/goimports';
      fileOf('$root/a.bin');
      fileOf('${home.path}/precious/data.bin');
      Link(
        '$root/sub/link-out',
      ).createSync('${home.path}/precious', recursive: true);
      Link('$root/file-link').createSync('${home.path}/precious/data.bin');

      final service = serviceOf(home);
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.done);
      expect(Directory(root).listSync(), isEmpty);
      expect(
        File('${home.path}/precious/data.bin').existsSync(),
        isTrue,
        reason: 'the target is not ours',
      );
    });

    test('read-only folders, as the Go module cache keeps them', () async {
      final home = tempHome();
      final root = '${home.path}/go/pkg/mod';
      fileOf('$root/example.com/pkg@v1/code.go');
      fileOf('$root/example.com/pkg@v1/sub/more.go');
      Process.runSync('/bin/chmod', ['-R', 'a-w', '$root/example.com']);

      final service = serviceOf(home);
      final run = await finished(service.startClear('go-mod'));
      expect(run.phase, ClearPhase.done);
      expect(run.leftBehind, 0);
      expect(Directory(root).listSync(), isEmpty);
    });

    test('a file that will not go is reported, the rest goes', () async {
      final home = tempHome();
      final root = '${home.path}/Library/Caches/goimports';
      fileOf('$root/stubborn/pinned.bin');
      fileOf('$root/plain.bin');
      Process.runSync('/usr/bin/chflags', [
        'uchg',
        '$root/stubborn/pinned.bin',
      ]);

      final service = serviceOf(home);
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.done);
      expect(File('$root/plain.bin').existsSync(), isFalse);
      expect(File('$root/stubborn/pinned.bin').existsSync(), isTrue);
      expect(run.leftBehind, 1);
      expect(run.leftReasons, contains('permission'));
    });

    test(
      'something in use is not cleared, and the dialog can say who',
      () async {
        final home = tempHome();
        final root = '${home.path}/.gradle/caches';
        final held = fileOf('$root/held.jar');
        final raf = held.openSync();
        addTearDown(raf.closeSync);

        // The real lsof, finding this very test holding the file open.
        final service = serviceOf(home, realTools: true);
        final run = await finished(service.startClear('gradle'));
        expect(run.phase, ClearPhase.inUse);
        expect(run.usedBy, isNotEmpty);
        expect(held.existsSync(), isTrue);
      },
    );

    test('npx keeps only the packages someone is running from', () async {
      final home = tempHome();
      final npx = '${home.path}/.npm/_npx';
      final used = fileOf('$npx/abc123/node_modules/server.js');
      fileOf('$npx/def456/node_modules/tool.js');
      fileOf('$npx/0a0a0a/package.json');
      final raf = used.openSync();
      addTearDown(raf.closeSync);

      final service = serviceOf(home, realTools: true);
      final run = await finished(service.startClear('npx'));
      expect(run.phase, ClearPhase.done);
      expect(run.skippedInUse, 1);
      expect(run.usedBy, isNotEmpty);
      expect(Directory('$npx/abc123').existsSync(), isTrue);
      expect(Directory('$npx/def456').existsSync(), isFalse);
      expect(Directory('$npx/0a0a0a').existsSync(), isFalse);
      expect(Directory(npx).existsSync(), isTrue);
    });

    test('npx keeps a package a process was started from, although it has '
        'none of its files open', () async {
      final home = tempHome();
      final npx = '${home.path}/.npm/_npx';
      final script = fileOf('$npx/abc123/node_modules/.bin/server');
      fileOf('$npx/bbb222/tool.js');
      fileOf('$npx/def456/tool.js');
      // As an MCP server runs: the script is only named, not held open.
      final byArgument = await Process.start('/usr/bin/perl', [
        '-e',
        'sleep 60',
        script.path,
      ]);
      // And as one that overwrote its command line: only PATH still tells.
      // With Dart, because macOS hides the environment of its own programs.
      final waiting = File('${home.path}/wait.dart')
        ..writeAsStringSync(
          'void main() => Future.delayed(const Duration(minutes: 1));',
        );
      final byPath = await Process.start(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/dart-sdk/bin/dart',
        [waiting.path],
        environment: {'PATH': '$npx/bbb222/node_modules/.bin:/usr/bin'},
      );
      addTearDown(byArgument.kill);
      addTearDown(byPath.kill);

      final service = serviceOf(home, realTools: true);
      final run = await finished(service.startClear('npx'));
      expect(run.phase, ClearPhase.done);
      expect(run.skippedInUse, 2);
      expect(run.usedBy, hasLength(2));
      expect(run.usedBy, contains(contains('perl')));
      expect(run.usedBy, contains(contains('dart')));
      expect(script.existsSync(), isTrue);
      expect(File('$npx/bbb222/tool.js').existsSync(), isTrue);
      expect(Directory('$npx/def456').existsSync(), isFalse);
    });

    test('a home reached through a link, or written in other letters, is '
        'still the same home', () async {
      final home = tempHome();
      final link = Link('${home.path}-link')..createSync(home.path);
      addTearDown(link.deleteSync);
      const packages = '.npm/_npx';
      for (final name in ['aaa', 'bbb', 'ccc']) {
        fileOf('${home.path}/$packages/$name/server.js');
      }
      // One names its script by the link, one in capitals.
      for (final path in [
        '${link.path}/$packages/aaa/server.js',
        '${home.path}/$packages/bbb/server.js'.toUpperCase(),
      ]) {
        final process = await Process.start('/usr/bin/perl', [
          '-e',
          'sleep 60',
          path,
        ]);
        addTearDown(process.kill);
      }
      final service = serviceOf(Directory(link.path), realTools: true);
      final run = await finished(service.startClear('npx'));
      expect(run.skippedInUse, 2);
      final left = Directory('${home.path}/$packages').listSync();
      expect(
        {for (final entry in left) entry.path.split('/').last},
        {'aaa', 'bbb'},
      );
    });

    test('a cache a process was started from is not cleared', () async {
      final home = tempHome();
      final tool = fileOf('${home.path}/.cache/uv/archive-v0/x/bin/tool');
      final process = await Process.start('/usr/bin/perl', [
        '-e',
        'sleep 60',
        tool.path,
      ]);
      addTearDown(process.kill);
      final service = serviceOf(home, realTools: true);
      final run = await finished(service.startClear('uv'));
      expect(run.phase, ClearPhase.inUse);
      expect(run.usedBy.single, contains('perl'));
      expect(tool.existsSync(), isTrue);
    });

    test('a service of macOS that looks at a file is no user of it', () async {
      const center =
          '/System/Library/CoreServices/NotificationCenter.app'
          '/Contents/MacOS/NotificationCenter';
      Future<(ClearRun, File)> clearing(
        String? Function(int) executable,
      ) async {
        final home = tempHome();
        final file = fileOf(
          '${home.path}/Library/Caches/ms-playwright/chromium-1260/x.strings',
        );
        final service = serviceOf(
          home,
          lsof: () async => [
            OpenFile(pid: 527, command: 'NotificationCenter', path: file.path),
          ],
          processes: (_) async => [ProcessLine(pid: 527, line: file.path)],
          executable: executable,
        );
        return (await finished(service.startClear('playwright')), file);
      }

      final (byMacOS, looked) = await clearing((_) => center);
      expect(byMacOS.phase, ClearPhase.done);
      expect(looked.existsSync(), isFalse);

      // The name alone proves nothing, and neither does knowing nothing.
      for (final executable in ['/Users/x/NotificationCenter', null]) {
        final (run, kept) = await clearing((_) => executable);
        expect(run.phase, ClearPhase.inUse, reason: '$executable');
        expect(run.usedBy, ['NotificationCenter']);
        expect(kept.existsSync(), isTrue);
      }
    });

    test(
      'a program that only calls itself a service of macOS counts',
      () async {
        final home = tempHome();
        final held = fileOf(
          '${home.path}/Library/Caches/ms-playwright/chromium-1260/x.bin',
        );
        const claimed = '/System/Library/CoreServices/NotificationCenter';
        final process = await Process.start('/bin/bash', [
          '-c',
          'exec -a $claimed /usr/bin/tail -f "\$0"',
          held.path,
        ]);
        addTearDown(process.kill);
        Future<String> nameInPs() async => (await Process.run('/bin/ps', [
          '-o',
          'comm=',
          '-p',
          '${process.pid}',
        ])).stdout.toString().trim();
        while (await nameInPs() != claimed) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(executableOf(process.pid), '/usr/bin/tail');

        final service = serviceOf(home, realTools: true);
        final run = await finished(service.startClear('playwright'));
        expect(run.phase, ClearPhase.inUse);
        expect(held.existsSync(), isTrue);
      },
    );

    test('a working directory inside counts as in use', () async {
      final home = tempHome();
      final kept = fileOf('${home.path}/.gradle/caches/work/a.jar');
      final process = await Process.start('/bin/sleep', [
        '60',
      ], workingDirectory: '${home.path}/.gradle/caches/work');
      addTearDown(process.kill);
      final service = serviceOf(home, realTools: true);
      final run = await finished(service.startClear('gradle'));
      expect(run.phase, ClearPhase.inUse);
      expect(run.usedBy, ['sleep']);
      expect(kept.existsSync(), isTrue);
    });

    test('updater leftovers: every folder is emptied and stays', () async {
      final home = tempHome();
      fileOf('${home.path}/Library/Caches/com.foo.ShipIt/update.zip');
      fileOf('${home.path}/Library/Caches/orca-updater/pending.zip');
      fileOf('${home.path}/Library/Caches/innocent/bystander.bin');

      final service = serviceOf(home);
      final run = await finished(service.startClear('updaters'));
      expect(run.phase, ClearPhase.done);
      for (final name in ['com.foo.ShipIt', 'orca-updater']) {
        final folder = Directory('${home.path}/Library/Caches/$name');
        expect(folder.existsSync(), isTrue);
        expect(folder.listSync(), isEmpty);
      }
      expect(
        File('${home.path}/Library/Caches/innocent/bystander.bin').existsSync(),
        isTrue,
      );
    });

    test('stopping half way keeps the rest', () async {
      final home = tempHome();
      final root = '${home.path}/Library/Caches/goimports';
      for (var folder = 0; folder < 40; folder++) {
        final dir = Directory('$root/$folder')..createSync(recursive: true);
        for (var i = 0; i < 200; i++) {
          File('${dir.path}/$i.o').writeAsBytesSync(const [1, 2, 3]);
        }
      }

      final service = serviceOf(home);
      final run = service.startClear('goimports');
      run.addListener(() {
        // The first progress report: stop right there.
        if (run.phase == ClearPhase.running && run.deletedFiles > 0) {
          run.requestStop();
        }
      });
      await finished(run);
      expect(run.phase, ClearPhase.stopped);
      expect(run.deletedFiles, greaterThan(0));
      expect(
        Directory(root).listSync(),
        isNotEmpty,
        reason: 'what was not reached stays',
      );
    });

    test('a folder that disappears between the check and the work', () async {
      final home = tempHome();
      final root = '${home.path}/Library/Caches/goimports';
      fileOf('$root/a.bin');
      final service = serviceOf(
        home,
        lsof: () async {
          Directory(root).deleteSync(recursive: true);
          return const [];
        },
      );
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.done);
      expect(run.leftBehind, 0);
      expect(run.deletedFiles, 0);
    });

    test('stopping while still checking deletes nothing', () async {
      final home = tempHome();
      fileOf('${home.path}/Library/Caches/goimports/a.bin');
      final gate = Completer<List<OpenFile>?>();
      final service = serviceOf(home, lsof: () => gate.future);
      final run = service.startClear('goimports');
      expect(run.phase, ClearPhase.checking);
      run.requestStop();
      gate.complete(const []);
      await finished(run);
      expect(run.phase, ClearPhase.stopped);
      expect(run.deletedFiles, 0);
      expect(
        File('${home.path}/Library/Caches/goimports/a.bin').existsSync(),
        isTrue,
      );
    });

    test('what was cleared is measured again', () async {
      final home = tempHome();
      final root = '${home.path}/Library/Caches/goimports';
      fileOf('$root/a.bin');
      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes['goimports'], greaterThan(0));
      final run = await finished(service.startClear('goimports'));
      expect(run.phase, ClearPhase.done);
      final until = DateTime.now().add(const Duration(seconds: 10));
      while (service.measuring.isNotEmpty) {
        expect(DateTime.now().isBefore(until), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(
        service.measurement!.bytes['goimports'],
        lstatPath(root)!.allocatedBytes,
        reason: 'only the empty folder is left',
      );
    });
  });

  group('docker pruning', () {
    /// Something without a name and something in the build cache.
    Future<FakeDocker> littered(Directory home) async =>
        await FakeDocker.start(home)
          ..images.add(FakeImage([], own: 700))
          ..buildCache = 300;

    test(
      'asks for exactly the two prunes and reports what Docker says',
      () async {
        final home = tempHome();
        final docker = await littered(home);
        final service = serviceOf(home, dockerSocket: docker.socket);
        await answered(service);
        expect(service.measurement!.docker!.prunable, 700 + 300);

        final run = await finished(service.startDockerPrune());
        expect(run.phase, ClearPhase.done);
        expect(run.freedBytes, 111 + 222, reason: 'the SpaceReclaimed sums');
        // Whatever else is ever asked for, such as volumes, containers or
        // all=true, fails here.
        expect(docker.changes, ['POST /images/prune', 'POST /build/prune']);
        expect(docker.requests.toSet(), {'GET /system/df', ...docker.changes});
      },
    );

    test('a build that may only look refuses, and asks for nothing', () async {
      final home = tempHome();
      final docker = await littered(home)
        ..images.add(FakeImage(['tool:1'], own: 60000000));
      final service = serviceOf(
        home,
        dockerSocket: docker.socket,
        clearingEnabled: false,
      );
      await answered(service);
      expect(service.startDockerPrune, throwsStateError);
      final image = service.docker!.images.single;
      expect(() => service.startImageDelete(image), throwsStateError);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(docker.requests.toSet(), {'GET /system/df'});
    });

    test('without an answer there is nothing to clear, whatever is '
        'stored', () async {
      final home = tempHome();
      final docker = await littered(home)
        ..images.add(FakeImage(['tool:1'], own: 60000000));
      final first = serviceOf(home, dockerSocket: docker.socket);
      await answered(first);
      final image = first.docker!.images.single;
      await docker.stop();

      final second = serviceOf(home, dockerSocket: docker.socket);
      await measured(second);
      final until = DateTime.now().add(const Duration(seconds: 10));
      while (second.measurement!.docker != null) {
        expect(DateTime.now().isBefore(until), isTrue, reason: 'still shown');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(second.docker, isNull);
      expect(second.startDockerPrune, throwsStateError);
      expect(() => second.startImageDelete(image), throwsStateError);
    });

    test('a Docker that hangs or fails ends in a plain error', () async {
      for (final hangs in [true, false]) {
        final home = tempHome();
        final docker = await littered(home);
        bool isPrune(String request) => request.startsWith('POST ');
        hangs
            ? docker.hangsOn = isPrune
            : docker.failsOn = (request) => isPrune(request) ? 500 : null;
        final service = serviceOf(
          home,
          dockerSocket: docker.socket,
          dockerLimit: const Duration(milliseconds: 200),
        );
        await answered(service);
        final run = await finished(service.startDockerPrune());
        expect(run.phase, ClearPhase.refused, reason: 'hangs: $hangs');
        expect(run.trouble, ClearTrouble.dockerFailed);
        expect(run.freedBytes, isNull);
      }
    });

    test('is one clearing like any other: never two at once', () async {
      final home = tempHome();
      fileOf('${home.path}/Library/Caches/goimports/a.bin');
      final docker = await littered(home)
        ..images.add(FakeImage(['tool:1'], own: 60000000))
        ..hangsOn = (request) => !request.startsWith('GET ');
      final service = serviceOf(
        home,
        dockerSocket: docker.socket,
        dockerLimit: const Duration(milliseconds: 300),
      );
      await answered(service);
      final image = service.docker!.images.single;
      for (final start in [
        service.startDockerPrune,
        () => service.startImageDelete(image),
      ]) {
        final run = start();
        expect(() => service.startClear('goimports'), throwsStateError);
        expect(service.startDockerPrune, throwsStateError);
        expect(() => service.startImageDelete(image), throwsStateError);
        await finished(run);
      }
      await finished(service.startClear('goimports'));
    });
  });

  group('deleting one image', () {
    const digest =
        'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

    /// A Docker with [images] and the service that has read it.
    Future<(FakeDocker, VolumeService)> having(List<FakeImage> images) async {
      final home = tempHome();
      final docker = await FakeDocker.start(home)
        ..images.addAll(images);
      final service = serviceOf(
        home,
        dockerSocket: docker.socket,
        dockerLimit: const Duration(milliseconds: 400),
      );
      await answered(service);
      return (docker, service);
    }

    /// Deletes the image whose first name begins with [name], and checks what
    /// must hold every time.
    Future<ClearRun> delete(
      FakeDocker docker,
      VolumeService service,
      String name,
    ) async {
      final image = service.docker!.images.singleWhere(
        (image) => image.names.first.startsWith(name),
      );
      final run = await finished(service.startImageDelete(image));
      expect(docker.requests.join('\n'), isNot(contains('force')));
      for (final change in docker.changes) {
        expect(change, startsWith('DELETE /images/'));
      }
      return run;
    }

    test('makes one request for one name, after looking at the names and '
        'the containers, and says what became free', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1'], own: 60000000, shared: 5000),
        FakeImage(['other:1'], own: 30000000),
      ]);
      docker.requests.clear();
      final run = await delete(docker, service, 'tool');
      expect(run.phase, ClearPhase.done);
      expect(run.freedBytes, 60000000);
      expect(docker.requests, [
        'GET /system/df',
        'GET /images/json',
        'GET /containers/json?all=1',
        'DELETE /images/tool:1',
        'GET /images/json',
        'GET /system/df',
      ]);
      // The row knows at once.
      expect([for (final i in service.docker!.images) i.title], ['other:1']);
      expect(service.measurement!.docker!.unusedImages, 30000000);
    });

    test('takes every name of the image, one request each', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1', 'tool:latest', 'copy/tool:1'], own: 60000000),
        FakeImage(['tool:2'], own: 50000000),
      ]);
      final image = service.docker!.images.first;
      final run = await finished(service.startImageDelete(image));
      expect(run.phase, ClearPhase.done);
      expect(docker.changes, [
        'DELETE /images/tool:1',
        'DELETE /images/tool:latest',
        'DELETE /images/copy%2Ftool:1',
      ]);
      expect(
        [for (final image in docker.images) image.names],
        [
          ['tool:2'],
        ],
      );
    });

    test('an image known only by its digest goes by it', () async {
      final (docker, service) = await having([
        FakeImage(['team/tool@$digest'], own: 60000000),
      ]);
      final run = await delete(docker, service, 'team/tool');
      expect(run.phase, ClearPhase.done);
      expect(docker.changes, ['DELETE /images/team%2Ftool@$digest']);
      expect(docker.images, isEmpty);
    });

    test('a digest that Docker takes along with the last tag is not asked '
        'for again', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1', 'tool@$digest'], own: 60000000),
      ]);
      final run = await delete(docker, service, 'tool');
      expect(run.phase, ClearPhase.done);
      expect(docker.changes, ['DELETE /images/tool:1']);
    });

    test('a name with a server, a port and folders stays one step of the '
        'path', () async {
      const name = 'localhost:5000/team/sub/tool:1.0-rc.1_x';
      final (docker, service) = await having([
        FakeImage([name], own: 60000000),
      ]);
      final run = await delete(docker, service, 'localhost:5000/team/sub/tool');
      expect(run.phase, ClearPhase.done);
      expect(docker.changes, [
        'DELETE /images/localhost:5000%2Fteam%2Fsub%2Ftool:1.0-rc.1_x',
      ]);
    });

    test('a container that appears before the deleting stops it', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1', 'tool:2'], own: 60000000),
      ]);
      docker.addContainer('web-1', imageId: docker.images.single.id);
      final run = await delete(docker, service, 'tool');
      expect(run.phase, ClearPhase.inUse);
      expect(run.usedBy, ['web-1']);
      expect(run.removedNames, isEmpty);
      expect(docker.changes, isEmpty);
      // The list was read again, so the image is not offered any more.
      while (service.docker!.images.isNotEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });

    test('a container that only mounts the image counts as well', () async {
      final (docker, service) = await having([
        FakeImage(['tool:latest'], own: 60000000),
      ]);
      docker.containers.add({
        'Id': 'abcdefabcdefabcdef',
        'Names': ['/reader'],
        'ImageID': 'sha256:other',
        'Mounts': [
          {'Type': 'image', 'Name': 'docker.io/library/tool', 'Source': '/x'},
        ],
      });
      final run = await delete(docker, service, 'tool');
      expect(run.usedBy, ['reader']);
      expect(docker.changes, isEmpty);
    });

    test('one that appears at the very last moment is refused by Docker '
        'itself, and named', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1'], own: 60000000),
      ]);
      docker.beforeAnswering = (request) {
        if (request.startsWith('DELETE')) {
          docker.addContainer('web-1', imageId: docker.images.single.id);
        }
      };
      final run = await delete(docker, service, 'tool');
      expect(run.phase, ClearPhase.inUse);
      expect(run.usedBy, ['web-1']);
      expect(run.removedNames, isEmpty);
      expect(docker.images.single.names, ['tool:1']);
    });

    test('one that appears between two names: the rest stays, and the run '
        'knows which name is gone', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1', 'tool:2', 'tool:3'], own: 60000000),
      ]);
      docker.beforeAnswering = (request) {
        if (request == 'DELETE /images/tool:1') {
          docker.addContainer('web-1', imageId: docker.images.single.id);
        }
      };
      final run = await delete(docker, service, 'tool');
      expect(run.phase, ClearPhase.inUse);
      expect(run.usedBy, ['web-1']);
      expect(run.removedNames, ['tool:1']);
      expect(docker.changes, ['DELETE /images/tool:1']);
      expect(docker.images.single.names, ['tool:2', 'tool:3']);
    });

    test('a refusal that no container explains is said as one', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1'], own: 60000000),
      ]);
      docker.failsOn = (request) => request.startsWith('DELETE') ? 409 : null;
      final run = await delete(docker, service, 'tool');
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.imageRefused);
      expect(docker.changes, hasLength(1), reason: 'never tried again');
    });

    test('an image that is not as the dialog showed it stays', () async {
      final changes = <String, void Function(FakeDocker docker)>{
        'one more name': (docker) => docker.images.first.names.add('new:1'),
        'one name less': (docker) => docker.images.first.names.removeLast(),
        'a name that moved to a newer image': (docker) {
          docker.images.first.names.remove('tool:1');
          docker.images.add(FakeImage(['tool:1'], own: 1, id: 'sha256:new'));
        },
        'gone': (docker) => docker.images.clear(),
      };
      for (final MapEntry(:key, :value) in changes.entries) {
        final (docker, service) = await having([
          FakeImage(['tool:1', 'tool:2'], own: 60000000),
        ]);
        value(docker);
        final run = await delete(docker, service, 'tool');
        expect(run.phase, ClearPhase.refused, reason: key);
        expect(run.trouble, ClearTrouble.imageChanged, reason: key);
        expect(docker.changes, isEmpty, reason: key);
      }
    });

    test('a name that comes back or a new one between two requests stops '
        'the rest', () async {
      for (final name in ['tool:1', 'new:1']) {
        final (docker, service) = await having([
          FakeImage(['tool:1', 'tool:2'], own: 60000000),
        ]);
        docker.beforeAnswering = (request) {
          if (request.startsWith('GET /images') && docker.changes.isNotEmpty) {
            docker.images.single.names.add(name);
          }
        };
        final run = await delete(docker, service, 'tool');
        expect(run.trouble, ClearTrouble.imageChanged);
        expect(run.removedNames, ['tool:1']);
        expect(docker.changes, hasLength(1));
      }
    });

    test('one that disappears at the last moment is no success', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1'], own: 60000000),
      ]);
      docker.failsOn = (request) => request.startsWith('DELETE') ? 404 : null;
      final run = await delete(docker, service, 'tool');
      expect(run.trouble, ClearTrouble.imageChanged);
    });

    test('a Docker that fails or hangs while deleting leaves it open what '
        'happened', () async {
      for (final hangs in [true, false]) {
        final (docker, service) = await having([
          FakeImage(['tool:1'], own: 60000000),
        ]);
        bool isDelete(String request) => request.startsWith('DELETE');
        hangs
            ? docker.hangsOn = isDelete
            : docker.failsOn = (request) => isDelete(request) ? 500 : null;
        final run = await delete(docker, service, 'tool');
        expect(run.phase, ClearPhase.refused, reason: 'hangs: $hangs');
        expect(run.trouble, ClearTrouble.dockerFailed);
        expect(run.freedBytes, isNull);
        expect(docker.changes, hasLength(1), reason: 'never tried again');
      }
    });

    test('a Docker that fails before the deleting has lost nothing', () async {
      for (final question in ['GET /images/json', 'GET /containers/json']) {
        final (docker, service) = await having([
          FakeImage(['tool:1'], own: 60000000),
        ]);
        docker.failsOn = (request) => request.startsWith(question) ? 500 : null;
        final run = await delete(docker, service, 'tool');
        expect(run.trouble, ClearTrouble.dockerSilent, reason: question);
        expect(docker.changes, isEmpty);
      }
    });

    test('called off while still looking, nothing is deleted', () async {
      final (docker, service) = await having([
        FakeImage(['tool:1'], own: 60000000),
      ]);
      final run = service.startImageDelete(service.docker!.images.single);
      run.requestStop();
      await finished(run);
      expect(run.phase, ClearPhase.stopped);
      expect(docker.changes, isEmpty);
    });

    test('no name of an image is ever stored', () async {
      final (docker, service) = await having([
        FakeImage(['secret-project/tool:1'], own: 60000000),
      ]);
      await delete(docker, service, 'secret-project/tool');
      final stored = File('${service.home}/.volume-store/volume.json');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(stored.readAsStringSync(), contains('docker'));
      expect(stored.readAsStringSync(), isNot(contains('secret')));
    });

    test('a name that could lead to another request is never sent', () async {
      final (docker, service) = await having([]);
      for (final name in [
        '../containers/web-1',
        'a/../../volumes/x',
        '',
        '/',
      ]) {
        final run = await finished(
          service.startImageDelete(
            DockerImage(id: 'sha256:1', names: [name], ownBytes: 1),
          ),
        );
        expect(run.trouble, ClearTrouble.imageChanged, reason: name);
        // Even when Docker itself called an image like that.
        docker.images.add(FakeImage([name], own: 1, id: 'sha256:1'));
        await finished(
          service.startImageDelete(
            DockerImage(id: 'sha256:1', names: [name], ownBytes: 1),
          ),
        );
        docker.images.clear();
      }
      expect(docker.changes, isEmpty);
    });
  });

  group('stopping Gradle for its cache', () {
    late Directory home;
    late FakeGradleMac mac;
    late File cached;

    setUp(() {
      home = tempHome();
      mac = FakeGradleMac(Directory('${home.path}/.gradle'));
      cached = fileOf('${home.path}/.gradle/caches/modules-2/a.jar');
    });

    /// Lets [pid] hold the cache for as long as it runs.
    void hold(int pid, {String command = 'java'}) =>
        mac.open.add(OpenFile(pid: pid, command: command, path: cached.path));

    VolumeService newService({bool clearingEnabled = true}) => serviceOf(
      home,
      gradle: mac.daemons,
      lsof: () async => [
        for (final file in mac.open)
          if (mac.processes!.containsKey(file.pid)) file,
      ],
      processes: (_) => mac.daemons.processes(),
      executable: (pid) => mac.processes![pid]?.executable,
      clearingEnabled: clearingEnabled,
    );

    test('is offered first, and done on request, clearing included', () async {
      mac
        ..addGradle(4711)
        ..addKotlin(4712);
      hold(4711);
      hold(4712);
      final service = newService();
      final offer = await finished(service.startClear('gradle'));
      expect(offer.phase, ClearPhase.inUse);
      expect(offer.canStopGradle, isTrue);
      expect(mac.terminated, isEmpty, reason: 'only offered');
      expect(cached.existsSync(), isTrue);

      final run = service.startClear('gradle', stopGradle: true);
      final phases = <ClearPhase>[];
      run.addListener(() {
        if (phases.lastOrNull != run.phase) phases.add(run.phase);
      });
      await finished(run);
      expect(phases, [
        ClearPhase.stoppingGradle,
        ClearPhase.checking,
        ClearPhase.running,
        ClearPhase.done,
      ]);
      expect(mac.terminated, [4711, 4712]);
      expect(run.skippedInUse, 0);
      expect(run.usedBy, isEmpty);
      expect(cached.existsSync(), isFalse);
      // Its log lies beside the cache and is not part of it.
      expect(mac.logOf(4711).existsSync(), isTrue);
    });

    test('is not needed when nothing holds the cache: a daemon with another '
        'one stays', () async {
      mac.addGradle(4711);
      final run = await finished(
        newService().startClear('gradle', stopGradle: true),
      );
      expect(run.phase, ClearPhase.done);
      expect(mac.terminated, isEmpty);
    });

    test('is not offered while it builds', () async {
      mac.addGradle(4711, log: markLine('busy'));
      hold(4711);
      final run = await finished(newService().startClear('gradle'));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.gradleBuilding);
      expect(run.canStopGradle, isFalse);
    });

    test('is checked again after the press: a build that began in between '
        'goes on', () async {
      mac.addGradle(4711);
      hold(4711);
      final service = newService();
      expect(
        (await finished(service.startClear('gradle'))).canStopGradle,
        isTrue,
      );
      mac.connect(5000, 4711);
      final run = await finished(
        service.startClear('gradle', stopGradle: true),
      );
      expect(run.trouble, ClearTrouble.gradleBuilding);
      expect(mac.terminated, isEmpty);
      expect(cached.existsSync(), isTrue);
    });

    test('is not enough when something else holds the cache too, and that '
        'is named', () async {
      mac
        ..addGradle(4711)
        ..processes![4713] = FakeProcess('/opt/jdk/bin/java -jar /p/x.jar')
        // It has Gradle's words in its command line, and still is an editor.
        ..processes![4714] = FakeProcess(
          '/x/editor ${GradleHelper.gradle.mainClass}',
          executable: '/x/editor',
        );
      hold(4711);
      hold(4713);
      hold(4714, command: 'editor');
      for (final stopGradle in [false, true]) {
        final run = await finished(
          newService().startClear('gradle', stopGradle: stopGradle),
        );
        expect(run.phase, ClearPhase.inUse);
        expect(run.canStopGradle, isFalse);
        expect(run.usedBy, ['editor', 'java', 'Gradle']);
      }
      expect(mac.terminated, isEmpty);
      expect(cached.existsSync(), isTrue);
    });

    test('one that does not end keeps its cache', () async {
      mac.addGradle(4711).obeys = false;
      hold(4711);
      final run = await finished(
        newService().startClear('gradle', stopGradle: true),
      );
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.gradleStays);
      expect(run.usedBy, ['Gradle']);
      expect(mac.terminated, [4711], reason: 'asked once, never forced');
      expect(cached.existsSync(), isTrue);
    });

    test('a daemon that appears after it is refused as usual, not stopped '
        'as well', () async {
      mac.addGradle(4711);
      hold(4711);
      final service = newService();
      final run = service.startClear('gradle', stopGradle: true);
      run.addListener(() {
        if (run.phase == ClearPhase.stoppingGradle) {
          mac.addGradle(4800, port: 8);
          hold(4800);
        }
      });
      await finished(run);
      expect(run.phase, ClearPhase.inUse);
      expect(run.canStopGradle, isTrue, reason: 'it is idle, so ask again');
      expect(mac.terminated, [4711]);
      expect(cached.existsSync(), isTrue);
    });

    test('called off before the signal, nothing is stopped', () async {
      mac.addGradle(4711);
      hold(4711);
      final run = newService().startClear('gradle', stopGradle: true)
        ..requestStop();
      await finished(run);
      expect(run.phase, ClearPhase.stopped);
      expect(mac.terminated, isEmpty);
      expect(cached.existsSync(), isTrue);
    });

    test('never happens on a build that may only look', () async {
      mac.addGradle(4711);
      hold(4711);
      final service = newService(clearingEnabled: false);
      for (final stopGradle in [false, true]) {
        expect(
          () => service.startClear('gradle', stopGradle: stopGradle),
          throwsStateError,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(mac.terminated, isEmpty);
    });

    test('is there for no other entry, whoever holds it', () async {
      mac.addGradle(4711);
      final kept = fileOf('${home.path}/.cache/uv/a.bin');
      mac.open.add(OpenFile(pid: 4711, command: 'java', path: kept.path));
      final service = newService();
      for (final entry in volumeCatalog) {
        if (entry.id == VolumeEntry.gradleId) continue;
        expect(
          () => service.startClear(entry.id, stopGradle: true),
          throwsArgumentError,
          reason: entry.id,
        );
      }
      final run = await finished(service.startClear('uv'));
      expect(run.phase, ClearPhase.inUse);
      expect(run.canStopGradle, isFalse);
      expect(run.usedBy, ['java']);
      expect(mac.terminated, isEmpty);
    });
  });

  group('measuring around a clearing', () {
    test('one that began before the clearing is done again after it', () async {
      final home = tempHome();
      fileOf('${home.path}/Library/Caches/goimports/a.bin');
      final before = Completer<int?>();
      var asked = 0;
      final service = serviceOf(
        home,
        sizer: (entry) async => entry.id != 'goimports'
            ? null
            : ++asked == 1
            ? await before.future
            : 0,
      );
      await service.openTab();
      await finished(service.startClear('goimports'));
      before.complete(60 * 1000 * 1000);
      await idle(service);
      expect(asked, 2);
      expect(service.measurement!.bytes['goimports'], 0);
    });

    test('a round that was cut short never counts as a whole one', () async {
      final home = tempHome();
      fileOf('${home.path}/Library/Caches/goimports/a.bin');
      final never = Completer<int?>();
      var isLeft = false;
      final service = serviceOf(
        home,
        sizer: (_) async => isLeft ? 1 : await never.future,
      );
      await service.openTab();
      service.closeTab();
      isLeft = true;
      await finished(service.startClear('goimports'));
      await idle(service);
      expect(service.measurement!.bytes['goimports'], 1);
      expect(service.measurement!.at, isNull);
    });
  });

  group('the stored measurement', () {
    test('deleting recorded data forgets it and clears no cache', () async {
      final home = tempHome();
      final root = '${home.path}/Library/Caches/goimports';
      fileOf('$root/a.bin');
      final service = serviceOf(home);
      await measured(service);
      final stored = File('${home.path}/.volume-store/volume.json');
      expect(stored.existsSync(), isTrue);

      await service.deleteRecorded();
      expect(stored.existsSync(), isFalse);
      expect(service.measurement, isNull);
      expect(
        File('$root/a.bin').existsSync(),
        isTrue,
        reason: 'deleting data never cleans a cache',
      );
    });

    test('a damaged file counts as never measured', () async {
      final home = tempHome();
      File('${home.path}/.volume-store/volume.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{broken');
      final service = serviceOf(home);
      await measured(service);
      // The round after the failed load wrote a sound file again.
      expect(service.measurement, isNotNull);
      expect(service.measurement!.at, isNotNull);
    });
  });

  group('under flutter test', () {
    test('the shared service has no home and never measures', () {
      expect(Platform.environment.containsKey('FLUTTER_TEST'), isTrue);
      expect(VolumeService.instance.available, isFalse);
      expect(VolumeService.instance.measurement, isNull);
    });
  });
}
