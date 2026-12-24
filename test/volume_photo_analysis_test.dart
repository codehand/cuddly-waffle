import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'volume_service_test.dart'
    show fileOf, finished, measured, serviceOf, tempHome;

/// The cache of macOS photo analysis, made up in a temporary home: finished
/// models, which must stay, and the unfinished copies beside them, which are
/// all the entry may count and clear. Nothing here touches the real one.
const String id = 'photo-analysis';

final VolumeEntry entry = entryOf(id)!;

String cacheOf(Directory home) => '${home.path}/${entry.nested!.root}';

/// 64 hex digits, as the service of macOS names its folders.
String hash(int seed) =>
    seed.toRadixString(16).toUpperCase().padLeft(4, '0') * 16;

/// An unfinished copy: `<build>/<folder>/<model>.tmp.<number>.bundle`.
Directory copyIn(
  Directory home, {
  String build = '24D70',
  int folder = 1,
  int model = 2,
  int number = 501,
  int size = 8192,
}) {
  final copy =
      '${cacheOf(home)}/$build/${hash(folder)}'
      '/${hash(model)}.tmp.$number.bundle';
  fileOf('$copy/H13G.bundle/main/model.bin', size: size);
  fileOf('$copy/H13G.bundle/main/weights/part.bin', size: 4096);
  return Directory(copy);
}

/// A finished model, and the small file that lies beside some of them.
Directory modelIn(
  Directory home, {
  String build = '24D70',
  int folder = 1,
  int model = 2,
}) {
  final folderPath = '${cacheOf(home)}/$build/${hash(folder)}';
  fileOf('$folderPath/${hash(model)}.bundle/H13G.bundle/main/model.bin');
  fileOf('$folderPath/model.milhash', size: 64);
  return Directory('$folderPath/${hash(model)}.bundle');
}

/// What [folder] and everything in it take up, as the service counts it.
int allocated(Directory folder) =>
    lstatPath(folder.path)!.allocatedBytes +
    [
      for (final inside in folder.listSync(recursive: true, followLinks: false))
        lstatPath(inside.path)!.allocatedBytes,
    ].fold(0, (sum, bytes) => sum + bytes);

/// Every path under the cache, for comparing before and after.
Set<String> everythingIn(Directory home) => {
  for (final inside in Directory(
    cacheOf(home),
  ).listSync(recursive: true, followLinks: false))
    inside.path,
};

/// An hour from now: nothing in a home that was made up a moment ago counts
/// as just written then.
DateTime later() => DateTime.now().add(const Duration(hours: 1));

/// Marks [path] as written at [time], as a program that writes to it would.
void writeAt(DateTime time, String path) {
  String two(int n) => '$n'.padLeft(2, '0');
  final result = Process.runSync('/usr/bin/touch', [
    '-t',
    '${time.year}${two(time.month)}${two(time.day)}'
        '${two(time.hour)}${two(time.minute)}.${two(time.second)}',
    path,
  ]);
  if (result.exitCode != 0) fail('touch: ${result.stderr}');
}

void main() {
  group('measuring', () {
    test('counts the unfinished copies and nothing else', () async {
      final home = tempHome();
      final first = copyIn(home, number: 501);
      final second = copyIn(home, folder: 3, model: 4, number: 7, size: 20480);
      final third = copyIn(home, build: '25A354', folder: 5, model: 6);
      modelIn(home);
      modelIn(home, folder: 7, model: 8);
      // Names that only look alike, and a copy where none belongs.
      final cache = cacheOf(home);
      for (final other in [
        '24D70/${hash(1)}/${hash(2)}.tmp.bundle/a.bin',
        '24D70/${hash(1)}/${hash(2)}.tmp.x1.bundle/a.bin',
        '24D70/${hash(1)}/${hash(2)}.tmp.501.bundle.bak/a.bin',
        '24D70/${hash(1)}/notes.tmp.501.bundle/a.bin',
        '24D70/${hash(2)}.tmp.501.bundle/a.bin',
        '24D70/not-a-hash/${hash(2)}.tmp.501.bundle/a.bin',
        'not a build/${hash(1)}/${hash(2)}.tmp.501.bundle/a.bin',
        '${hash(2)}.tmp.501.bundle/a.bin',
        '24D70/${hash(1)}/deeper/${hash(2)}.tmp.501.bundle/a.bin',
      ]) {
        fileOf('$cache/$other', size: 1 << 20);
      }
      // A file with the name of a copy is nothing the entry knows.
      fileOf('$cache/24D70/${hash(1)}/${hash(9)}.tmp.1.bundle', size: 1 << 20);

      final service = serviceOf(home);
      await measured(service);
      expect(
        service.measurement!.bytes[id],
        allocated(first) + allocated(second) + allocated(third),
      );
      expect(service.measurement!.unreadable, isEmpty);
    });

    test('a cache without unfinished copies, or none at all, has no size and '
        'no complaint', () async {
      final without = tempHome();
      modelIn(without);
      for (final home in [without, tempHome()]) {
        final service = serviceOf(home);
        await measured(service);
        expect(service.measurement!.bytes.containsKey(id), isFalse);
        expect(service.measurement!.unreadable, isEmpty);
        expect(service.measurement!.at, isNotNull);
      }
    });

    test('a folder that may not be read is said to be unreadable, not '
        'empty', () async {
      // macOS answers "Operation not permitted" for the container of another
      // program. A folder without any permission is as close as a test gets:
      // once the cache itself, once a folder on the way, where not even
      // lstat gets through.
      for (final closed in [
        entry.nested!.root,
        'Library/Containers/com.apple.mediaanalysisd/Data',
      ]) {
        final home = tempHome();
        copyIn(home);
        final service = serviceOf(home);
        await measured(service);
        expect(service.measurement!.bytes[id], greaterThan(0));

        Process.runSync('/bin/chmod', ['000', '${home.path}/$closed']);
        service.remeasure();
        await measured(service);
        expect(service.measurement!.unreadable, {id}, reason: closed);
        expect(
          service.measurement!.bytes.containsKey(id),
          isFalse,
          reason: 'the size from before says nothing now',
        );
        // The row stands first, however large the others are.
        service.measurement!.bytes['go-build'] = 1 << 40;
        expect(service.measurement!.shown(VolumeGroup.clearNow).first, entry);
        expect(service.measurement!.clearableBytes, 1 << 40);

        // Allowed again, it is measured as before.
        Process.runSync('/bin/chmod', ['700', '${home.path}/$closed']);
        service.remeasure();
        await measured(service);
        expect(service.measurement!.unreadable, isEmpty);
        expect(service.measurement!.bytes[id], greaterThan(0));
      }
    });

    test('what could not be read is stored with the sizes', () async {
      final home = tempHome();
      copyIn(home);
      Process.runSync('/bin/chmod', ['000', cacheOf(home)]);
      final now = DateTime(2026, 12, 23, 9, 0);
      await measured(serviceOf(home, now: () => now));
      // Let the file be written.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Fresh enough to be shown as it is, without another look.
      final second = serviceOf(
        home,
        now: () => now,
        sizer: (_) => fail('nothing is measured again'),
      );
      await measured(second);
      expect(second.measurement!.unreadable, {id});
    });

    test('links are not followed, wherever they stand', () async {
      final home = tempHome();
      final real = copyIn(home);
      final cache = cacheOf(home);
      // A big folder elsewhere, with everything a copy has.
      final elsewhere = '${home.path}/elsewhere';
      fileOf(
        '$elsewhere/${hash(5)}/${hash(6)}.tmp.1.bundle/big.bin',
        size: 1 << 20,
      );
      Link('$cache/24A335').createSync(elsewhere);
      Link('$cache/24D70/${hash(5)}').createSync('$elsewhere/${hash(5)}');
      Link(
        '$cache/24D70/${hash(1)}/${hash(7)}.tmp.9.bundle',
      ).createSync('$elsewhere/${hash(5)}/${hash(6)}.tmp.1.bundle');

      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes[id], allocated(real));
    });

    test('a cache reached through a link is not measured', () async {
      final home = tempHome();
      final real = copyIn(home);
      final cache = Directory(cacheOf(home));
      cache.renameSync('${home.path}/moved');
      Link(cache.path).createSync('${home.path}/moved');
      expect(real.existsSync(), isTrue, reason: 'still there through the link');

      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(id), isFalse);
      expect(service.measurement!.unreadable, isEmpty);
    });
  });

  group('clearing', () {
    test('deletes the unfinished copies; finished models and everything '
        'else stay', () async {
      final home = tempHome();
      final copies = [
        copyIn(home, number: 501),
        copyIn(home, number: 502),
        copyIn(home, folder: 3, model: 4, number: 7),
        copyIn(home, build: '25A354', folder: 5, model: 6),
      ];
      modelIn(home);
      modelIn(home, folder: 7, model: 8);
      final cache = cacheOf(home);
      fileOf('$cache/24D70/${hash(1)}/${hash(2)}.tmp.bundle/a.bin');
      fileOf('$cache/24D70/${hash(2)}.tmp.501.bundle/a.bin');
      fileOf('$cache/24D70/${hash(1)}/${hash(9)}.tmp.1.bundle');
      final before = everythingIn(home);

      var free = 500;
      final service = serviceOf(
        home,
        now: later,
        df: () async => (total: 1000, free: free += 250),
      );
      await measured(service);
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.leftBehind, 0);
      expect(run.skippedInUse, 0);
      expect(run.freedBytes, 250);
      // Two files and three folders below each copy, and the copy itself.
      expect(run.deletedFiles, copies.length * 6);

      bool isInCopy(String path) => copies.any(
        (copy) => path == copy.path || path.startsWith('${copy.path}/'),
      );
      expect(everythingIn(home), {
        for (final path in before)
          if (!isInCopy(path)) path,
      });
      // The folder of the fourth copy held nothing else, and stays as well.
      expect(Directory('$cache/25A354/${hash(5)}').listSync(), isEmpty);

      // Measured again, there is nothing left to count.
      final until = DateTime.now().add(const Duration(seconds: 10));
      while (service.measuring.isNotEmpty) {
        expect(DateTime.now().isBefore(until), isTrue);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(service.measurement!.bytes.containsKey(id), isFalse);
    });

    test('a copy that a program has open stays, the others go', () async {
      final home = tempHome();
      final held = copyIn(home, number: 501);
      final free = copyIn(home, number: 502);
      final model = modelIn(home);
      final raf = File('${held.path}/H13G.bundle/main/model.bin').openSync();
      addTearDown(raf.closeSync);

      // The real lsof, finding this very test holding the file open.
      final service = serviceOf(home, realTools: true, now: later);
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.done);
      expect(run.skippedInUse, 1);
      expect(run.usedBy, isNotEmpty);
      expect(
        File('${held.path}/H13G.bundle/main/weights/part.bin').existsSync(),
        isTrue,
        reason: 'kept whole, not only the open file',
      );
      expect(free.existsSync(), isFalse);
      expect(model.existsSync(), isTrue);
    });

    test('the service of macOS that writes the copies counts as a user of '
        'them', () async {
      const service =
          '/System/Library/PrivateFrameworks/MediaAnalysis.framework'
          '/Versions/A/mediaanalysisd';
      expect(isServiceOfMacOS(service), isTrue, reason: 'ignored elsewhere');
      final home = tempHome();
      final copy = copyIn(home);
      final written = '${copy.path}/H13G.bundle/main/model.bin';
      final volume = serviceOf(
        home,
        now: later,
        lsof: () async => [
          OpenFile(pid: 527, command: 'mediaanalysisd', path: written),
          // Its working directory lies above the cache and proves nothing.
          OpenFile(
            pid: 527,
            command: 'mediaanalysisd',
            path:
                '${home.path}/Library/Containers/com.apple.mediaanalysisd'
                '/Data',
          ),
        ],
        processes: (_) async => const [ProcessLine(pid: 527, line: service)],
        executable: (_) => service,
      );
      final run = await finished(volume.startClear(id));
      expect(run.phase, ClearPhase.inUse);
      expect(run.usedBy, ['mediaanalysisd']);
      expect(File(written).existsSync(), isTrue);
    });

    test('a working directory above the copies keeps none of them', () async {
      final home = tempHome();
      final copy = copyIn(home);
      final service = serviceOf(
        home,
        now: later,
        lsof: () async => [
          OpenFile(
            pid: 527,
            command: 'mediaanalysisd',
            path: '${home.path}/Library/Containers/com.apple.mediaanalysisd',
          ),
          OpenFile(pid: 527, command: 'mediaanalysisd', path: cacheOf(home)),
        ],
      );
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.done);
      expect(copy.existsSync(), isFalse);
    });

    test('copies that were written a moment ago stay', () async {
      final home = tempHome();
      final copy = copyIn(home);
      // The real clock: the copy is seconds old.
      final service = serviceOf(home);
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.inUse);
      expect(run.usedBy, isEmpty, reason: 'nobody has it open');
      for (final kept in ['model.bin', 'weights/part.bin']) {
        expect(
          File('${copy.path}/H13G.bundle/main/$kept').existsSync(),
          isTrue,
        );
      }
    });

    test('one file written a moment ago keeps its whole copy, the others '
        'go', () async {
      final home = tempHome();
      final fresh = copyIn(home, number: 501);
      final old = copyIn(home, number: 502);
      // Five minutes before the clock of the service; the limit is ten.
      writeAt(
        later().subtract(const Duration(minutes: 5)),
        '${fresh.path}/H13G.bundle/main/weights/part.bin',
      );

      final service = serviceOf(home, now: later);
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.done);
      expect(run.skippedInUse, 1);
      expect(run.usedBy, isEmpty);
      expect(
        File('${fresh.path}/H13G.bundle/main/model.bin').existsSync(),
        isTrue,
      );
      expect(old.existsSync(), isFalse);
    });

    test('a copy that is written to between the look and the deleting '
        'stays', () async {
      final home = tempHome();
      final copy = copyIn(home, number: 501);
      final other = copyIn(home, number: 502);
      final service = serviceOf(
        home,
        now: later,
        // After the copies were looked at, right before the deleting.
        lsof: () async {
          writeAt(later(), '${copy.path}/H13G.bundle/main/model.bin');
          return const [];
        },
      );
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.done);
      expect(run.leftBehind, 1);
      expect(run.leftReasons, {'busy'});
      expect(
        File('${copy.path}/H13G.bundle/main/weights/part.bin').existsSync(),
        isTrue,
      );
      expect(other.existsSync(), isFalse);
    });

    test('a copy that is finished between the look and the deleting is a '
        'model, and stays', () async {
      final home = tempHome();
      final copy = copyIn(home);
      final model = Directory(
        copy.path.replaceFirst(RegExp(r'\.tmp\.\d+\.bundle$'), '.bundle'),
      );
      final service = serviceOf(
        home,
        now: later,
        lsof: () async {
          copy.renameSync(model.path);
          return const [];
        },
      );
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.done);
      expect(run.deletedFiles, 0);
      expect(run.leftBehind, 0);
      expect(
        File('${model.path}/H13G.bundle/main/model.bin').existsSync(),
        isTrue,
      );
    });

    test('a link in the place of a copy, or of any folder on the way, stops '
        'everything', () async {
      final traps = <String, void Function(Directory home)>{
        'a copy': (home) => Link(
          '${cacheOf(home)}/24D70/${hash(1)}/${hash(7)}.tmp.9.bundle',
        ).createSync('${home.path}/precious'),
        'the folder of a model': (home) => Link(
          '${cacheOf(home)}/24D70/${hash(5)}',
        ).createSync('${home.path}/precious'),
        'the folder of a build': (home) =>
            Link('${cacheOf(home)}/24A335').createSync('${home.path}/precious'),
        'the cache itself': (home) {
          Directory(cacheOf(home)).renameSync('${home.path}/moved');
          Link(cacheOf(home)).createSync('${home.path}/moved');
        },
        'a folder above it': (home) {
          final containers = '${home.path}/Library/Containers';
          Directory(containers).renameSync('${home.path}/moved');
          Link(containers).createSync('${home.path}/moved');
        },
      };
      for (final MapEntry(key: where, value: trap) in traps.entries) {
        final home = tempHome();
        final copy = copyIn(home);
        // What a link may lead to: it has the names the entry looks for.
        final precious = fileOf(
          '${home.path}/precious/${hash(5)}/${hash(6)}.tmp.1.bundle/data.bin',
        );
        fileOf('${home.path}/precious/${hash(6)}.tmp.1.bundle/data.bin');
        fileOf('${home.path}/precious/data.bin');
        trap(home);

        final service = serviceOf(home, now: later);
        final run = await finished(service.startClear(id));
        expect(run.phase, ClearPhase.refused, reason: where);
        expect(run.trouble, ClearTrouble.unsafePath, reason: where);
        expect(run.deletedFiles, 0, reason: where);
        expect(precious.existsSync(), isTrue, reason: where);
        // Not even the real copy beside the link is touched.
        expect(
          File('${copy.path}/H13G.bundle/main/weights/part.bin').existsSync(),
          isTrue,
          reason: where,
        );
      }
    });

    test('a cache that may not be read refuses, and nothing is '
        'touched', () async {
      final home = tempHome();
      final copy = copyIn(home);
      Process.runSync('/bin/chmod', ['000', cacheOf(home)]);
      final service = serviceOf(home, now: later);
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unreadable);
      // The app opens no folder for itself that macOS or its owner closed.
      expect(lstatPath(cacheOf(home))!.mode & 0x1FF, 0);
      Process.runSync('/bin/chmod', ['700', cacheOf(home)]);
      expect(
        File('${copy.path}/H13G.bundle/main/model.bin').existsSync(),
        isTrue,
      );
    });

    test('without knowing what is in use nothing is cleared', () async {
      final home = tempHome();
      final copy = copyIn(home);
      final service = serviceOf(home, now: later, lsof: () async => null);
      final run = await finished(service.startClear(id));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.checkFailed);
      expect(copy.existsSync(), isTrue);
    });

    test('no cache and no copies are fine', () async {
      final empty = tempHome();
      final onlyModels = tempHome();
      final model = modelIn(onlyModels);
      for (final home in [empty, onlyModels]) {
        final run = await finished(serviceOf(home, now: later).startClear(id));
        expect(run.phase, ClearPhase.done);
        expect(run.deletedFiles, 0);
      }
      expect(model.existsSync(), isTrue);
    });
  });
}
