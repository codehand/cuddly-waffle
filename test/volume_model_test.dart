import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/docker_model.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';

void main() {
  group('the catalog itself', () {
    // Folders directly under home that only hold caches; an entry whose
    // path begins anywhere else has no business in the catalog.
    const allowedTops = {
      'Library',
      'go',
      '.gradle',
      '.npm',
      '.cache',
      '.bun',
      '.android',
    };

    // What macOS protects or what holds the owner's own files; reading any
    // of these would prompt or worse, so no entry may even point near them.
    const protected = [
      'Desktop',
      'Documents',
      'Downloads',
      'Pictures',
      'Movies',
      'Music',
      'Public',
      '.Trash',
      'Library/Containers',
      'Library/Group Containers',
      'Library/Mail',
      'Library/Messages',
      'Library/Safari',
      'Library/Mobile Documents',
      'Library/CloudStorage',
    ];

    // The one place in the container of another program, in full: the cache
    // of compiled models that the photo analysis of macOS keeps, which holds
    // no photos and no documents. macOS may ask the owner before the app
    // reads it. Whatever else points into a protected folder still fails.
    const allowedInProtected = {
      'photo-analysis':
          'Library/Containers/com.apple.mediaanalysisd/Data/Library/Caches'
          '/com.apple.mediaanalysisd/com.apple.e5rt.e5bundlecache',
    };

    test('every path stays inside home, below a cache place, and never in '
        'a protected folder', () {
      for (final entry in volumeCatalog) {
        final paths = [
          ...entry.paths,
          if (entry.patternParent case final parent?) '$parent/x.ShipIt',
          if (entry.nested case final nested?) nested.root,
        ];
        if (entry.isDocker) {
          expect(paths, isEmpty, reason: 'docker is numbers only');
          continue;
        }
        expect(paths, isNotEmpty, reason: '${entry.id} has nowhere to look');
        for (final path in paths) {
          final segments = path.split('/');
          expect(path.startsWith('/'), isFalse, reason: '${entry.id}: $path');
          expect(
            segments.any((s) => s.isEmpty || s == '.' || s == '..'),
            isFalse,
            reason: '${entry.id}: $path must not wander',
          );
          expect(
            segments.length,
            greaterThanOrEqualTo(2),
            reason:
                '${entry.id}: $path points at home itself or a whole '
                'folder directly under it',
          );
          expect(
            allowedTops,
            contains(segments.first),
            reason: '${entry.id}: $path begins outside every cache place',
          );
          if (path == allowedInProtected[entry.id]) continue;
          for (final bad in protected) {
            expect(
              path == bad || path.startsWith('$bad/'),
              isFalse,
              reason: '${entry.id}: $path lies in protected $bad',
            );
          }
        }
      }
    });

    test('the one protected place belongs to the entry that names it, and '
        'only what was left unfinished there', () {
      for (final entry in volumeCatalog) {
        final nested = entry.nested;
        expect(
          nested?.root,
          allowedInProtected[entry.id],
          reason: '${entry.id}: only this entry may look below a fixed folder',
        );
        if (nested == null) continue;
        expect(entry.group, VolumeGroup.clearNow);
        expect(entry.paths, isEmpty, reason: 'never the folder as a whole');
        expect(entry.patternParent, isNull);
        expect(entry.perChild, isFalse);
        expect(
          nested.quietFor,
          greaterThanOrEqualTo(const Duration(minutes: 5)),
        );
        // Every step is a whole name, never a piece of one or a way out.
        expect(
          nested.steps,
          hasLength('/'.allMatches(nested.shown).length + 1),
        );
        for (final step in nested.steps) {
          expect(step, startsWith('^'));
          expect(step, endsWith(r'$'));
          for (final name in ['', '.', '..', 'a/b', '../x', 'a\nb', '*']) {
            expect(
              RegExp(step).hasMatch(name),
              isFalse,
              reason: '$step: $name',
            );
          }
        }
      }

      final steps = [
        for (final step in entryOf('photo-analysis')!.nested!.steps)
          RegExp(step),
      ];
      final hash = 'A1B2C3D4' * 8;
      for (final build in ['24D70', '23H124', '24A335', '25A5279m']) {
        expect(steps[0].hasMatch(build), isTrue, reason: build);
      }
      for (final build in ['24D70 ', 'Caches', '24d70', '.24D70', hash]) {
        expect(steps[0].hasMatch(build), isFalse, reason: build);
      }
      expect(steps[1].hasMatch(hash), isTrue);
      expect(steps[1].hasMatch(hash.toLowerCase()), isTrue);
      for (final folder in [
        '${hash}0',
        hash.substring(1),
        'G${hash.substring(1)}',
      ]) {
        expect(steps[1].hasMatch(folder), isFalse, reason: folder);
      }
      for (final copy in ['$hash.tmp.1.bundle', '$hash.tmp.90210.bundle']) {
        expect(steps[2].hasMatch(copy), isTrue, reason: copy);
      }
      for (final kept in [
        // The finished model, and the file beside it.
        '$hash.bundle',
        'model.milhash',
        // Near misses.
        '$hash.tmp.bundle',
        '$hash.tmp..bundle',
        '$hash.tmp.1.bundle.bak',
        '$hash.tmp.1.bundle ',
        '$hash.tmp.1.bundle\n',
        '$hash.tmp.1x.bundle',
        '$hash.tmp.-1.bundle',
        '$hash.TMP.1.bundle',
        '${hash.substring(1)}.tmp.1.bundle',
        'x$hash.tmp.1.bundle',
        '.tmp.1.bundle',
        '$hash.tmp.1',
        hash,
      ]) {
        expect(steps[2].hasMatch(kept), isFalse, reason: kept);
      }
    });

    test('ids are unique and findable', () {
      final ids = [for (final entry in volumeCatalog) entry.id];
      expect(ids.toSet().length, ids.length);
      for (final id in ids) {
        expect(entryOf(id)!.id, id);
      }
      expect(entryOf('nope'), isNull);
    });

    test('every entry has its words', () {
      for (final entry in volumeCatalog) {
        expect(
          VolumeStrings.name(entry.id),
          isNot(entry.id),
          reason: '${entry.id} needs a name in plain words',
        );
        expect(
          VolumeStrings.consequence(entry.id),
          isNotEmpty,
          reason: '${entry.id} needs its consequence spelled out',
        );
        expect(VolumeStrings.place(entry), isNotEmpty);
      }
      // The place says which folders go, not the whole cache.
      expect(
        VolumeStrings.place(entryOf('photo-analysis')!),
        allOf(
          startsWith('~/Library/Containers/com.apple.mediaanalysisd/'),
          endsWith('/com.apple.e5rt.e5bundlecache/*/*/*.tmp.*.bundle'),
        ),
      );
    });

    test(
      'inside a sentence a name has no capital, unless it is a real name',
      () {
        expect(
          VolumeStrings.clearButtonLabel('go-build'),
          startsWith('Dọn bộ '),
        );
        expect(
          VolumeStrings.openInFinderLabel('android-avd'),
          'Mở máy ảo Android trong Finder',
        );
        for (final entry in volumeCatalog) {
          final name = VolumeStrings.nameInSentence(entry.id);
          expect(
            name == name.substring(0, 1).toLowerCase() + name.substring(1),
            !entry.isDocker,
            reason: name,
          );
          // Only the first letter: "Go", "Claude" and "Codex" stay.
          expect(name.substring(1), VolumeStrings.name(entry.id).substring(1));
          expect(
            VolumeStrings.dialogTitle(entry.id, isAsking: true),
            matches(RegExp(entry.isDocker ? r'\?$' : r'^Dọn [^A-ZĐ].*\?$')),
          );
        }
      },
    );

    test('a pattern comes with its suffix', () {
      for (final entry in volumeCatalog) {
        expect(
          entry.patternParent == null,
          entry.patternSuffix == null,
          reason: entry.id,
        );
      }
    });

    test('playwright is clearable, and its words stay honest about the '
        'install step', () {
      final entry = entryOf('playwright')!;
      expect(entry.group, VolumeGroup.clearNow);
      expect(
        VolumeStrings.consequence('playwright'),
        contains('npx playwright install'),
        reason: 'reinstalling is not always automatic, and the text says so',
      );
    });
  });

  group('df', () {
    test('reads total and free of the data volume', () {
      const output = '''
Filesystem    1024-blocks      Used Available Capacity iused ifree %iused  Mounted on
/dev/disk3s5    482797904 448000000  20000000    96%  600000 4294367295    0%   /System/Volumes/Data
''';
      final disk = parseDfOutput(output)!;
      expect(disk.total, 482797904 * 1024);
      expect(disk.free, 20000000 * 1024);
    });

    test('nonsense is null, not a guess', () {
      expect(parseDfOutput(''), isNull);
      expect(parseDfOutput('Filesystem\n/dev/disk3s5 what no'), isNull);
    });
  });

  group('lsof', () {
    const output = '''
p123
cgradle daemon
n/Users/x/.gradle/caches/a.jar
n/Users/x/.gradle/caches/b.jar
p456
cnode
ncwd-irrelevant
n/Users/x/.npm/_npx/abc/node_modules/.bin/thing
p789
c
n/Users/x/.gradle/caches
''';

    test('knows which programs hold what', () {
      final open = parseLsofOutput(output);
      expect(open, hasLength(5));
      expect(namesOf(pidsUsing(open, '/Users/x/.gradle/caches'), open), [
        'gradle daemon',
        'pid 789',
      ]);
      expect(namesOf(pidsUsing(open, '/Users/x/.npm/_npx/abc'), open), [
        'node',
      ]);
      expect(namesOf(pidsUsing(open, '/Users/x/.npm/_npx/zzz'), open), isEmpty);
      // A sibling whose name merely begins the same is another folder.
      expect(namesOf(pidsUsing(open, '/Users/x/.gradle/cach'), open), isEmpty);
    });

    test('a program without a name is called by its number', () {
      expect(
        VolumeStrings.inUse(['node', 'pid 789']),
        contains('node, tiến trình 789 đang'),
      );
      expect(VolumeStrings.inUse(['pid x']), contains('pid x đang'));
    });
  });

  group('what macOS itself runs', () {
    test('is told by where its executable lies', () {
      for (final executable in [
        '/System/Library/CoreServices/NotificationCenter.app/Contents/MacOS'
            '/NotificationCenter',
        '/System/Library/Frameworks/CoreServices.framework/Frameworks'
            '/Metadata.framework/Support/mds',
        '/usr/libexec/lsd',
      ]) {
        expect(isServiceOfMacOS(executable), isTrue, reason: executable);
      }
      for (final executable in [
        null,
        'NotificationCenter',
        '/Applications/NotificationCenter.app/Contents/MacOS'
            '/NotificationCenter',
        '/Users/x/System/Library/tool',
        '/System/Applications/TextEdit.app/Contents/MacOS/TextEdit',
        '/System/Library/Frameworks/Ruby.framework/Versions/2.6/usr/bin/ruby',
        '/bin/zsh',
        '/usr/bin/tail',
        '/usr/libexecutable',
      ]) {
        expect(isServiceOfMacOS(executable), isFalse, reason: '$executable');
      }
    });
  });

  group('programs started from a folder', () {
    const npx = '/Users/x/.npm/_npx';
    const open = [
      OpenFile(pid: 42, command: 'node', path: '/Users/x/project'),
      OpenFile(pid: 43, command: 'python3.12', path: '/'),
    ];

    test('are found by their command line, however little they keep open', () {
      final processes = parsePsOutput('''
    1 /sbin/launchd
   42 node $npx/abc/node_modules/.bin/server --token=secret
   43 $npx/def/bin/python -m thing
   44 $npx/def
''');
      expect(processes, hasLength(4));
      expect(namesOf(pidsStartedFrom(processes, '$npx/abc'), open), ['node']);
      // One without a name keeps its number; its command line stays unsaid.
      expect(namesOf(pidsStartedFrom(processes, '$npx/def'), open), [
        'python3.12',
        'pid 44',
      ]);
    });

    test('are found by the PATH that npx gave them', () {
      final processes = parsePsOutput(
        '  42 my-server PWD=/ PATH=$npx/abc/node_modules/.bin:/usr/bin HOME=/',
      );
      expect(namesOf(pidsStartedFrom(processes, '$npx/abc'), open), ['node']);
    });

    test('are not those of a folder whose name only begins the same', () {
      final processes = parsePsOutput(
        '42 node $npx/abcdef/x.js\n43 du $npx-old',
      );
      expect(namesOf(pidsStartedFrom(processes, '$npx/abc'), open), isEmpty);
      expect(namesOf(pidsStartedFrom(processes, npx), open), ['node']);
    });
  });

  group('a measurement', () {
    VolumeMeasurement sample() => VolumeMeasurement(
      at: DateTime(2026, 12, 23, 15, 5),
      diskTotal: 1000 * 1000 * 1000 * 1000,
      diskFree: 180 * 1000 * 1000 * 1000,
      bytes: {
        'go-build': 21400000000,
        'gradle': 9800000000,
        'pnpm': 20000000, // below the threshold
        'claude-vm': 6200000000,
      },
      unreadable: {'photo-analysis'},
      docker: const DockerUsage(
        unusedImages: 7600000000,
        danglingImages: 900000000,
        buildCache: 400000000,
        unusedVolumes: 2200000000,
        volumeCount: 9,
      ),
    );

    test('survives its file', () {
      final json = jsonDecode(jsonEncode(sample().toJson()));
      final read = VolumeMeasurement.fromJson(json as Map<String, dynamic>);
      expect(read.at, sample().at);
      expect(read.diskTotal, sample().diskTotal);
      expect(read.diskFree, sample().diskFree);
      expect(read.bytes, sample().bytes);
      expect(read.unreadable, sample().unreadable);
      expect(read.docker!.toJson(), sample().docker!.toJson());
    });

    test('a file from before folders could be unreadable is still read', () {
      final json = sample().toJson()..remove('unreadable');
      final read = VolumeMeasurement.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
      );
      expect(read.unreadable, isEmpty);
      expect(read.bytes, sample().bytes);
      // And one that has nothing unreadable does not mention it.
      expect(
        (sample()..unreadable.clear()).toJson().containsKey('unreadable'),
        isFalse,
      );
    });

    test('an id of another version is dropped, not kept around', () {
      final json = sample().toJson();
      (json['entries'] as Map<String, dynamic>)['of-the-future'] = 12345;
      json['unreadable'] = ['of-the-future', 'photo-analysis', 7];
      final read = VolumeMeasurement.fromJson(json);
      expect(read.bytes.containsKey('of-the-future'), isFalse);
      expect(read.unreadable, {'photo-analysis'});
    });

    test('clearable counts only what the buttons could free', () {
      // claude-vm needs a look first, pnpm is too small to show.
      expect(sample().clearableBytes, 21400000000 + 9800000000);
    });

    test('rows come largest first and small things stay away', () {
      final shown = (sample()..unreadable.clear()).shown(VolumeGroup.clearNow);
      expect([for (final entry in shown) entry.id], ['go-build', 'gradle']);
      final review = sample().shown(VolumeGroup.reviewFirst);
      expect([for (final entry in review) entry.id], ['docker', 'claude-vm']);
    });

    test('what could not be read has a row without a size, before the '
        'others', () {
      final measurement = sample();
      final shown = measurement.shown(VolumeGroup.clearNow);
      expect(
        [for (final entry in shown) entry.id],
        ['photo-analysis', 'go-build', 'gradle'],
        reason: 'nobody knows its size, so it may be the largest',
      );
      expect(measurement.sizeOf(shown.first), 0);
      expect(measurement.isUnreadable(shown.first), isTrue);
      expect(
        measurement.clearableBytes,
        21400000000 + 9800000000,
        reason: 'nothing is promised for it',
      );
      expect(
        VolumeStrings.rowLabel('photo-analysis', 0, isUnreadable: true),
        'Bản sao dở dang của phân tích ảnh macOS, macOS không cho đọc',
      );
      // Once it could be read it is a row like any other, by its size.
      measurement
        ..unreadable.clear()
        ..bytes['photo-analysis'] = 12000000000;
      expect(
        [for (final entry in measurement.shown(VolumeGroup.clearNow)) entry.id],
        ['go-build', 'photo-analysis', 'gradle'],
      );
      expect(
        measurement.clearableBytes,
        21400000000 + 12000000000 + 9800000000,
      );
    });

    test('the row of Docker counts what the tab can clear, never volumes', () {
      final measurement = sample();
      final docker = entryOf(VolumeEntry.dockerId)!;
      expect(measurement.sizeOf(docker), 7600000000 + 400000000);

      List<String> review(DockerUsage usage) {
        measurement.docker = usage;
        return [
          for (final entry in measurement.shown(VolumeGroup.reviewFirst))
            entry.id,
        ];
      }

      // Only volumes: worth a row in the place they give it, without a size.
      expect(
        review(
          const DockerUsage(
            unusedImages: 0,
            buildCache: 0,
            unusedVolumes: 9000000000,
            volumeCount: 4,
          ),
        ),
        ['docker', 'claude-vm'],
      );
      expect(measurement.sizeOf(docker), 0);
      expect(VolumeStrings.rowLabel(docker.id, 0), 'Docker');

      expect(
        review(
          const DockerUsage(
            unusedImages: 20000000,
            buildCache: 0,
            unusedVolumes: 20000000,
            volumeCount: 1,
          ),
        ),
        ['claude-vm'],
        reason: 'neither is worth a look',
      );
    });

    test('docker hides when its socket said nothing', () {
      final without = sample()..docker = null;
      expect(
        [for (final entry in without.shown(VolumeGroup.reviewFirst)) entry.id],
        ['claude-vm'],
      );
    });
  });

  group('lstat through ffi', () {
    test('agrees with the system about a real file', () async {
      final dir = Directory.systemTemp.createTempSync('volume_stat');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/a.bin')
        ..writeAsBytesSync(List.filled(5000, 7));
      final facts = lstatPath(file.path)!;
      expect(facts.size, 5000);
      expect(facts.isRegularFile, isTrue);
      expect(facts.isDirectory, isFalse);
      expect(facts.isLink, isFalse);
      expect(facts.hardLinks, 1);
      // Allocation is whole blocks, at least the data.
      expect(facts.allocatedBytes, greaterThanOrEqualTo(4096));
      expect(facts.allocatedBytes % 512, 0);
      final uid = int.parse(
        (await Process.run('/usr/bin/id', ['-u'])).stdout.toString().trim(),
      );
      expect(facts.ownerUid, uid);
      expect(currentUid(), uid);

      final linked = Link('${dir.path}/a.link')..createSync(file.path);
      final linkFacts = lstatPath(linked.path)!;
      expect(linkFacts.isLink, isTrue, reason: 'lstat never follows');
      expect(lstatPath('${dir.path}/nothing-here'), isNull);
      expect(lstatPath(dir.path)!.isDirectory, isTrue);
    });
  });
}
