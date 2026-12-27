import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'volume_photo_analysis_test.dart' show later, writeAt;
import 'volume_service_test.dart'
    show fileOf, finished, idle, measured, serviceOf, tempHome;

/// The places that came with issue #4, each in a made-up home folder and a
/// made-up `/`: the old versions of Claude Code, which are single files; the
/// large folders of /private/tmp and the models of Apple Intelligence, which
/// lie outside the home folder and are only ever measured; the cache of
/// Chrome, which Chrome uses without keeping it open; and the browser of
/// Camoufox, which has a folder under its old name and one under its new
/// one, and in both the sessions that its paid mode keeps there, which are
/// no cache (issue #14). Nothing here touches the real ones.
const String claude = 'claude-code';
const String tmp = 'tmp';
const String models = VolumeEntry.appleIntelligenceId;

final VersionFiles versions = entryOf(claude)!.versions!;

String folderOf(Directory home) => '${home.path}/${versions.folder}';

/// One version of Claude Code: a single file, much smaller than a real one.
File versionIn(Directory home, String name, {int size = 8192}) =>
    fileOf('${folderOf(home)}/$name', size: size);

/// Points ~/.local/bin/claude at [target], as the installer does.
Link use(Directory home, String target) {
  final link = Link('${home.path}/${versions.current}');
  if (FileSystemEntity.typeSync(link.path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    link.deleteSync();
  }
  return link..createSync(target, recursive: true);
}

/// An installation as it stands on a Mac after some updates: three old
/// versions and the current one.
({File a, File b, File c, File current}) installIn(Directory home) {
  final files = (
    a: versionIn(home, '2.1.353'),
    b: versionIn(home, '2.1.354', size: 20480),
    c: versionIn(home, '2.1.355'),
    current: versionIn(home, '2.1.356'),
  );
  use(home, files.current.path);
  return files;
}

int allocatedOf(Iterable<File> files) =>
    files.fold(0, (sum, file) => sum + lstatPath(file.path)!.allocatedBytes);

/// The names in the folder of the versions, sorted.
List<String> namesIn(Directory home) => [
  for (final inside in Directory(folderOf(home)).listSync(followLinks: false))
    inside.path.substring(inside.path.lastIndexOf('/') + 1),
]..sort();

/// A file that really takes up [megabytes]: the tab counts allocated blocks,
/// so a sparse one would count as nothing.
File bigFile(String path, int megabytes) => File(path)
  ..createSync(recursive: true)
  ..writeAsBytesSync(Uint8List(megabytes * 1000 * 1000));

/// What a folder and everything in it take up, as the service counts it.
int allocatedIn(String folder) =>
    lstatPath(folder)!.allocatedBytes +
    [
      for (final inside in Directory(
        folder,
      ).listSync(recursive: true, followLinks: false))
        lstatPath(inside.path)!.allocatedBytes,
    ].fold(0, (sum, bytes) => sum + bytes);

void main() {
  group('old versions of Claude Code, measuring', () {
    test('counts the old versions and nothing else in their folder', () async {
      final home = tempHome();
      final files = installIn(home);
      final folder = folderOf(home);
      // A version with a second name, as the app bundle beside the versions
      // has one: deleting it here would free nothing.
      final linked = versionIn(home, '2.1.352', size: 1 << 20);
      final bundle = '${home.path}/.local/share/claude/ClaudeCode.app/Contents';
      Directory('$bundle/MacOS').createSync(recursive: true);
      Process.runSync('/bin/ln', [linked.path, '$bundle/MacOS/claude']);
      expect(lstatPath(linked.path)!.hardLinks, 2);
      // Names that only look alike, and a folder with the name of a version.
      for (final other in [
        'latest',
        '2.1',
        '2.1.300.tmp',
        'v2.1.300',
        '2.1.300-beta',
        '.2.1.300',
        '2.1.300 ',
        '2.1.100/inside.bin',
      ]) {
        fileOf('$folder/$other', size: 1 << 20);
      }

      final service = serviceOf(home);
      await measured(service);
      expect(
        service.measurement!.bytes[claude],
        allocatedOf([files.a, files.b, files.c]),
      );
      expect(service.measurement!.unreadable, isEmpty);
    });

    test('the link may lead there in any way, as long as it does', () async {
      final home = tempHome();
      final files = installIn(home);
      final expected = allocatedOf([files.a, files.b, files.c]);
      Future<int?> sizeWith(void Function() change) async {
        change();
        // Not what the service before this one stored a moment ago.
        final service = serviceOf(home)..remeasure();
        await idle(service);
        return service.measurement!.bytes[claude];
      }

      // As the installer writes it, with the whole path.
      expect(await sizeWith(() {}), expected);
      // Relative to the folder of the link.
      expect(
        await sizeWith(() => use(home, '../share/claude/versions/2.1.356')),
        expected,
      );
      // Through two more links.
      expect(
        await sizeWith(() {
          Link('${home.path}/.local/hop').createSync(files.current.path);
          Link('${home.path}/.local/bin/skip').createSync('../hop');
          use(home, 'skip');
        }),
        expected,
      );
      // To another version: that one is the current then.
      expect(
        await sizeWith(() => use(home, files.a.path)),
        allocatedOf([files.b, files.c, files.current]),
      );
    });

    test('without knowing which version is in use there is no size', () async {
      for (final (why, change) in <(String, void Function(Directory))>[
        (
          'no link at all',
          (home) => Link('${home.path}/${versions.current}').deleteSync(),
        ),
        ('a link to nowhere', (home) => use(home, '${folderOf(home)}/2.1.999')),
        (
          'a link to another installation',
          (home) => use(home, fileOf('${home.path}/opt/bin/claude').path),
        ),
        (
          'a file of its own instead of a link',
          (home) {
            Link('${home.path}/${versions.current}').deleteSync();
            fileOf('${home.path}/${versions.current}');
          },
        ),
        (
          'a link to a folder',
          (home) => use(home, Directory(folderOf(home)).path),
        ),
      ]) {
        final home = tempHome();
        installIn(home);
        change(home);
        final service = serviceOf(home);
        await measured(service);
        expect(
          service.measurement!.bytes.containsKey(claude),
          isFalse,
          reason: why,
        );
        expect(service.measurement!.at, isNotNull, reason: why);
      }
    });

    test('no folder, only the current version, and a folder reached through '
        'a link have no size', () async {
      final without = tempHome();
      final onlyCurrent = tempHome();
      use(onlyCurrent, versionIn(onlyCurrent, '2.1.356').path);
      final linked = tempHome();
      installIn(linked);
      Directory(folderOf(linked)).renameSync('${linked.path}/moved');
      Link(folderOf(linked)).createSync('${linked.path}/moved');
      use(linked, '${linked.path}/moved/2.1.356');
      for (final home in [without, onlyCurrent, linked]) {
        final service = serviceOf(home);
        await measured(service);
        expect(service.measurement!.bytes.containsKey(claude), isFalse);
      }
    });
  });

  group('old versions of Claude Code, clearing', () {
    test('deletes the old versions; the current one, one with a second name '
        'and everything else stay', () async {
      final home = tempHome();
      final files = installIn(home);
      final linked = versionIn(home, '2.1.352');
      Process.runSync('/bin/ln', [linked.path, '${home.path}/second-name']);
      fileOf('${folderOf(home)}/latest');
      fileOf('${folderOf(home)}/2.1.300.tmp');
      fileOf('${folderOf(home)}/2.1.100/inside.bin');
      fileOf('${home.path}/.local/share/claude/keep.json');
      fileOf('${home.path}/.local/bin/other-tool');
      final expected = allocatedOf([files.a, files.b, files.c]);
      var free = 500;
      final service = serviceOf(
        home,
        now: later,
        df: () async => (total: 1000, free: free += 250),
      );

      final run = await finished(service.startClear(claude));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.deletedFiles, 3);
      expect(run.deletedBytes, expected);
      expect(run.freedBytes, 250);
      expect(run.leftBehind, 0);
      expect(run.skippedInUse, 0);
      expect(namesIn(home), [
        '2.1.100',
        '2.1.300.tmp',
        '2.1.352',
        '2.1.356',
        'latest',
      ]);
      expect(File('${folderOf(home)}/2.1.100/inside.bin').existsSync(), isTrue);
      expect(File('${home.path}/second-name').existsSync(), isTrue);
      expect(
        File('${home.path}/.local/share/claude/keep.json').existsSync(),
        isTrue,
      );
      expect(File('${home.path}/.local/bin/other-tool').existsSync(), isTrue);
      // The command still starts what it started before.
      expect(
        File('${home.path}/${versions.current}').resolveSymbolicLinksSync(),
        files.current.path,
      );
      // And the row is measured again: nothing is left to clear.
      await measured(service);
      expect(service.measurement!.bytes.containsKey(claude), isFalse);
    });

    test('a version that a running program uses stays, however that shows; '
        'the others go', () async {
      final home = tempHome();
      final files = installIn(home);
      final unused = versionIn(home, '2.1.350');
      final service = serviceOf(
        home,
        now: later,
        // Started through the link, a program names only the link. What it
        // runs shows in its mapped files, and the kernel knows it.
        lsof: () async => [
          OpenFile(pid: 71, command: '2.1.353', path: files.a.path),
          const OpenFile(pid: 73, command: 'claude', path: '/dev/null'),
        ],
        processes: (_) async => [
          ProcessLine(pid: 71, line: '${home.path}/.local/bin/claude'),
          ProcessLine(pid: 72, line: '${files.b.path} --resume'),
          const ProcessLine(pid: 73, line: 'claude'),
          const ProcessLine(pid: 74, line: 'claude'),
        ],
        executable: (pid) => switch (pid) {
          73 => files.c.path,
          74 => files.current.path,
          _ => null,
        },
      );

      final run = await finished(service.startClear(claude));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.deletedFiles, 1);
      expect(run.skippedInUse, 3);
      expect(run.usedBy, ['2.1.353', 'claude', 'pid 72']);
      expect(unused.existsSync(), isFalse);
      expect(namesIn(home), ['2.1.353', '2.1.354', '2.1.355', '2.1.356']);
    });

    test(
      'a version whose name only begins like one that runs still goes',
      () async {
        final home = tempHome();
        installIn(home);
        final longer = versionIn(home, '2.1.3540');
        final service = serviceOf(
          home,
          now: later,
          lsof: () async => [
            OpenFile(pid: 71, command: 'claude', path: longer.path),
          ],
          processes: (_) async => [
            ProcessLine(pid: 72, line: '${longer.path} --resume'),
          ],
        );
        final run = await finished(service.startClear(claude));
        expect(run.phase, ClearPhase.done);
        expect(run.skippedInUse, 1);
        expect(namesIn(home), ['2.1.3540', '2.1.356']);
      },
    );

    test('the real lsof and ps find a program that has a version open or '
        'was started with it', () async {
      final home = tempHome();
      final files = installIn(home);
      final reader = await Process.start('/usr/bin/tail', ['-f', files.a.path]);
      addTearDown(reader.kill);
      final named = await Process.start('/usr/bin/perl', [
        '-e',
        'sleep 60',
        files.b.path,
      ]);
      addTearDown(named.kill);
      // Until lsof can see the file in the hands of tail.
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final service = serviceOf(home, realTools: true, now: later);
      final run = await finished(service.startClear(claude));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.skippedInUse, 2);
      expect(run.usedBy, containsAll(['tail', contains('perl')]));
      expect(namesIn(home), ['2.1.353', '2.1.354', '2.1.356']);
    });

    test('every old version in use: nothing is cleared', () async {
      final home = tempHome();
      final files = installIn(home);
      final service = serviceOf(
        home,
        now: later,
        lsof: () async => [
          for (final (index, file) in [files.a, files.b, files.c].indexed)
            OpenFile(pid: 70 + index, command: 'claude', path: file.path),
        ],
      );
      final run = await finished(service.startClear(claude));
      expect(run.phase, ClearPhase.inUse);
      expect(run.trouble, ClearTrouble.inUse);
      expect(run.usedBy, ['claude']);
      expect(namesIn(home), hasLength(4));
    });

    test('a version written a moment ago stays: an update writes it before '
        'it moves the link', () async {
      final home = tempHome();
      final files = installIn(home);
      writeAt(later(), files.c.path);
      final service = serviceOf(home, now: later);
      final run = await finished(service.startClear(claude));
      expect(run.phase, ClearPhase.done);
      expect(run.skippedInUse, 1);
      expect(run.usedBy, isEmpty);
      expect(namesIn(home), ['2.1.355', '2.1.356']);

      // With the clock of the test itself, all of them were just written.
      final fresh = tempHome();
      installIn(fresh);
      final all = await finished(serviceOf(fresh).startClear(claude));
      expect(all.phase, ClearPhase.inUse);
      expect(namesIn(fresh), hasLength(4));
    });

    test('not knowing which version is in use: nothing is cleared', () async {
      for (final (why, change) in <(String, void Function(Directory))>[
        (
          'no link at all',
          (home) => Link('${home.path}/${versions.current}').deleteSync(),
        ),
        ('a link to nowhere', (home) => use(home, '${folderOf(home)}/2.1.999')),
        (
          'a link to another installation',
          (home) => use(home, fileOf('${home.path}/opt/bin/claude').path),
        ),
        (
          'a link that may not be followed',
          (home) {
            // Through a folder that is closed to everybody.
            final closed = Directory('${home.path}/closed')..createSync();
            File(
              '${folderOf(home)}/2.1.356',
            ).renameSync('${closed.path}/2.1.356');
            use(home, '${closed.path}/2.1.356');
            Process.runSync('/bin/chmod', ['000', closed.path]);
          },
        ),
      ]) {
        final home = tempHome();
        installIn(home);
        change(home);
        final before = namesIn(home);
        final run = await finished(
          serviceOf(home, now: later).startClear(claude),
        );
        expect(run.phase, ClearPhase.refused, reason: why);
        expect(run.trouble, ClearTrouble.currentUnknown, reason: why);
        expect(namesIn(home), before, reason: why);
      }
    });

    test('the link moves on between the look and the deleting: the version '
        'it leads to now stays', () async {
      final home = tempHome();
      final files = installIn(home);
      final service = serviceOf(
        home,
        now: later,
        // After the versions were looked at, right before the deleting.
        lsof: () async {
          use(home, files.b.path);
          return const [];
        },
      );
      final run = await finished(service.startClear(claude));
      expect(run.phase, ClearPhase.done);
      expect(run.deletedFiles, 2);
      expect(run.leftBehind, 1);
      expect(run.leftReasons, {'unsafe'});
      // The one that was current at the first look was never asked about.
      expect(namesIn(home), ['2.1.354', '2.1.356']);
    });

    test('the link goes away between the look and the deleting: nothing is '
        'deleted', () async {
      final home = tempHome();
      installIn(home);
      final service = serviceOf(
        home,
        now: later,
        lsof: () async {
          Link('${home.path}/${versions.current}').deleteSync();
          return const [];
        },
      );
      final run = await finished(service.startClear(claude));
      expect(run.phase, ClearPhase.done);
      expect(run.deletedFiles, 0);
      expect(run.leftBehind, 3);
      expect(run.leftReasons, {'unsafe'});
      expect(namesIn(home), hasLength(4));
    });

    test(
      'a version that is no longer the file that was checked stays',
      () async {
        final home = tempHome();
        final files = installIn(home);
        final service = serviceOf(
          home,
          now: later,
          lsof: () async {
            // One gets a second name, one is written anew under its name, and
            // one is written to.
            Process.runSync('/bin/ln', [files.a.path, '${home.path}/second']);
            files.b.deleteSync();
            fileOf(files.b.path, size: 4096);
            writeAt(later(), files.c.path);
            return const [];
          },
        );
        final run = await finished(service.startClear(claude));
        expect(run.phase, ClearPhase.done);
        expect(run.deletedFiles, 0);
        expect(run.leftBehind, 3);
        expect(run.leftReasons, {'unsafe', 'busy'});
        expect(namesIn(home), hasLength(4));
      },
    );

    test('a link with the name of a version, or in the place of a folder on '
        'the way, stops everything', () async {
      Future<void> expectRefusal(Directory home, String why) async {
        final service = serviceOf(home, now: later);
        await measured(service);
        expect(
          service.measurement!.bytes.containsKey(claude),
          isFalse,
          reason: why,
        );
        final run = await finished(service.startClear(claude));
        expect(run.phase, ClearPhase.refused, reason: why);
        expect(run.trouble, ClearTrouble.unsafePath, reason: why);
      }

      final withLink = tempHome();
      installIn(withLink);
      final precious = fileOf('${withLink.path}/precious/work.bin');
      Link('${folderOf(withLink)}/2.1.300').createSync(precious.path);
      await expectRefusal(withLink, 'a link named like a version');
      expect(namesIn(withLink), hasLength(5));
      expect(precious.existsSync(), isTrue);

      final moved = tempHome();
      installIn(moved);
      Directory(folderOf(moved)).renameSync('${moved.path}/elsewhere');
      Link(folderOf(moved)).createSync('${moved.path}/elsewhere');
      use(moved, '${moved.path}/elsewhere/2.1.356');
      await expectRefusal(moved, 'the folder is a link');
      expect(Directory('${moved.path}/elsewhere').listSync(), hasLength(4));

      final above = tempHome();
      installIn(above);
      Directory('${above.path}/.local/share').renameSync('${above.path}/real');
      Link('${above.path}/.local/share').createSync('${above.path}/real');
      await expectRefusal(above, 'a link on the way');
      expect(
        Directory('${above.path}/real/claude/versions').listSync(),
        hasLength(4),
      );
    });

    test('a folder that may not be read has no size, says so, and nothing '
        'in it is cleared', () async {
      final home = tempHome();
      installIn(home);
      Process.runSync('/bin/chmod', ['000', folderOf(home)]);
      final service = serviceOf(home, now: later);
      await measured(service);
      // Not missing and not empty: there, and closed.
      expect(service.measurement!.bytes.containsKey(claude), isFalse);
      expect(service.measurement!.unreadable, {claude});
      expect(service.measurement!.shown(VolumeGroup.clearNow), [
        entryOf(claude),
      ]);
      expect(service.measurement!.clearableBytes, 0);
      final run = await finished(service.startClear(claude));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unreadable);
      Process.runSync('/bin/chmod', ['755', folderOf(home)]);
      expect(namesIn(home), hasLength(4));
      // Open again, it is measured as before.
      service.remeasure();
      await idle(service);
      expect(service.measurement!.unreadable, isEmpty);
      expect(service.measurement!.bytes[claude], greaterThan(0));
    });

    test('without knowing what runs nothing is cleared', () async {
      for (final service in [
        (Directory home) => serviceOf(home, now: later, lsof: () async => null),
        (Directory home) =>
            serviceOf(home, now: later, processes: (_) async => null),
      ]) {
        final home = tempHome();
        installIn(home);
        final run = await finished(service(home).startClear(claude));
        expect(run.phase, ClearPhase.refused);
        expect(run.trouble, ClearTrouble.checkFailed);
        expect(namesIn(home), hasLength(4));
      }
    });

    test('a build that may only look deletes no version', () {
      final home = tempHome();
      installIn(home);
      final service = serviceOf(home, now: later, clearingEnabled: false);
      expect(() => service.startClear(claude), throwsStateError);
      expect(namesIn(home), hasLength(4));
    });

    test('no folder and no old version are fine', () async {
      final without = tempHome();
      final onlyCurrent = tempHome();
      use(onlyCurrent, versionIn(onlyCurrent, '2.1.356').path);
      for (final home in [without, onlyCurrent]) {
        final run = await finished(
          serviceOf(home, now: later).startClear(claude),
        );
        expect(run.phase, ClearPhase.done);
        expect(run.deletedFiles, 0);
        expect(run.freedBytes, 0);
      }
      expect(namesIn(onlyCurrent), ['2.1.356']);
    });
  });

  group('large folders in /private/tmp', () {
    test('are the folders of the user in the place itself, by what they '
        'take up, links never followed', () {
      final top = tempHome();
      final place = '${top.path}/private/tmp';
      fileOf('$place/build-output/a.bin', size: 40960);
      fileOf('$place/build-output/deep/er/b.bin', size: 40960);
      fileOf('$place/.hidden-cache/c.bin', size: 65536);
      fileOf('$place/small/d.bin', size: 4096);
      // A file in the place itself is no folder, however large.
      fileOf('$place/download.zip', size: 1 << 20);
      // A link is a link, wherever it leads.
      fileOf('${top.path}/elsewhere/huge.bin', size: 1 << 20);
      Link('$place/linked').createSync('${top.path}/elsewhere');
      Link('$place/build-output/away').createSync('${top.path}/elsewhere');
      // A second name of the same file takes no second space.
      Process.runSync('/bin/ln', [
        '$place/build-output/a.bin',
        '$place/build-output/also-a.bin',
      ]);
      // What may not be listed counts as the folder alone.
      fileOf('$place/closed/e.bin', size: 1 << 20);
      Process.runSync('/bin/chmod', ['000', '$place/closed']);

      final found = findLargeFolders(place, 30000);
      expect(
        [for (final folder in found) folder.name],
        ['build-output', '.hidden-cache'],
      );
      expect(
        found.first.bytes,
        allocatedIn('$place/build-output') -
            lstatPath('$place/build-output/also-a.bin')!.allocatedBytes,
      );
      expect(found.last.bytes, allocatedIn('$place/.hidden-cache'));
      // Everything, from the first byte on, and in the order of the sizes.
      expect(
        [for (final folder in findLargeFolders(place, 0)) folder.name],
        ['build-output', '.hidden-cache', 'small', 'closed'],
      );
    });

    test('a place that is missing, a file or a link has none', () {
      final top = tempHome();
      fileOf('${top.path}/real/big/a.bin', size: 65536);
      Link('${top.path}/link').createSync('${top.path}/real');
      fileOf('${top.path}/file');
      expect(findLargeFolders('${top.path}/real', 0), hasLength(1));
      for (final place in ['missing', 'link', 'file', 'real/big/a.bin']) {
        expect(
          findLargeFolders('${top.path}/$place', 0),
          isEmpty,
          reason: place,
        );
      }
    });

    test('are measured, shown by name while the tab is open, and never '
        'stored by name', () async {
      final home = tempHome();
      final slash = tempHome();
      final place = '${slash.path}/private/tmp';
      bigFile('$place/render-cache/frames.bin', 64);
      bigFile('$place/unpacked-archive/data/part.bin', 52);
      fileOf('$place/small-thing/a.bin', size: 1 << 20);
      bigFile('$place/single-file.iso', 60);
      final opened = <List<String>>[];
      final service = serviceOf(
        home,
        outside: slash.path,
        open: (arguments) async => opened.add(arguments),
      );

      // Before anything was measured, the way leads to the place itself.
      await service.revealInFinder(tmp);
      expect(opened, [
        [place],
      ]);
      opened.clear();

      await measured(service);
      final folders = service.largeFolders[tmp]!;
      expect(
        [for (final folder in folders) folder.name],
        ['render-cache', 'unpacked-archive'],
      );
      expect(
        service.measurement!.bytes[tmp],
        allocatedIn('$place/render-cache') +
            allocatedIn('$place/unpacked-archive'),
      );
      // A row among those to look at first, and no part of what can be
      // cleared.
      final entry = entryOf(tmp)!;
      expect(service.measurement!.shown(VolumeGroup.reviewFirst), [entry]);
      expect(service.measurement!.shown(VolumeGroup.clearNow), isEmpty);
      expect(service.measurement!.clearableBytes, 0);

      // The stored measurement has the size and no name.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final stored = File(
        '${home.path}/.volume-store/volume.json',
      ).readAsStringSync();
      expect(stored, contains('"$tmp"'));
      expect(stored, isNot(contains('render-cache')));
      expect(stored, isNot(contains('unpacked-archive')));

      // The row leads to the largest folder, each line to its own.
      await service.revealInFinder(tmp);
      await service.revealLargeFolder(tmp, folders.last);
      expect(opened, [
        ['-R', '$place/render-cache'],
        ['-R', '$place/unpacked-archive'],
      ]);
      opened.clear();

      // No name comes from the interface: only what the service found
      // itself, and only while it still is a folder of the user.
      await service.revealLargeFolder(
        tmp,
        const LargeFolder(name: 'render-cache', bytes: 1),
      );
      await service.revealLargeFolder(
        tmp,
        const LargeFolder(name: '../../etc', bytes: 1),
      );
      await service.revealLargeFolder('go-build', folders.first);
      Directory('$place/unpacked-archive').renameSync('$place/moved');
      Link('$place/unpacked-archive').createSync('$place/moved');
      await service.revealLargeFolder(tmp, folders.last);
      expect(opened, isEmpty);

      // Nothing of all this was ever deleted, and nothing can be.
      expect(() => service.startClear(tmp), throwsArgumentError);
      expect(File('$place/render-cache/frames.bin').existsSync(), isTrue);
      expect(File('$place/moved/data/part.bin').existsSync(), isTrue);
      expect(File('$place/small-thing/a.bin').existsSync(), isTrue);
      expect(File('$place/single-file.iso').existsSync(), isTrue);
    });

    test('a fresh stored measurement has no names, so the folders are '
        'looked for again when the tab opens', () async {
      final home = tempHome();
      final slash = tempHome();
      final place = '${slash.path}/private/tmp';
      bigFile('$place/render-cache/frames.bin', 55);
      fileOf('${home.path}/Library/Caches/go-build/ab/a.bin');
      final now = DateTime(2026, 12, 23, 9, 0);
      final first = serviceOf(home, outside: slash.path, now: () => now);
      await measured(first);
      expect(first.largeFolders[tmp], hasLength(1));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      // Another folder arrives, and a cache grows; ten minutes later the
      // stored sizes still count as fresh.
      bigFile('$place/second/more.bin', 51);
      fileOf('${home.path}/Library/Caches/go-build/ab/b.bin', size: 1 << 20);
      final goBuild = first.measurement!.bytes['go-build'];
      final second = serviceOf(
        home,
        outside: slash.path,
        now: () => now.add(const Duration(minutes: 10)),
      );
      await measured(second);
      expect(
        [for (final folder in second.largeFolders[tmp]!) folder.name],
        ['render-cache', 'second'],
      );
      expect(
        second.measurement!.bytes[tmp],
        allocatedIn('$place/render-cache') + allocatedIn('$place/second'),
      );
      expect(second.measurement!.at, now, reason: 'no new round');
      expect(second.measurement!.bytes['go-build'], goBuild);
    });

    test('nothing large there, or no such place: no row, no names', () async {
      final slash = tempHome();
      fileOf('${slash.path}/private/tmp/small/a.bin', size: 1 << 20);
      for (final outside in [slash, tempHome()]) {
        final service = serviceOf(tempHome(), outside: outside.path);
        await measured(service);
        expect(service.measurement!.bytes.containsKey(tmp), isFalse);
        expect(service.largeFolders[tmp], isEmpty);
        expect(service.measurement!.at, isNotNull);
      }
    });

    test('a place that may not be listed has a row that says so, and a link '
        'or a file in its place has none', () async {
      final home = tempHome();
      final slash = tempHome();
      final place = '${slash.path}/private/tmp';
      fileOf('$place/small/a.bin', size: 1 << 20);
      final service = serviceOf(home, outside: slash.path);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(tmp), isFalse);
      expect(service.measurement!.unreadable, isEmpty);

      Process.runSync('/bin/chmod', ['000', place]);
      service.remeasure();
      await idle(service);
      expect(service.measurement!.unreadable, {tmp});
      expect(service.measurement!.bytes.containsKey(tmp), isFalse);
      expect(service.largeFolders[tmp], isEmpty);
      expect(service.measurement!.shown(VolumeGroup.reviewFirst), [
        entryOf(tmp),
      ]);
      Process.runSync('/bin/chmod', ['755', place]);

      // What is no folder cannot refuse to be one.
      for (final change in <void Function(String place)>[
        (place) => Link(place).createSync('${slash.path}/elsewhere'),
        (place) => fileOf(place),
      ]) {
        final other = tempHome();
        Directory('${other.path}/private').createSync();
        change('${other.path}/private/tmp');
        final none = serviceOf(tempHome(), outside: other.path);
        await measured(none);
        expect(none.measurement!.unreadable, isEmpty);
        expect(none.measurement!.bytes.containsKey(tmp), isFalse);
      }
    });

    test('without a folder that stands for / no place outside the home '
        'folder is looked at', () async {
      final service = serviceOf(tempHome(), macOS: 15);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(tmp), isFalse);
      expect(service.measurement!.bytes.containsKey(models), isFalse);
      expect(service.largeFolders, isEmpty);
      final opened = <List<String>>[];
      final silent = serviceOf(
        tempHome(),
        open: (arguments) async => opened.add(arguments),
      );
      await silent.revealInFinder(tmp);
      await silent.revealInFinder(models);
      expect(opened, isEmpty);
    });
  });

  group('the models of Apple Intelligence', () {
    List<String> foldersIn(Directory slash) => [
      for (final root in entryOf(models)!.outside!.roots) '${slash.path}$root',
    ];

    test('are measured where macOS keeps them, links never followed', () async {
      final home = tempHome();
      final slash = tempHome();
      final [generative, visual] = foldersIn(slash);
      fileOf('$generative/purpose_auto/1a2b.asset/AssetData/model.bin');
      fileOf('$generative/purpose_auto/catalog.xml', size: 512);
      fileOf('$visual/purpose_auto/3c4d.asset/AssetData/weights.bin');
      // Beside them, and behind a link: none of their business.
      fileOf(
        '${slash.path}/System/Library/AssetsV2/com_apple_MobileAsset_Other'
        '/big.bin',
        size: 1 << 20,
      );
      fileOf('${slash.path}/elsewhere/huge.bin', size: 1 << 20);
      Link('$visual/purpose_auto/away').createSync('${slash.path}/elsewhere');

      final service = serviceOf(home, outside: slash.path, macOS: 15);
      await measured(service);
      expect(
        service.measurement!.bytes[models],
        allocatedIn(generative) + allocatedIn(visual),
      );
      expect(service.measurement!.unreadable, isEmpty);
      // Too little to say anything about, and never something to clear.
      expect(service.measurement!.shown(VolumeGroup.advice), isEmpty);
      expect(service.measurement!.clearableBytes, 0);
      expect(() => service.startClear(models), throwsArgumentError);
      expect(
        File(
          '$generative/purpose_auto/1a2b.asset/AssetData/model.bin',
        ).existsSync(),
        isTrue,
      );
    });

    test('one folder alone counts, a link in its place does not', () async {
      final home = tempHome();
      final slash = tempHome();
      final [generative, visual] = foldersIn(slash);
      fileOf('$generative/purpose_auto/model.bin');
      fileOf('${slash.path}/elsewhere/huge.bin', size: 1 << 20);
      Link(visual).createSync('${slash.path}/elsewhere');
      final service = serviceOf(home, outside: slash.path, macOS: 26);
      await measured(service);
      expect(service.measurement!.bytes[models], allocatedIn(generative));

      // None at all: a Mac without Apple Intelligence. Not there is not the
      // same as not allowed: nothing is said then. Once without anything,
      // once with only the folder that the two would lie in.
      final bare = tempHome();
      final onlyParent = tempHome();
      Directory(
        '${onlyParent.path}/System/Library/AssetsV2/com_apple_MobileAsset_Other',
      ).createSync(recursive: true);
      for (final outside in [bare, onlyParent]) {
        final without = serviceOf(tempHome(), outside: outside.path, macOS: 26);
        await measured(without);
        expect(without.measurement!.bytes.containsKey(models), isFalse);
        expect(without.measurement!.unreadable, isEmpty);
        expect(without.measurement!.shown(VolumeGroup.advice), isEmpty);
        expect(without.measurement!.at, isNotNull);
      }
    });

    test('where macOS does not let the folders be listed their size is '
        'unknown, never zero, and still worth a word', () async {
      // Without Full Disk Access macOS says that these folders are there and
      // answers "Operation not permitted" to every look into them. A folder
      // without any permission is as close as a test gets: the two folders
      // themselves, only the folder inside each, only one of the two, and
      // one folder deep inside.
      for (final (why, closedOf)
          in <(String, List<String> Function(List<String> folders))>[
            ('both folders', (folders) => folders),
            (
              'the folder inside each',
              (folders) => [
                for (final folder in folders) '$folder/purpose_auto',
              ],
            ),
            ('one of the two', (folders) => [folders.last]),
            (
              'one folder deep inside',
              (folders) => ['${folders.first}/purpose_auto/1a2b.asset'],
            ),
          ]) {
        final home = tempHome();
        final slash = tempHome();
        final folders = foldersIn(slash);
        for (final folder in folders) {
          fileOf('$folder/purpose_auto/1a2b.asset/AssetData/model.bin');
        }
        final entry = entryOf(models)!;
        final service = serviceOf(home, outside: slash.path, macOS: 15);
        await measured(service);
        expect(service.measurement!.bytes[models], greaterThan(0), reason: why);
        expect(service.measurement!.unreadable, isEmpty, reason: why);

        final closed = closedOf(folders);
        for (final path in closed) {
          Process.runSync('/bin/chmod', ['000', path]);
        }
        service.remeasure();
        await idle(service);
        final measurement = service.measurement!;
        expect(measurement.unreadable, {models}, reason: why);
        expect(
          measurement.bytes.containsKey(models),
          isFalse,
          reason: '$why: a refusal is no size, least of all a size of zero',
        );
        // Shown although nobody knows how much it is, and nothing to clear.
        expect(measurement.shown(VolumeGroup.advice), [entry], reason: why);
        expect(measurement.sizeOf(entry), 0);
        expect(measurement.clearableBytes, 0);
        expect(() => service.startClear(models), throwsArgumentError);

        // Stored as what it is: among what could not be read, with no number.
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final stored =
            jsonDecode(
                  File(
                    '${home.path}/.volume-store/volume.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        expect(stored['unreadable'], [models], reason: why);
        expect(
          (stored['entries'] as Map<String, dynamic>).containsKey(models),
          isFalse,
          reason: why,
        );

        // Allowed, as an app with Full Disk Access is, the size is back.
        for (final path in closed) {
          Process.runSync('/bin/chmod', ['755', path]);
        }
        service.remeasure();
        await idle(service);
        expect(service.measurement!.unreadable, isEmpty, reason: why);
        expect(service.measurement!.bytes[models], greaterThan(0), reason: why);
        expect(
          File(
            '${folders.first}/purpose_auto/1a2b.asset/AssetData/model.bin',
          ).existsSync(),
          isTrue,
        );
      }
    });

    test('are not looked at where macOS has no switch for them, and a size '
        'or a refusal from before is forgotten', () async {
      // Once measured, once refused, as macOS 26 left it in the store.
      for (final isClosed in [false, true]) {
        final home = tempHome();
        final slash = tempHome();
        final folder = foldersIn(slash).first;
        fileOf('$folder/purpose_auto/model.bin');
        if (isClosed) Process.runSync('/bin/chmod', ['000', folder]);
        final now = DateTime(2026, 12, 23, 9, 0);
        final before = serviceOf(
          home,
          outside: slash.path,
          macOS: 26,
          now: () => now,
        );
        await measured(before);
        expect(before.measurement!.unreadable, isClosed ? {models} : isEmpty);
        expect(before.measurement!.bytes.containsKey(models), !isClosed);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final file = File('${home.path}/.volume-store/volume.json');
        final stored = file.readAsStringSync();
        expect(stored, contains('"$models"'));

        // macOS 27 took the switch away; before 15 there was none; and a
        // version nobody could read counts as without.
        for (final macOS in [27, 28, 14, null]) {
          // Shown from what is stored, then measured from the beginning.
          for (final age in [Duration.zero, const Duration(hours: 2)]) {
            file.writeAsStringSync(stored);
            final service = serviceOf(
              home,
              outside: slash.path,
              macOS: macOS,
              now: () => now.add(age),
            );
            await measured(service);
            final reason = 'macOS $macOS after $age, closed: $isClosed';
            final measurement = service.measurement!;
            expect(
              measurement.bytes.containsKey(models),
              isFalse,
              reason: reason,
            );
            expect(measurement.unreadable, isEmpty, reason: reason);
            expect(
              measurement.shown(VolumeGroup.advice),
              isEmpty,
              reason: reason,
            );
          }
        }
      }
    });

    // Issue #12. Where macOS does not let the app look into the folders,
    // the advice cannot go away by itself, so its owner can hide it.
    final day = DateTime(2026, 12, 27, 9, 0);

    /// A Mac as nearly every one is: the folders of the models are there,
    /// and macOS does not let the app look into them.
    (Directory, Directory) closedModels() {
      final home = tempHome();
      final slash = tempHome();
      for (final folder in foldersIn(slash)) {
        fileOf('$folder/purpose_auto/1a2b.asset/AssetData/model.bin');
        Process.runSync('/bin/chmod', ['000', folder]);
      }
      return (home, slash);
    }

    /// The app on that Mac, [after] its first start.
    VolumeService appOn(
      (Directory, Directory) mac, {
      Duration after = Duration.zero,
      int? macOS = 15,
    }) => serviceOf(
      mac.$1,
      outside: mac.$2.path,
      macOS: macOS,
      now: () => day.add(after),
    );

    /// What the app has stored, once its writing is through.
    Future<Map<String, dynamic>> storedOn((Directory, Directory) mac) async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      return jsonDecode(
            File('${mac.$1.path}/.volume-store/volume.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
    }

    test('its owner can hide the advice, and it stays hidden when the app '
        'is started again', () async {
      final mac = closedModels();
      final entry = entryOf(models)!;
      final service = appOn(mac);
      await measured(service);
      expect(service.measurement!.shown(VolumeGroup.advice), [entry]);
      expect(service.measurement!.hiddenAdvice, isEmpty);
      expect((await storedOn(mac)).containsKey('hidden'), isFalse);

      var told = 0;
      service.addListener(() => told++);
      service.hideAdvice(models);
      expect(told, 1, reason: 'the tab is told at once');
      expect(service.measurement!.shown(VolumeGroup.advice), isEmpty);
      expect(service.measurement!.hiddenAdvice, [entry]);
      // Hidden, not forgotten: it is still there and still closed.
      expect(service.measurement!.unreadable, {models});
      expect(service.measurement!.clearableBytes, 0);
      service.hideAdvice(models);
      expect(told, 1, reason: 'hidden is hidden');
      var stored = await storedOn(mac);
      expect(stored['hidden'], [models]);
      expect(stored['unreadable'], [models]);

      // Measuring again does not bring it back.
      service.remeasure();
      await idle(service);
      expect(service.measurement!.shown(VolumeGroup.advice), isEmpty);
      expect(service.measurement!.hiddenAdvice, [entry]);
      stored = await storedOn(mac);
      expect(stored['hidden'], [models]);
      service.closeTab();

      // Neither does a new start of the app: a few minutes later, when the
      // tab shows what is stored, and hours later, when it measures anew.
      for (final after in const [Duration(minutes: 10), Duration(hours: 5)]) {
        final again = appOn(mac, after: after);
        await measured(again);
        final measurement = again.measurement!;
        expect(measurement.hidden, {models}, reason: '$after');
        expect(
          measurement.shown(VolumeGroup.advice),
          isEmpty,
          reason: '$after',
        );
        expect(measurement.hiddenAdvice, [entry], reason: '$after');
        expect(measurement.unreadable, {models}, reason: '$after');
        expect((await storedOn(mac))['hidden'], [models], reason: '$after');
        again.closeTab();
      }

      // On a macOS without the switch there is nothing to hide or to bring
      // back, as there is nothing to advise.
      final later = appOn(mac, after: const Duration(hours: 6), macOS: 27);
      await measured(later);
      expect(later.measurement!.shown(VolumeGroup.advice), isEmpty);
      expect(later.measurement!.hiddenAdvice, isEmpty);

      // Nothing of macOS was touched by any of it.
      for (final folder in foldersIn(mac.$2)) {
        Process.runSync('/bin/chmod', ['755', folder]);
        expect(
          File(
            '$folder/purpose_auto/1a2b.asset/AssetData/model.bin',
          ).existsSync(),
          isTrue,
        );
      }
    });

    test('hidden advice can be brought back, and that holds after a new '
        'start as well', () async {
      final mac = closedModels();
      final entry = entryOf(models)!;
      final service = appOn(mac);
      await measured(service);
      service.hideAdvice(models);
      expect((await storedOn(mac))['hidden'], [models]);

      var told = 0;
      service.addListener(() => told++);
      service.showAdvice(models);
      expect(told, 1);
      expect(service.measurement!.hidden, isEmpty);
      expect(service.measurement!.shown(VolumeGroup.advice), [entry]);
      expect(service.measurement!.hiddenAdvice, isEmpty);
      service.showAdvice(models);
      expect(told, 1, reason: 'shown is shown');
      final stored = await storedOn(mac);
      expect(
        stored.containsKey('hidden'),
        isFalse,
        reason: 'written as before there was anything to hide',
      );
      expect(stored['unreadable'], [models]);
      service.closeTab();

      final again = appOn(mac, after: const Duration(minutes: 10));
      await measured(again);
      expect(again.measurement!.shown(VolumeGroup.advice), [entry]);
      expect(again.measurement!.hiddenAdvice, isEmpty);
    });

    test('deleting everything the app has recorded brings hidden advice '
        'back, in this run of the app and in the next', () async {
      final mac = closedModels();
      final entry = entryOf(models)!;
      final service = appOn(mac);
      await measured(service);
      service.hideAdvice(models);
      expect((await storedOn(mac))['hidden'], [models]);
      final file = File('${mac.$1.path}/.volume-store/volume.json');

      await service.deleteRecorded();
      expect(file.existsSync(), isFalse);
      expect(service.measurement, isNull);

      for (final next in [service, appOn(mac)]) {
        await measured(next);
        expect(next.measurement!.hidden, isEmpty);
        expect(next.measurement!.shown(VolumeGroup.advice), [entry]);
        expect(next.measurement!.hiddenAdvice, isEmpty);
        next.closeTab();
      }
      expect((await storedOn(mac)).containsKey('hidden'), isFalse);

      // Hidden and deleted in one breath: the file must not come back with
      // the choice in it.
      await measured(service);
      service.hideAdvice(models);
      await service.deleteRecorded();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(file.existsSync(), isFalse);
      final fresh = appOn(mac);
      await measured(fresh);
      expect(fresh.measurement!.shown(VolumeGroup.advice), [entry]);

      // Deleting records never deletes anything else.
      for (final folder in foldersIn(mac.$2)) {
        expect(Directory(folder).existsSync(), isTrue);
      }
    });

    test('a stored file from before there was anything to hide still loads, '
        'and a damaged value in it hides nothing', () async {
      final mac = closedModels();
      final entry = entryOf(models)!;
      final file = File('${mac.$1.path}/.volume-store/volume.json')
        ..createSync(recursive: true);
      // As the version before wrote it, five minutes ago, with the size of
      // a cache that is not there: only reading the file can know it.
      final at = day.subtract(const Duration(minutes: 5));
      final before = <String, Object?>{
        'at': at.millisecondsSinceEpoch,
        'diskTotal': 1000,
        'diskFree': 500,
        'entries': {'go-build': 21400000000},
        'unreadable': [models],
      };
      for (final stored in [
        before,
        {...before, 'hidden': null},
        {...before, 'hidden': true},
        {...before, 'hidden': models},
        {
          ...before,
          'hidden': {models: true},
        },
        {
          ...before,
          'hidden': ['go-build', 7, null, 'nope'],
        },
      ]) {
        file.writeAsStringSync(jsonEncode(stored));
        final service = appOn(mac);
        await measured(service);
        final reason = jsonEncode(stored['hidden']);
        final measurement = service.measurement!;
        expect(measurement.at, at, reason: reason);
        expect(measurement.bytes['go-build'], 21400000000, reason: reason);
        expect(measurement.hidden, isEmpty, reason: reason);
        expect(measurement.shown(VolumeGroup.advice), [entry], reason: reason);
        expect(measurement.hiddenAdvice, isEmpty, reason: reason);
        service.closeTab();
        // Let its writing end before the file is written for the next one.
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      // And the value as the app writes it is read.
      file.writeAsStringSync(
        jsonEncode({
          ...before,
          'hidden': [models],
        }),
      );
      final service = appOn(mac);
      await measured(service);
      expect(service.measurement!.at, at);
      expect(service.measurement!.shown(VolumeGroup.advice), isEmpty);
      expect(service.measurement!.hiddenAdvice, [entry]);
    });

    test('nothing but advice can be hidden, and nothing before the tab has '
        'anything to show', () async {
      final mac = closedModels();
      fileOf('${mac.$1.path}/Library/Caches/go-build/ab/a.bin');
      final service = appOn(mac);

      // Before anything was measured or loaded there is no advice to hide.
      service.hideAdvice(models);
      service.showAdvice(models);
      expect(service.measurement, isNull);
      expect(
        File('${mac.$1.path}/.volume-store/volume.json').existsSync(),
        isFalse,
      );

      await measured(service);
      for (final id in [
        for (final entry in volumeCatalog)
          if (entry.group != VolumeGroup.advice) entry.id,
        'nope',
        '',
      ]) {
        expect(() => service.hideAdvice(id), throwsArgumentError, reason: id);
        expect(() => service.showAdvice(id), throwsArgumentError, reason: id);
      }
      expect(service.measurement!.hidden, isEmpty);
      expect((await storedOn(mac)).containsKey('hidden'), isFalse);
      // The one that can be: every entry that is advice.
      expect(
        [
          for (final entry in volumeCatalog)
            if (entry.group == VolumeGroup.advice) entry.id,
        ],
        [models],
      );
    });
  });

  group('a cache that may not be listed is not an empty one', () {
    test('Chrome, Puppeteer, Camoufox and Camoucat: no size and no zero, a '
        'row that says so, and the size again once it is open', () async {
      for (final id in ['chrome', 'puppeteer', 'camoufox', 'camoucat']) {
        final home = tempHome();
        final entry = entryOf(id)!;
        final root = '${home.path}/${entry.paths.single}';
        fileOf('$root/deep/a.bin', size: 1 << 20);
        final service = serviceOf(home);
        await measured(service);
        expect(service.measurement!.bytes[id], allocatedIn(root), reason: id);

        Process.runSync('/bin/chmod', ['000', root]);
        service.remeasure();
        await idle(service);
        final measurement = service.measurement!;
        expect(measurement.unreadable, {id});
        expect(measurement.bytes.containsKey(id), isFalse, reason: id);
        expect(measurement.shown(VolumeGroup.clearNow), [entry], reason: id);
        expect(measurement.clearableBytes, 0, reason: id);

        Process.runSync('/bin/chmod', ['755', root]);
        service.remeasure();
        await idle(service);
        expect(service.measurement!.unreadable, isEmpty, reason: id);
        expect(service.measurement!.bytes[id], allocatedIn(root), reason: id);
      }
    });

    test(
      'a folder further down that may not be listed is only left out',
      () async {
        final home = tempHome();
        final root = '${home.path}/.cache/puppeteer';
        fileOf('$root/chrome/a.bin', size: 1 << 20);
        fileOf('$root/closed/b.bin', size: 1 << 20);
        Process.runSync('/bin/chmod', ['000', '$root/closed']);
        final service = serviceOf(home);
        await measured(service);
        expect(service.measurement!.unreadable, isEmpty);
        expect(
          service.measurement!.bytes['puppeteer'],
          lstatPath(root)!.allocatedBytes +
              allocatedIn('$root/chrome') +
              lstatPath('$root/closed')!.allocatedBytes,
        );
      },
    );

    test('of several folders the ones that can be read still count', () async {
      final home = tempHome();
      final caches = '${home.path}/Library/Caches';
      fileOf('$caches/orca-updater/pending.zip', size: 1 << 20);
      fileOf('$caches/com.foo.ShipIt/update.zip', size: 1 << 20);
      Process.runSync('/bin/chmod', ['000', '$caches/com.foo.ShipIt']);
      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.unreadable, isEmpty);
      expect(
        service.measurement!.bytes['updaters'],
        allocatedIn('$caches/orca-updater'),
      );

      // None of them: then nobody knows anything about the entry.
      Process.runSync('/bin/chmod', ['000', '$caches/orca-updater']);
      service.remeasure();
      await idle(service);
      expect(service.measurement!.unreadable, {'updaters'});
      expect(service.measurement!.bytes.containsKey('updaters'), isFalse);
    });
  });

  group('the browser of Camoufox, under its old name and its new one', () {
    // Camoufox is called Camoucat now. Its packages keep the browser in a
    // folder of the new name, an install from before in the old one, and a
    // Mac may have both. The new row is only the folder of the downloaded
    // builds, because the paid mode keeps sessions of its owner beside it.
    // The old row is the whole old folder, and stays away from it while
    // such sessions may be in it.
    const ids = ['camoufox', 'camoucat'];
    String otherOf(String id) => id == 'camoufox' ? 'camoucat' : 'camoufox';
    String rootOf(Directory home, String id) =>
        '${home.path}/${entryOf(id)!.paths.single}';

    /// The folder that the launcher of [id] calls its own.
    String folderOf(Directory home, String id) =>
        '${home.path}/Library/Caches/$id';

    /// A browser as its launcher unpacks it, much smaller than a real one:
    /// in `browsers`, which is the folder of the new row and lies in the
    /// folder of the old one.
    File browserIn(Directory home, String id) => fileOf(
      '${folderOf(home, id)}/browsers/official/159.0-beta.48/Browser.app'
      '/Contents/MacOS/browser',
      size: 1 << 20,
    );

    /// What the paid mode keeps in the folder of [id]: a session that could
    /// not be synchronised, whose only copy this is.
    File sessionIn(Directory home, String id) => fileOf(
      '${folderOf(home, id)}/pro/profiles/x/pending/y/cookies.sqlite',
      size: 65536,
    );

    /// The deleting on its own, as if every check of the service had let the
    /// folder of the old row through, with what it reports at the end.
    Future<Map<dynamic, dynamic>> deleting(Directory home) async {
      final port = ReceivePort();
      final done = port.firstWhere(
        (message) => message is Map && message['done'] != null,
      );
      final entry = entryOf('camoufox')!;
      await clearIsolate((
        port.sendPort,
        home.path,
        [(relative: entry.paths.single, removeRoot: false)],
        null,
        entry.dataInside,
        const <String>[],
      ));
      final result = (await done as Map)['done'] as Map;
      port.close();
      return result;
    }

    test('are two plain folders of the catalog, each cleared for itself', () {
      expect(entryOf('camoufox')!.paths, ['Library/Caches/camoufox']);
      // Not the folder of Camoucat as a whole: only where its builds lie.
      expect(entryOf('camoucat')!.paths, ['Library/Caches/camoucat/browsers']);
      // The old folder has builds in it directly, so it stays whole, and is
      // left alone while the sessions of the paid mode may be in it.
      expect(entryOf('camoufox')!.dataInside, ['pro/profiles']);
      expect(entryOf('camoucat')!.dataInside, isEmpty);
      for (final id in ids) {
        final entry = entryOf(id)!;
        expect(entry.isClearable, isTrue, reason: id);
        // One fixed folder and nothing else: no pattern, not folder by
        // folder, no single files, nothing outside home, nothing chosen.
        expect(entry.patternParent, isNull, reason: id);
        expect(entry.perChild, isFalse, reason: id);
        expect(entry.nested, isNull, reason: id);
        expect(entry.versions, isNull, reason: id);
        expect(entry.outside, isNull, reason: id);
        expect(entry.projects, isNull, reason: id);
      }
    });

    test('each is measured for itself, alone and side by side', () async {
      for (final id in ids) {
        final home = tempHome();
        browserIn(home, id);
        final service = serviceOf(home);
        await measured(service);
        final bytes = service.measurement!.bytes;
        expect(bytes[id], allocatedIn(rootOf(home, id)), reason: id);
        expect(bytes.containsKey(otherOf(id)), isFalse, reason: id);
      }
      final home = tempHome();
      browserIn(home, 'camoufox');
      browserIn(home, 'camoucat');
      fileOf('${rootOf(home, 'camoucat')}/official/fonts.conf', size: 65536);
      final service = serviceOf(home);
      await measured(service);
      final bytes = service.measurement!.bytes;
      for (final id in ids) {
        expect(bytes[id], allocatedIn(rootOf(home, id)), reason: id);
      }
    });

    test('clearing one empties that folder and nothing else: the other one '
        'and what lies beside them stay as they are', () async {
      for (final id in ids) {
        final home = tempHome();
        final own = browserIn(home, id);
        final other = browserIn(home, otherOf(id));
        // A link from one to the other goes as a link, not as a folder.
        Link(
          '${rootOf(home, id)}/the-other',
        ).createSync(rootOf(home, otherOf(id)));
        final beside = [
          // The cache that the launchers of both names share, their
          // settings, and folders whose names only begin the same.
          fileOf('${home.path}/Library/Caches/camoucore/geoip/database.mmdb'),
          fileOf('${home.path}/Library/Caches/$id-profiles/keep'),
          fileOf('${home.path}/Library/Caches/${id}s/keep'),
          fileOf('${home.path}/Library/Application Support/$id/defaults.json'),
        ];
        final service = serviceOf(home);
        final run = await finished(service.startClear(id));
        expect(run.phase, ClearPhase.done, reason: id);
        expect(run.leftBehind, 0, reason: id);
        expect(own.existsSync(), isFalse, reason: id);
        // The folder itself stays, empty.
        expect(
          Directory(rootOf(home, id)).listSync(followLinks: false),
          isEmpty,
          reason: id,
        );
        expect(other.existsSync(), isTrue, reason: id);
        for (final file in beside) {
          expect(file.existsSync(), isTrue, reason: '$id: ${file.path}');
        }
      }
    });

    test('the new row is only the folder of the downloaded builds: the '
        'sessions of the paid mode and the settings beside it are neither '
        'counted nor touched', () async {
      final home = tempHome();
      final folder = folderOf(home, 'camoucat');
      final build = browserIn(home, 'camoucat');
      // What the launcher keeps beside its builds, each with its own words.
      final beside = {
        for (final name in [
          // Whole browser sessions of the owner; these two are only copies.
          'pro/profiles/x/pending/y/cookies.sqlite',
          'pro/profiles/x/conflicts/z/places.sqlite',
          'pro/profiles/x/sessions/1/prefs.js',
          'pro/profiles/x/marks/pending-y.json',
          'pro/host.id',
          // A build of the paid mode, which needs its key to come back.
          'pro/browsers/159.0-pro.12/Browser.app/Contents/MacOS/browser',
          // Which build is chosen, and the mark of the layout.
          'config.json',
          'repo_cache.json',
          '.0.5_FLAG',
          'fontconfig/fonts-0a1b2c3d4e5f.conf',
          // A build that somebody put into the folder itself.
          'version.json',
          'Browser.app/Contents/MacOS/browser',
        ])
          name: 'kept $name',
      };
      beside.forEach(
        (name, text) => File('$folder/$name')
          ..createSync(recursive: true)
          ..writeAsStringSync(text),
      );

      final service = serviceOf(home);
      await measured(service);
      expect(
        service.measurement!.bytes['camoucat'],
        allocatedIn('$folder/browsers'),
        reason: 'only the builds are counted',
      );
      final run = await finished(service.startClear('camoucat'));
      expect(run.phase, ClearPhase.done);
      expect(run.leftBehind, 0);
      expect(build.existsSync(), isFalse);
      expect(Directory('$folder/browsers').listSync(), isEmpty);
      beside.forEach((name, text) {
        final file = File('$folder/$name');
        expect(file.existsSync(), isTrue, reason: name);
        expect(file.readAsStringSync(), text, reason: name);
      });

      // Without a folder of builds there is no row, whatever else is there.
      final without = tempHome();
      final session = sessionIn(without, 'camoucat');
      fileOf('${folderOf(without, 'camoucat')}/config.json');
      final other = serviceOf(without);
      await measured(other);
      expect(other.measurement!.bytes.containsKey('camoucat'), isFalse);
      final nothing = await finished(other.startClear('camoucat'));
      expect(nothing.phase, ClearPhase.done);
      expect(nothing.deletedFiles, 0);
      expect(session.existsSync(), isTrue);

      // The folder of Camoucat as a link: the builds behind it are not ours.
      final linked = tempHome();
      final kept = fileOf(
        '${linked.path}/elsewhere/browsers/official/1/browser',
        size: 1 << 20,
      );
      Directory('${linked.path}/Library/Caches').createSync(recursive: true);
      Link(folderOf(linked, 'camoucat')).createSync('${linked.path}/elsewhere');
      final third = serviceOf(linked);
      await measured(third);
      expect(third.measurement!.bytes.containsKey('camoucat'), isFalse);
      final refused = await finished(third.startClear('camoucat'));
      expect(refused.phase, ClearPhase.refused);
      expect(refused.trouble, ClearTrouble.unsafePath);
      expect(kept.existsSync(), isTrue);
    });

    test('the old row is not cleared while sessions of the paid mode are in '
        'its folder: there when it was measured, or only since', () async {
      for (final isThereFromTheStart in [true, false]) {
        final home = tempHome();
        final folder = folderOf(home, 'camoufox');
        final build = browserIn(home, 'camoufox');
        // A build as older versions unpacked it, directly in the folder.
        final flat = fileOf('$folder/Browser.app/Contents/MacOS/browser');
        final config = fileOf('$folder/config.json');
        if (isThereFromTheStart) sessionIn(home, 'camoufox');
        final service = serviceOf(home);
        await measured(service);
        // The row is there as before, with what the whole folder takes up.
        expect(service.measurement!.bytes['camoufox'], allocatedIn(folder));
        // It appears after the measuring: the new packages use this folder
        // for as long as it is the only one.
        final session = sessionIn(home, 'camoufox');

        final reason = 'there from the start: $isThereFromTheStart';
        final run = await finished(service.startClear('camoufox'));
        expect(run.phase, ClearPhase.refused, reason: reason);
        expect(run.trouble, ClearTrouble.holdsData, reason: reason);
        expect(run.deletedFiles, 0, reason: reason);
        // Nothing at all went: not the sessions, and not the builds either.
        for (final file in [session, build, flat, config]) {
          expect(file.existsSync(), isTrue, reason: '$reason: ${file.path}');
        }
        expect(session.lengthSync(), 65536, reason: reason);
      }
    });

    test('nor when they appear while the programs are read, which is after '
        'the first look of the clearing', () async {
      final home = tempHome();
      final build = browserIn(home, 'camoufox');
      File? session;
      final service = serviceOf(
        home,
        lsof: () async {
          session = sessionIn(home, 'camoufox');
          return const [];
        },
      );
      final run = await finished(service.startClear('camoufox'));
      expect(session, isNotNull, reason: 'the programs were read');
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.holdsData);
      expect(session!.existsSync(), isTrue);
      expect(build.existsSync(), isTrue);
    });

    test('the deleting itself looks again, and passes the sessions by even '
        'when they appear after that last look', () async {
      // There when the deleting begins: the service did not see them.
      var home = tempHome();
      var build = browserIn(home, 'camoufox');
      var session = sessionIn(home, 'camoufox');
      var result = await deleting(home);
      expect(result['files'], 0);
      expect(result['left'], 1);
      expect(result['reasons'], ['unsafe']);
      expect(session.existsSync(), isTrue);
      expect(build.existsSync(), isTrue, reason: 'the folder stays as it is');

      // Appearing right after the last look: the look and the listing of
      // the folder are over when this runs, and nothing is deleted yet.
      home = tempHome();
      build = browserIn(home, 'camoufox');
      final hostId = fileOf('${folderOf(home, 'camoufox')}/pro/host.id');
      final late = home;
      scheduleMicrotask(() => session = sessionIn(late, 'camoufox'));
      result = await deleting(home);
      expect(session.path, startsWith(home.path), reason: 'it did appear');
      expect(session.existsSync(), isTrue);
      expect(session.lengthSync(), 65536);
      // The rest went, as the service had decided before they appeared.
      expect(build.existsSync(), isFalse);
      expect(hostId.existsSync(), isFalse);
      expect(result['left'], 1, reason: 'counted as left behind');
      expect(result['reasons'], ['unsafe']);
      expect(
        [
          for (final inside in Directory(
            folderOf(home, 'camoufox'),
          ).listSync(recursive: true, followLinks: false))
            inside.path.substring(folderOf(home, 'camoufox').length + 1),
        ]..sort(),
        [
          'pro',
          'pro/profiles',
          'pro/profiles/x',
          'pro/profiles/x/pending',
          'pro/profiles/x/pending/y',
          'pro/profiles/x/pending/y/cookies.sqlite',
        ],
      );
    });

    test('whatever is not a certain "not there" keeps the old row from being '
        'cleared: a link, a file, a folder that may not be read', () async {
      // Each arranges the folder and names what must still be there after.
      final cases =
          <String, List<String> Function(Directory home, String folder)>{
            'the place is a link to a folder': (home, folder) {
              final moved = fileOf(
                '${home.path}/moved/x/pending/y/cookies.sqlite',
              );
              Link(
                '$folder/pro/profiles',
              ).createSync('${home.path}/moved', recursive: true);
              return [moved.path, '$folder/pro/profiles'];
            },
            'the place is a link that leads nowhere, as to a disk that is not '
                'connected': (home, folder) {
              Link(
                '$folder/pro/profiles',
              ).createSync('/Volumes/not-connected/profiles', recursive: true);
              return ['$folder/pro/profiles'];
            },
            'the place is a file': (home, folder) => [
              fileOf('$folder/pro/profiles').path,
            ],
            'the folder on the way is a link': (home, folder) {
              final moved = fileOf(
                '${home.path}/moved/profiles/x/pending/y/cookies.sqlite',
              );
              Link('$folder/pro').createSync('${home.path}/moved');
              return [moved.path, '$folder/pro'];
            },
            'the folder on the way is a link that leads nowhere':
                (home, folder) {
                  Link('$folder/pro').createSync('/Volumes/not-connected/pro');
                  return ['$folder/pro'];
                },
            'the folder on the way is a file': (home, folder) => [
              fileOf('$folder/pro').path,
            ],
            'the folder on the way may not be read': (home, folder) {
              final session = sessionIn(home, 'camoufox');
              Process.runSync('/bin/chmod', ['000', '$folder/pro']);
              return [session.path];
            },
            'the folder on the way may not be read, and is empty':
                (home, folder) {
                  Directory('$folder/pro').createSync();
                  Process.runSync('/bin/chmod', ['000', '$folder/pro']);
                  return ['$folder/pro'];
                },
            'the folder on the way can be listed but not entered':
                (home, folder) {
                  final session = sessionIn(home, 'camoufox');
                  Process.runSync('/bin/chmod', ['400', '$folder/pro']);
                  return [session.path];
                },
            'the place is written in other letters': (home, folder) => [
              fileOf('$folder/Pro/Profiles/x/pending/y/cookies.sqlite').path,
            ],
            'the folder of the row may not be read': (home, folder) {
              final session = sessionIn(home, 'camoufox');
              Process.runSync('/bin/chmod', ['000', folder]);
              return [session.path];
            },
          };
      for (final MapEntry(key: why, value: arrange) in cases.entries) {
        final home = tempHome();
        final folder = folderOf(home, 'camoufox');
        final build = browserIn(home, 'camoufox');
        final kept = arrange(home, folder);
        expect(isCertainlyAbsent(folder, 'pro/profiles'), isFalse, reason: why);

        final service = serviceOf(home);
        final run = await finished(service.startClear('camoufox'));
        expect(run.phase, ClearPhase.refused, reason: why);
        expect(run.trouble, ClearTrouble.holdsData, reason: why);
        expect(run.deletedFiles, 0, reason: why);
        // And the deleting, asked all the same, leaves the folder alone.
        final result = await deleting(home);
        expect(result['files'], 0, reason: why);
        expect(result['left'], 1, reason: why);
        expect(result['reasons'], ['unsafe'], reason: why);

        // Nothing went, not even a link. Opened again only to look.
        Process.runSync('/bin/chmod', ['-R', 'u+rwX', folder]);
        for (final path in [build.path, ...kept]) {
          expect(
            FileSystemEntity.typeSync(path, followLinks: false),
            isNot(FileSystemEntityType.notFound),
            reason: '$why: $path',
          );
        }
      }
    });

    test('without them the old row is cleared as before, with whatever else '
        'the paid mode keeps in the folder', () async {
      final cases = <String, void Function(String folder)>{
        'nothing of the paid mode': (folder) {},
        'its folder without sessions': (folder) {
          fileOf('$folder/pro/host.id');
          fileOf('$folder/pro/browsers/159.0-pro.12/Browser.app/browser');
        },
        'its folder, empty': (folder) =>
            Directory('$folder/pro').createSync(recursive: true),
        'a name that only begins the same': (folder) {
          fileOf('$folder/pro/profiles-old/keep');
          fileOf('$folder/profiles/keep');
          fileOf('$folder/pro-profiles/keep');
        },
      };
      for (final MapEntry(key: why, value: arrange) in cases.entries) {
        final home = tempHome();
        final folder = folderOf(home, 'camoufox');
        browserIn(home, 'camoufox');
        fileOf('$folder/Browser.app/Contents/MacOS/browser');
        fileOf('$folder/version.json');
        arrange(folder);
        expect(isCertainlyAbsent(folder, 'pro/profiles'), isTrue, reason: why);

        final service = serviceOf(home);
        final run = await finished(service.startClear('camoufox'));
        expect(run.phase, ClearPhase.done, reason: why);
        expect(run.leftBehind, 0, reason: '$why: ${run.leftReasons}');
        expect(Directory(folder).existsSync(), isTrue, reason: why);
        expect(
          Directory(folder).listSync(followLinks: false),
          isEmpty,
          reason: why,
        );
      }
    });

    test(
      'a link in the place of the folder, on the way to it, or from one '
      'name to the other: nothing is measured or cleared through it',
      () async {
        for (final id in ids) {
          // The folder itself is a link to somewhere else.
          var home = tempHome();
          var kept = fileOf('${home.path}/elsewhere/keep.bin', size: 1 << 20);
          Link(
            rootOf(home, id),
          ).createSync('${home.path}/elsewhere', recursive: true);
          var service = serviceOf(home);
          await measured(service);
          expect(
            service.measurement!.bytes.containsKey(id),
            isFalse,
            reason: id,
          );
          var run = await finished(service.startClear(id));
          expect(run.phase, ClearPhase.refused, reason: id);
          expect(run.trouble, ClearTrouble.unsafePath, reason: id);
          expect(kept.existsSync(), isTrue, reason: id);
          expect(
            Link(rootOf(home, id)).existsSync(),
            isTrue,
            reason: '$id: not even the link is touched',
          );

          // A link on the way there.
          home = tempHome();
          final relative = entryOf(
            id,
          )!.paths.single.substring('Library/Caches/'.length);
          kept = fileOf('${home.path}/elsewhere/$relative/keep.bin');
          Directory('${home.path}/Library').createSync();
          Link(
            '${home.path}/Library/Caches',
          ).createSync('${home.path}/elsewhere');
          service = serviceOf(home);
          await measured(service);
          expect(
            service.measurement!.bytes.containsKey(id),
            isFalse,
            reason: id,
          );
          run = await finished(service.startClear(id));
          expect(run.phase, ClearPhase.refused, reason: id);
          expect(run.trouble, ClearTrouble.unsafePath, reason: id);
          expect(kept.existsSync(), isTrue, reason: id);

          // One name as a link to the folder of the other, as somebody may
          // set it up to keep a single browser: it is counted once, under its
          // real name, and goes only when that one is cleared.
          home = tempHome();
          kept = browserIn(home, otherOf(id));
          Link(
            rootOf(home, id),
          ).createSync(rootOf(home, otherOf(id)), recursive: true);
          service = serviceOf(home);
          await measured(service);
          expect(
            service.measurement!.bytes.containsKey(id),
            isFalse,
            reason: id,
          );
          expect(
            service.measurement!.bytes[otherOf(id)],
            allocatedIn(rootOf(home, otherOf(id))),
            reason: id,
          );
          run = await finished(service.startClear(id));
          expect(run.phase, ClearPhase.refused, reason: id);
          expect(run.trouble, ClearTrouble.unsafePath, reason: id);
          expect(kept.existsSync(), isTrue, reason: id);
          run = await finished(service.startClear(otherOf(id)));
          expect(run.phase, ClearPhase.done, reason: id);
          expect(kept.existsSync(), isFalse, reason: id);
          expect(Link(rootOf(home, id)).existsSync(), isTrue, reason: id);
        }
      },
    );

    // With the real lsof and ps, one way of using the folder at a time.
    for (final id in ids) {
      for (final how in [
        'was started from it',
        'has a file of it open',
        'works in it',
      ]) {
        test('$id: a program that $how keeps it, and only it: the other '
            'folder still goes', () async {
          final home = tempHome();
          final own = browserIn(home, id);
          final other = browserIn(home, otherOf(id));
          final process = switch (how) {
            // Its command line names a file of the folder, as that of an
            // interpreter does. It has nothing of the folder open.
            'was started from it' => await Process.start('/usr/bin/perl', [
              '-e',
              'sleep 60',
              own.path,
            ]),
            // Only the table of open files shows this one: neither its
            // command line nor the folder it works in names the place.
            'has a file of it open' => await Process.start(
              '/usr/bin/perl',
              [
                '-e',
                r'open(my $held, "<", $ENV{"HELD"}) or die; $| = 1; '
                    r'print "open\n"; sleep 60',
              ],
              environment: {'HELD': own.path},
              workingDirectory: '/',
            ),
            _ => await Process.start('/bin/sleep', [
              '60',
            ], workingDirectory: own.parent.path),
          };
          addTearDown(process.kill);
          if (how == 'has a file of it open') {
            // Not before the file really is open.
            expect(
              await process.stdout.transform(utf8.decoder).first,
              contains('open'),
            );
          }
          final service = serviceOf(home, realTools: true);
          final run = await finished(service.startClear(id));
          expect(run.phase, ClearPhase.inUse);
          expect(run.trouble, ClearTrouble.inUse);
          expect(
            run.usedBy.single,
            contains(how == 'works in it' ? 'sleep' : 'perl'),
          );
          expect(own.existsSync(), isTrue);
          expect(other.existsSync(), isTrue);

          // Nobody uses the other folder, which is a place of its own.
          final next = await finished(service.startClear(otherOf(id)));
          expect(next.phase, ClearPhase.done);
          expect(other.existsSync(), isFalse);
          expect(own.existsSync(), isTrue);
        });
      }
    }

    test('a program that uses a folder whose name only begins the same is '
        'no user of it', () async {
      for (final id in ids) {
        final home = tempHome();
        final own = browserIn(home, id);
        final root = rootOf(home, id);
        final service = serviceOf(
          home,
          lsof: () async => [
            OpenFile(
              pid: 4100,
              command: 'browser',
              path: '$root-profiles/one/places.sqlite',
            ),
            OpenFile(pid: 4100, command: 'browser', path: '${root}s'),
          ],
          processes: (_) async => [
            ProcessLine(
              pid: 4100,
              line: '${root}x/browser --profile $root-profiles/one',
            ),
          ],
          // Whatever really runs under this number on the Mac of the test.
          executable: (_) => null,
        );
        final run = await finished(service.startClear(id));
        expect(run.phase, ClearPhase.done, reason: id);
        expect(own.existsSync(), isFalse, reason: id);
      }
    });

    test('without knowing what is open or what runs, neither is cleared, and '
        'neither on a build that may only look', () async {
      for (final id in ids) {
        for (final isWithoutLsof in [true, false]) {
          final home = tempHome();
          final kept = browserIn(home, id);
          final service = isWithoutLsof
              ? serviceOf(home, lsof: () async => null)
              : serviceOf(home, processes: (_) async => null);
          final run = await finished(service.startClear(id));
          expect(run.phase, ClearPhase.refused, reason: id);
          expect(run.trouble, ClearTrouble.checkFailed, reason: id);
          expect(kept.existsSync(), isTrue, reason: id);
        }
        final home = tempHome();
        final kept = browserIn(home, id);
        final service = serviceOf(home, clearingEnabled: false);
        expect(() => service.startClear(id), throwsStateError, reason: id);
        expect(kept.existsSync(), isTrue, reason: id);
      }
    });
  });

  group('the cache of Chrome', () {
    const chrome =
        '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

    Future<(ClearRun, File)> clearing(
      String? executable, {
      String entry = 'chrome',
    }) async {
      final home = tempHome();
      final cached = fileOf(
        '${home.path}/${entryOf(entry)!.paths.single}/Default/Cache/data_1',
      );
      final service = serviceOf(
        home,
        // Chrome has files open, but none of its cache.
        lsof: () async => const [
          OpenFile(pid: 900, command: 'Google Chrome', path: '/dev/null'),
        ],
        processes: (_) async => const [
          ProcessLine(pid: 900, line: 'Google Chrome --type=browser'),
        ],
        executable: (pid) => pid == 900 ? executable : null,
      );
      return (await finished(service.startClear(entry)), cached);
    }

    test('is not cleared while Chrome runs, although Chrome keeps nothing of '
        'it open', () async {
      for (final executable in [
        chrome,
        '/Users/x/Applications/Google Chrome.app/Contents/MacOS'
            '/Google Chrome',
      ]) {
        final (run, cached) = await clearing(executable);
        expect(run.phase, ClearPhase.inUse, reason: executable);
        expect(run.usedBy, ['Google Chrome']);
        expect(cached.existsSync(), isTrue);
      }
    });

    test('is cleared when Chrome does not run: another browser, another '
        'Chrome and an unknown program are none', () async {
      for (final executable in [
        null,
        '/Applications/Google Chrome Beta.app/Contents/MacOS/Google Chrome Beta',
        '/Applications/Google Chrome Canary.app/Contents/MacOS'
            '/Google Chrome Canary',
        '/Users/x/.cache/puppeteer/chrome/mac_arm-131.0/chrome-mac-arm64'
            '/Google Chrome for Testing.app/Contents/MacOS'
            '/Google Chrome for Testing',
        '/Applications/Chromium.app/Contents/MacOS/Chromium',
        '/usr/local/bin/Google Chrome',
      ]) {
        final (run, cached) = await clearing(executable);
        expect(run.phase, ClearPhase.done, reason: '$executable');
        expect(cached.existsSync(), isFalse, reason: '$executable');
      }
    });

    test('a running Chrome keeps no other cache', () async {
      final (run, cached) = await clearing(chrome, entry: 'goimports');
      expect(run.phase, ClearPhase.done);
      expect(cached.existsSync(), isFalse);
    });

    test('only Chrome is known by its executable', () {
      for (final entry in volumeCatalog) {
        expect(
          entry.heldBy,
          entry.id == 'chrome'
              ? [endsWith('/Contents/MacOS/Google Chrome')]
              : isEmpty,
          reason: entry.id,
        );
        for (final executable in entry.heldBy) {
          // A whole name of a program inside an app, never a piece of one.
          expect(executable, startsWith('/'));
          expect(executable, contains('.app/Contents/MacOS/'));
        }
      }
    });
  });
}
