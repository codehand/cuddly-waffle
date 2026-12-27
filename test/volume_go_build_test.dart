import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'volume_more_places_test.dart' show allocatedIn;
import 'volume_service_test.dart'
    show fileOf, finished, idle, measured, serviceOf, tempHome;

/// The build cache of Go (issue #29), in a made-up home folder.
///
/// `~/Library/Caches/go-build` is not only what Go built. In `fuzz` Go keeps
/// the inputs that fuzzing found, and no build brings those back: Go's own
/// `go clean -cache` leaves them, and `go clean -fuzzcache` is a command of
/// its own. So the row is what `go clean -cache` removes, the folders called
/// by exactly two hexadecimal digits, and every other name stays. The names
/// here are those of Go's own code, from version 1.10 to 1.28.
const String goBuild = 'go-build';

String folderOf(Directory home) => '${home.path}/Library/Caches/go-build';

/// The checksum of an entry in the folder [name] of the cache: 64
/// hexadecimal digits, of which the first two are the name of the folder.
String sumIn(String name, [String rest = '5e']) => '$name${rest * 31}';

/// The program that `go tool` built and keeps in the folder [name].
String toolIn(Directory home, String name) =>
    '${folderOf(home)}/$name/${sumIn(name, '7c')}-d/stringer';

/// One of the 256 folders of the cache as Go fills it: what an action led
/// to, what it made, and a program that `go run` or `go tool` built, which
/// Go keeps in a folder of its own since version 1.24.
Directory cacheIn(Directory home, String name) {
  final folder = '${folderOf(home)}/$name';
  fileOf('$folder/${sumIn(name)}-a', size: 175);
  fileOf('$folder/${sumIn(name)}-d', size: 1 << 20);
  fileOf(toolIn(home, name), size: 8192);
  return Directory(folder);
}

/// One of them as Go makes it at every run, before anything is in it.
Directory emptyIn(Directory home, String name) =>
    Directory('${folderOf(home)}/$name')..createSync(recursive: true);

/// Two hexadecimal digits for every number from 0 to 255, as Go names the
/// folders of its cache: `fmt.Sprintf("%02x", i)`.
final List<String> allNames = [
  for (var number = 0; number < 256; number++)
    number.toRadixString(16).padLeft(2, '0'),
];

/// Such names that [putOthers] gives to something that is no folder of the
/// cache: a folder in capital letters, which is the same name to the disk of
/// a Mac, a file and a link.
const Set<String> takenNames = {'ab', 'c4', 'd9'};

/// What else lies in the folder, as files with their content, by their path
/// in it. None of it is the build cache, whatever it is called.
const Map<String, String> otherFiles = {
  // The inputs that fuzzing found, by package and by test.
  'fuzz/example.com/parser/FuzzParse/0a1b2c3d4e5f6071':
      'go test fuzz v1\n[]byte("{\\x00")\n',
  'fuzz/example.com/parser/FuzzParse/9f8e7d6c5b4a3921':
      'go test fuzz v1\n[]byte("[[[[")\n',
  'fuzz/example.com/codec/FuzzDecode/1122334455667788':
      'go test fuzz v1\nint64(-1)\n',
  // What Go keeps for itself beside the cache.
  'README': 'This directory holds cached build artifacts.\n',
  'trim.txt': '1798329600',
  'testexpire.txt': '1798329600000000000\n',
  // From Go 1.28 on: how large the cache is thought to be, and what was
  // trimmed when.
  'size.txt': 'base 0\nestimated 67108864\n',
  'cache.log': '2026/12/26 09:00:00 go1.28rc1: trim: 24h trigger\n',
  'cache.1.log': '2026/12/01 09:00:00 go1.28rc1: clean -cache\n',
  // What Go 1.10 to 1.12 wrote of every use of the cache.
  'log.txt': '1545000000 miss 0a1b\n',
  // Names nobody knows, some nearly those of a folder of the cache: one
  // digit, three digits, not hexadecimal, in capital letters, with more.
  '0/keep': 'one digit',
  'f/keep': 'one digit',
  '000/keep': 'three digits',
  'abc/keep': 'three digits',
  '0a1/keep': 'three digits',
  '0g/keep': 'no hexadecimal digit',
  'zz/keep': 'no hexadecimal digits',
  '0x/keep': 'no number at all',
  'AB/keep': 'in capital letters',
  '7f.bak/keep': 'kept on purpose',
  '7f-old/keep': 'kept on purpose',
  ' 7f/keep': 'with a space before',
  'notes/todo.txt': 'mine',
  // A file with the name of a folder of the cache.
  'c4': 'a file, not a folder',
};

/// Puts [otherFiles] into the folder, and a link that has the name of a
/// folder of the cache.
void putOthers(Directory home) {
  final folder = folderOf(home);
  otherFiles.forEach(
    (name, text) => File('$folder/$name')
      ..createSync(recursive: true)
      ..writeAsStringSync(text),
  );
  fileOf('${home.path}/elsewhere/cache/${sumIn('d9')}-d');
  Link('$folder/d9').createSync('${home.path}/elsewhere/cache');
}

/// Fails unless everything [putOthers] made is still there as it was.
void expectOthers(Directory home, {String? reason}) {
  final folder = folderOf(home);
  otherFiles.forEach((name, text) {
    final file = File('$folder/$name');
    expect(file.existsSync(), isTrue, reason: '$name ${reason ?? ''}');
    expect(file.readAsStringSync(), text, reason: '$name ${reason ?? ''}');
  });
  expect(
    FileSystemEntity.typeSync('$folder/d9', followLinks: false),
    FileSystemEntityType.link,
    reason: reason,
  );
  expect(
    File('${home.path}/elsewhere/cache/${sumIn('d9')}-d').existsSync(),
    isTrue,
    reason: reason,
  );
}

/// The names directly in the folder, sorted.
List<String> namesIn(Directory home) => [
  for (final inside in Directory(folderOf(home)).listSync(followLinks: false))
    inside.path.substring(inside.path.lastIndexOf('/') + 1),
]..sort();

/// What [putOthers] leaves directly in the folder, sorted.
List<String> get otherNames =>
    {for (final name in otherFiles.keys) name.split('/').first, 'd9'}.toList()
      ..sort();

void main() {
  group('measuring and clearing', () {
    test('the folders of the build cache are counted and go, and nothing '
        'else in the folder is counted or touched', () async {
      final home = tempHome();
      putOthers(home);
      // All of them, as Go makes them at every run: some filled, most empty.
      const filled = {'00', '0a', '5e', '7f', 'a0', 'c5', 'fe', 'ff'};
      final caches = [
        for (final name in allNames)
          if (!takenNames.contains(name))
            filled.contains(name) ? cacheIn(home, name) : emptyIn(home, name),
      ];
      expect(caches, hasLength(253));
      final service = serviceOf(home);
      await measured(service);
      expect(
        service.measurement!.bytes[goBuild],
        caches.fold<int>(0, (sum, folder) => sum + allocatedIn(folder.path)),
        reason: 'only the folders of the cache are counted',
      );
      expect(service.measurement!.unreadable, isEmpty);

      final run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.leftBehind, 0, reason: '${run.leftReasons}');
      for (final folder in caches) {
        expect(folder.existsSync(), isFalse, reason: folder.path);
      }
      expectOthers(home);
      // Nothing but what was no build cache is left, and all of that is.
      expect(namesIn(home), otherNames);

      // Measured again after the clearing: there is no row any more.
      await idle(service);
      expect(service.measurement!.bytes.containsKey(goBuild), isFalse);
    });

    test('with only the inputs of fuzzing in the folder nothing is counted '
        'and there is no row, and a clearing asked for all the same changes '
        'nothing', () async {
      // Only fuzz, and then fuzz with everything else that is no cache.
      for (final isOnlyFuzz in [true, false]) {
        final home = tempHome();
        putOthers(home);
        if (isOnlyFuzz) {
          for (final name in namesIn(home)) {
            if (name == 'fuzz') continue;
            final path = '${folderOf(home)}/$name';
            if (FileSystemEntity.isLinkSync(path)) {
              Link(path).deleteSync();
            } else {
              File(path).deleteSync(recursive: true);
            }
          }
          expect(namesIn(home), ['fuzz']);
        }
        final inputs = [
          for (final name in otherFiles.keys)
            if (name.startsWith('fuzz/')) File('${folderOf(home)}/$name'),
        ];
        expect(inputs, hasLength(3));
        final reason = 'only fuzz: $isOnlyFuzz';

        final service = serviceOf(home);
        await measured(service);
        final measurement = service.measurement!;
        expect(measurement.bytes.containsKey(goBuild), isFalse, reason: reason);
        expect(measurement.unreadable, isEmpty, reason: reason);
        expect(measurement.shown(VolumeGroup.clearNow), isEmpty);
        expect(measurement.clearableBytes, 0, reason: reason);

        final run = await finished(service.startClear(goBuild));
        expect(run.phase, ClearPhase.done, reason: reason);
        expect(run.deletedFiles, 0, reason: reason);
        for (final input in inputs) {
          expect(input.existsSync(), isTrue, reason: '${input.path} $reason');
          expect(
            input.readAsStringSync(),
            otherFiles[input.path.substring(folderOf(home).length + 1)],
            reason: reason,
          );
        }
        if (!isOnlyFuzz) {
          expectOthers(home);
          expect(namesIn(home), otherNames);
        } else {
          expect(namesIn(home), ['fuzz']);
        }
      }

      // And without the folder at all.
      final bare = serviceOf(tempHome());
      await measured(bare);
      expect(bare.measurement!.bytes.containsKey(goBuild), isFalse);
      expect((await finished(bare.startClear(goBuild))).deletedFiles, 0);
    });

    test('the empty folders that Go makes at every run are no row, and go '
        'like the others', () async {
      final home = tempHome();
      putOthers(home);
      final empty = [
        for (final name in allNames)
          if (!takenNames.contains(name)) emptyIn(home, name),
      ];
      final service = serviceOf(home);
      await measured(service);
      final measurement = service.measurement!;
      expect(
        measurement.bytes[goBuild],
        empty.fold<int>(0, (sum, folder) => sum + allocatedIn(folder.path)),
      );
      expect(measurement.bytes[goBuild], lessThan(shownThreshold));
      expect(measurement.shown(VolumeGroup.clearNow), isEmpty);
      expect(measurement.clearableBytes, 0);

      final run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.leftBehind, 0);
      expectOthers(home);
      expect(namesIn(home), otherNames);
    });

    test('what is there is decided when the clearing begins: inputs of '
        'fuzzing that appeared after the measuring stay, a folder of the '
        'cache that did goes', () async {
      final home = tempHome();
      final first = cacheIn(home, '0a');
      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes[goBuild], allocatedIn(first.path));

      // Since then somebody ran a fuzz test, and built something else.
      putOthers(home);
      final second = cacheIn(home, 'f3');
      final run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.leftBehind, 0);
      expect(first.existsSync(), isFalse);
      expect(second.existsSync(), isFalse);
      expectOthers(home);
      expect(namesIn(home), otherNames);
    });

    test('something with such a name that is no real folder is left alone '
        'and not counted: a file, a link, a link to nowhere', () async {
      final home = tempHome();
      final folder = folderOf(home);
      final real = cacheIn(home, '0a');
      // Somebody moved a part of the cache to another disk and left a link.
      final moved = fileOf('${home.path}/moved/ab/${sumIn('ab')}-d');
      Link('$folder/ab').createSync('${home.path}/moved/ab');
      Link('$folder/cd').createSync('/Volumes/not-connected/go-build/cd');
      final file = fileOf('$folder/ef', size: 1 << 20);

      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes[goBuild], allocatedIn(real.path));
      final run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.leftBehind, 0);
      expect(real.existsSync(), isFalse);
      expect(moved.existsSync(), isTrue);
      expect(file.existsSync(), isTrue);
      expect(namesIn(home), ['ab', 'cd', 'ef']);
      for (final name in ['ab', 'cd']) {
        expect(
          FileSystemEntity.typeSync('$folder/$name', followLinks: false),
          FileSystemEntityType.link,
          reason: 'not even the link is taken away',
        );
      }
    });

    test('a folder of the cache that became a link after the clearing looked '
        'is left alone by the deleting', () async {
      final home = tempHome();
      final kept = fileOf('${home.path}/moved/ab/${sumIn('ab')}-d');
      Directory(folderOf(home)).createSync(recursive: true);
      Link('${folderOf(home)}/ab').createSync('${home.path}/moved/ab');
      final port = ReceivePort();
      final done = port.firstWhere(
        (message) => message is Map && message['done'] != null,
      );
      final folders = entryOf(goBuild)!.downloads!;
      await clearIsolate((
        port.sendPort,
        home.path,
        [(relative: '${folders.parent}/ab', removeRoot: true)],
        null,
        const <String>[],
        // Go has no file that goes before the others.
        [?folders.marker],
      ));
      final result = (await done as Map)['done'] as Map;
      port.close();
      expect(result['files'], 0);
      expect(result['left'], 1);
      expect(result['reasons'], ['unsafe']);
      expect(kept.existsSync(), isTrue);
      expect(Link('${folderOf(home)}/ab').existsSync(), isTrue);
    });

    test('a file that will not go is reported and stays with its folder, '
        'the rest goes', () async {
      final home = tempHome();
      final stuck = cacheIn(home, '0a');
      Process.runSync('/usr/bin/chflags', ['uchg', toolIn(home, '0a')]);
      final other = cacheIn(home, 'f3');
      putOthers(home);

      final service = serviceOf(home);
      final run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.done);
      expect(run.leftBehind, 1);
      expect(run.leftReasons, contains('permission'));
      expect(File(toolIn(home, '0a')).existsSync(), isTrue);
      expect(File('${stuck.path}/${sumIn('0a')}-d').existsSync(), isFalse);
      expect(other.existsSync(), isFalse);
      expectOthers(home);
    });
  });

  group('the folder the cache lies in', () {
    test('as a link, or behind one, or as a file: nothing is counted, and '
        'the clearing is refused', () async {
      // The folder of Go's cache is a link to another place.
      var home = tempHome();
      var kept = fileOf('${home.path}/elsewhere/0a/${sumIn('0a')}-d');
      Directory('${home.path}/Library/Caches').createSync(recursive: true);
      Link(folderOf(home)).createSync('${home.path}/elsewhere');
      var service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(goBuild), isFalse);
      expect(service.measurement!.unreadable, isEmpty);
      var run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(kept.existsSync(), isTrue);
      expect(Link(folderOf(home)).existsSync(), isTrue);

      // A link on the way to it.
      home = tempHome();
      kept = fileOf('${home.path}/elsewhere/go-build/0a/${sumIn('0a')}-d');
      Directory('${home.path}/Library').createSync();
      Link('${home.path}/Library/Caches').createSync('${home.path}/elsewhere');
      service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(goBuild), isFalse);
      run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(kept.existsSync(), isTrue);

      // A file in its place.
      home = tempHome();
      final file = fileOf(folderOf(home));
      service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(goBuild), isFalse);
      run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(file.existsSync(), isTrue);
    });

    test('when it may not be listed, the row says so instead of a size, and '
        'nothing is cleared', () async {
      final home = tempHome();
      final cache = cacheIn(home, '0a');
      putOthers(home);
      final entry = entryOf(goBuild)!;
      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes[goBuild], greaterThan(0));

      Process.runSync('/bin/chmod', ['000', folderOf(home)]);
      service.remeasure();
      await idle(service);
      final measurement = service.measurement!;
      expect(measurement.unreadable, {goBuild});
      expect(
        measurement.bytes.containsKey(goBuild),
        isFalse,
        reason: 'not known is not nothing, and no number either',
      );
      expect(measurement.shown(VolumeGroup.clearNow), [entry]);
      expect(measurement.clearableBytes, 0);
      final run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unreadable);

      Process.runSync('/bin/chmod', ['755', folderOf(home)]);
      expect(cache.existsSync(), isTrue);
      expectOthers(home);
      service.remeasure();
      await idle(service);
      expect(service.measurement!.unreadable, isEmpty);
      expect(service.measurement!.bytes[goBuild], allocatedIn(cache.path));
    });
  });

  group('programs that use it', () {
    test('a program that was started from the cache, or works in it, keeps '
        'all of it, with the real lsof and ps', () async {
      for (final isStartedFromIt in [true, false]) {
        final home = tempHome();
        final used = cacheIn(home, '0a');
        final other = cacheIn(home, 'f3');
        putOthers(home);
        // What go tool built runs from the cache itself.
        final tool = toolIn(home, '0a');
        final process = isStartedFromIt
            ? await Process.start('/usr/bin/perl', ['-e', 'sleep 60', tool])
            : await Process.start('/bin/sleep', [
                '60',
              ], workingDirectory: used.path);
        addTearDown(process.kill);
        final service = serviceOf(home, realTools: true);
        final run = await finished(service.startClear(goBuild));
        final reason = 'started from it: $isStartedFromIt';
        expect(run.phase, ClearPhase.inUse, reason: reason);
        expect(
          run.usedBy.single,
          contains(isStartedFromIt ? 'perl' : 'sleep'),
          reason: reason,
        );
        // The cache is cleared as a whole or not at all.
        expect(File(tool).existsSync(), isTrue, reason: reason);
        expect(
          File('${used.path}/${sumIn('0a')}-a').existsSync(),
          isTrue,
          reason: reason,
        );
        expect(other.existsSync(), isTrue, reason: reason);
        expectOthers(home, reason: reason);
        process.kill();
      }
    });

    test('whoever uses anything in the folder keeps the cache, as before: a '
        'fuzz test that runs, and a go command that holds a file of its '
        'own', () async {
      for (final isFuzzing in [true, false]) {
        final home = tempHome();
        final cache = cacheIn(home, '0a');
        putOthers(home);
        final folder = folderOf(home);
        final service = serviceOf(
          home,
          lsof: () async => [
            if (isFuzzing)
              const OpenFile(
                pid: 4100,
                command: 'parser.test',
                path: '/dev/null',
              )
            else
              OpenFile(pid: 4100, command: 'go', path: '$folder/trim.txt'),
          ],
          // A fuzz test as go test starts it, with the place of its inputs.
          processes: (_) async => [
            ProcessLine(
              pid: 4100,
              line: isFuzzing
                  ? '/private/var/folders/zz/T/go-build1/b001/parser.test '
                        '-test.fuzzcachedir=$folder/fuzz/example.com/parser '
                        '-test.fuzz=FuzzParse -test.timeout=0'
                  : 'go build ./...',
            ),
          ],
          // Whatever really runs under this number on the Mac of the test.
          executable: (_) => null,
        );
        final run = await finished(service.startClear(goBuild));
        final reason = 'fuzzing: $isFuzzing';
        expect(run.phase, ClearPhase.inUse, reason: reason);
        expect(run.usedBy, [isFuzzing ? 'parser.test' : 'go'], reason: reason);
        expect(
          File('${cache.path}/${sumIn('0a')}-d').existsSync(),
          isTrue,
          reason: reason,
        );
        expectOthers(home, reason: reason);
      }
    });

    test('a program that uses a folder beside it keeps nothing', () async {
      final home = tempHome();
      final cache = cacheIn(home, '0a');
      putOthers(home);
      final beside = '${home.path}/Library/Caches/go-build-old/0a/keep';
      final service = serviceOf(
        home,
        lsof: () async => [OpenFile(pid: 4100, command: 'gopls', path: beside)],
        processes: (_) async => [
          ProcessLine(pid: 4100, line: 'gopls -cache=${folderOf(home)}-old'),
        ],
        executable: (_) => null,
      );
      final run = await finished(service.startClear(goBuild));
      expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
      expect(cache.existsSync(), isFalse);
      expectOthers(home);
    });

    test('without knowing what is open or what runs, nothing is cleared, '
        'and nothing on a build that may only look', () async {
      for (final isWithoutLsof in [true, false]) {
        final home = tempHome();
        final cache = cacheIn(home, '0a');
        final service = isWithoutLsof
            ? serviceOf(home, lsof: () async => null)
            : serviceOf(home, processes: (_) async => null);
        final run = await finished(service.startClear(goBuild));
        expect(run.phase, ClearPhase.refused);
        expect(run.trouble, ClearTrouble.checkFailed);
        expect(File('${cache.path}/${sumIn('0a')}-a').existsSync(), isTrue);
      }
      final home = tempHome();
      final cache = cacheIn(home, '0a');
      final service = serviceOf(home, clearingEnabled: false);
      expect(() => service.startClear(goBuild), throwsStateError);
      expect(File('${cache.path}/${sumIn('0a')}-a').existsSync(), isTrue);
    });
  });
}
