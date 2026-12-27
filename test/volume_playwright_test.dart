import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'volume_more_places_test.dart' show allocatedIn;
import 'volume_service_test.dart'
    show fileOf, finished, idle, measured, serviceOf, tempHome;

/// The browsers of Playwright (issue #27), in a made-up home folder.
///
/// `~/Library/Caches/ms-playwright` is not only a cache. Playwright MCP and
/// `playwright-cli` keep browser profiles in it, with everything their owner
/// is logged in to, and `playwright install` does not bring those back. So
/// the row is only what that command downloads, by the names Playwright
/// gives its folders, and every other name stays. The names here are those
/// of Playwright's own code, from version 1.0 to 1.66.
const String playwright = 'playwright';

String folderOf(Directory home) => '${home.path}/Library/Caches/ms-playwright';

/// A download as `playwright install` leaves it: the browser, much smaller
/// than a real one, and the two files Playwright writes beside it.
Directory downloadIn(Directory home, String name) {
  final folder = '${folderOf(home)}/$name';
  fileOf('$folder/app/Browser.app/Contents/MacOS/browser', size: 1 << 20);
  fileOf('$folder/app/Browser.app/Contents/Resources/data.pak', size: 8192);
  fileOf('$folder/INSTALLATION_COMPLETE', size: 0);
  fileOf('$folder/DEPENDENCIES_VALIDATED', size: 0);
  return Directory(folder);
}

/// Every kind of download, as it is called on a Mac: by version 1.66, by
/// versions before it, and for a build that is kept for one older macOS.
const List<String> downloadNames = [
  'chromium-1260',
  'chromium_headless_shell-1260',
  'firefox-1589',
  'webkit-2413',
  'ffmpeg-1013',
  'android-1001',
  'winldd-1007',
  'chromium_tip_of_tree-1427',
  'chromium_tip_of_tree_headless_shell-1427',
  'firefox_beta-1512',
  'firefox_asan-1429',
  'firefox_stable-1234',
  'chromium_with_symbols-939194',
  'webkit_technology_preview-1433',
  // A second build of a kind, and the numbers of the first years.
  'chromium-1223',
  'chromium-844399',
  'webkit_mac14_arm64_special-2251',
  'webkit_mac10.15_special-1616',
  'ffmpeg_mac12_special-1010',
];

/// What else lies in the folder, as files with their content, by their path
/// in it. None of it is a download, whatever it is called.
const Map<String, String> otherFiles = {
  // The profiles of Playwright MCP, by every name it has given them.
  'mcp-chrome-profile/Default/Cookies': 'logged in',
  'mcp-chrome-profile/Default/Login Data': 'passwords',
  'mcp-chromium-profile/Default/Cookies': 'logged in',
  'mcp-msedge-profile/Default/Cookies': 'logged in',
  'mcp-chrome/Default/Cookies': 'logged in',
  'mcp-chrome-1a2b3c4/Default/Cookies': 'logged in',
  // Seven letters and digits of a checksum, which can be digits only.
  'mcp-chrome-1234567/Default/Cookies': 'logged in',
  'mcp-firefox-1589/cookies.sqlite': 'logged in',
  // The profiles of playwright-cli, and what it notes beside them.
  'daemon/0a1b2c3d4e5f6071/ud-default-chrome/Default/Cookies': 'logged in',
  'daemon/0a1b2c3d4e5f6071/default.session': 'a session',
  // What Playwright keeps for itself.
  'b/browser@0a1b2c3d': 'a running browser',
  '.links/da39a3ee5e6b4b0d3255bfef95601890afd80709': '/opt/shop/node_modules',
  '.settings/trace-viewer.json': '{}',
  // Names nobody knows, some nearly those of a download.
  'notes-2026/todo.txt': 'mine',
  'chromium-profile/Default/Cookies': 'logged in',
  'chromium-1260-backup/keep': 'kept on purpose',
  'Chromium-1261/keep': 'in other letters',
  'chromium_headless_shell-1148.partial/keep': 'half a download',
  'webkit-mac10.14-special-1443/keep': 'as version 1.10 alone wrote it',
  'webkit_linux_special-2092/keep': 'no build for a Mac',
  // Files in the folder itself, one with the name of a download.
  'firefox-1466': 'a file, not a folder',
  'chromium-1260.zip': 'an archive',
};

/// Puts [otherFiles] into the folder, with a folder that Playwright makes
/// while it installs and a link that has the name of a download.
void putOthers(Directory home) {
  final folder = folderOf(home);
  otherFiles.forEach(
    (name, text) => File('$folder/$name')
      ..createSync(recursive: true)
      ..writeAsStringSync(text),
  );
  Directory('$folder/__dirlock').createSync(recursive: true);
  fileOf('${home.path}/elsewhere/webkit/pw_run.sh');
  Link('$folder/webkit-2100').createSync('${home.path}/elsewhere/webkit');
}

/// Fails unless everything [putOthers] made is still there as it was.
void expectOthers(Directory home, {String? reason}) {
  final folder = folderOf(home);
  otherFiles.forEach((name, text) {
    final file = File('$folder/$name');
    expect(file.existsSync(), isTrue, reason: '$name ${reason ?? ''}');
    expect(file.readAsStringSync(), text, reason: '$name ${reason ?? ''}');
  });
  expect(Directory('$folder/__dirlock').existsSync(), isTrue, reason: reason);
  expect(
    FileSystemEntity.typeSync('$folder/webkit-2100', followLinks: false),
    FileSystemEntityType.link,
    reason: reason,
  );
  expect(
    File('${home.path}/elsewhere/webkit/pw_run.sh').existsSync(),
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
List<String> get otherNames => {
  for (final name in otherFiles.keys) name.split('/').first,
  '__dirlock',
  'webkit-2100',
}.toList()..sort();

void main() {
  group('measuring and clearing', () {
    test('every kind of download is counted and goes, and nothing else in '
        'the folder is counted or touched', () async {
      final home = tempHome();
      putOthers(home);
      final downloads = [
        for (final name in downloadNames) downloadIn(home, name),
      ];
      final service = serviceOf(home);
      await measured(service);
      expect(
        service.measurement!.bytes[playwright],
        downloads.fold<int>(0, (sum, folder) => sum + allocatedIn(folder.path)),
        reason: 'only the downloads are counted',
      );
      expect(service.measurement!.unreadable, isEmpty);

      final run = await finished(service.startClear(playwright));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.leftBehind, 0, reason: '${run.leftReasons}');
      for (final folder in downloads) {
        expect(folder.existsSync(), isFalse, reason: folder.path);
      }
      expectOthers(home);
      // Nothing but what was no download is left, and all of that is.
      expect(namesIn(home), otherNames);

      // Measured again after the clearing: there is no row any more.
      await idle(service);
      expect(service.measurement!.bytes.containsKey(playwright), isFalse);
    });

    test('with only profiles in the folder there is no row, and a clearing '
        'asked for all the same changes nothing', () async {
      final home = tempHome();
      putOthers(home);
      final service = serviceOf(home);
      await measured(service);
      final measurement = service.measurement!;
      expect(measurement.bytes.containsKey(playwright), isFalse);
      expect(measurement.unreadable, isEmpty);
      expect(measurement.shown(VolumeGroup.clearNow), isEmpty);
      expect(measurement.clearableBytes, 0);

      final run = await finished(service.startClear(playwright));
      expect(run.phase, ClearPhase.done);
      expect(run.deletedFiles, 0);
      expectOthers(home);
      expect(namesIn(home), otherNames);

      // And without the folder at all.
      final bare = serviceOf(tempHome());
      await measured(bare);
      expect(bare.measurement!.bytes.containsKey(playwright), isFalse);
      expect((await finished(bare.startClear(playwright))).deletedFiles, 0);
    });

    test(
      'what is there is decided when the clearing begins: a profile that '
      'appeared after the measuring stays, a download that did goes',
      () async {
        final home = tempHome();
        final first = downloadIn(home, 'chromium-1260');
        final service = serviceOf(home);
        await measured(service);
        expect(service.measurement!.bytes[playwright], allocatedIn(first.path));

        // Since then Playwright MCP was used, and a browser was installed.
        putOthers(home);
        final second = downloadIn(home, 'firefox-1589');
        final run = await finished(service.startClear(playwright));
        expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
        expect(run.leftBehind, 0);
        expect(first.existsSync(), isFalse);
        expect(second.existsSync(), isFalse);
        expectOthers(home);
        expect(namesIn(home), otherNames);
      },
    );

    test(
      'something with the name of a download that is no real folder is '
      'left alone and not counted: a file, a link, a link to nowhere',
      () async {
        final home = tempHome();
        final folder = folderOf(home);
        final real = downloadIn(home, 'chromium-1260');
        // Somebody moved a browser to another disk and left a link behind.
        final moved = fileOf(
          '${home.path}/moved/firefox/firefox',
          size: 1 << 20,
        );
        Link('$folder/firefox-1589').createSync('${home.path}/moved/firefox');
        Link('$folder/webkit-2413').createSync('/Volumes/not-connected/webkit');
        final file = fileOf('$folder/ffmpeg-1013', size: 1 << 20);

        final service = serviceOf(home);
        await measured(service);
        expect(service.measurement!.bytes[playwright], allocatedIn(real.path));
        final run = await finished(service.startClear(playwright));
        expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
        expect(run.leftBehind, 0);
        expect(real.existsSync(), isFalse);
        expect(moved.existsSync(), isTrue);
        expect(file.existsSync(), isTrue);
        expect(namesIn(home), ['ffmpeg-1013', 'firefox-1589', 'webkit-2413']);
        for (final name in ['firefox-1589', 'webkit-2413']) {
          expect(
            FileSystemEntity.typeSync('$folder/$name', followLinks: false),
            FileSystemEntityType.link,
            reason: 'not even the link is taken away',
          );
        }
      },
    );

    test('a download that became a link after the clearing looked is left '
        'alone by the deleting', () async {
      final home = tempHome();
      final kept = fileOf('${home.path}/moved/chromium/chrome', size: 1 << 20);
      Directory(folderOf(home)).createSync(recursive: true);
      Link(
        '${folderOf(home)}/chromium-1260',
      ).createSync('${home.path}/moved/chromium');
      final port = ReceivePort();
      final done = port.firstWhere(
        (message) => message is Map && message['done'] != null,
      );
      final downloads = entryOf(playwright)!.downloads!;
      await clearIsolate((
        port.sendPort,
        home.path,
        [(relative: '${downloads.parent}/chromium-1260', removeRoot: true)],
        null,
        const <String>[],
        [downloads.marker!],
      ));
      final result = (await done as Map)['done'] as Map;
      port.close();
      expect(result['files'], 0);
      expect(result['left'], 1);
      expect(result['reasons'], ['unsafe']);
      expect(kept.existsSync(), isTrue);
      expect(Link('${folderOf(home)}/chromium-1260').existsSync(), isTrue);
    });
  });

  group('the folder the downloads lie in', () {
    test('as a link, or behind one: nothing is counted, and the clearing is '
        'refused', () async {
      // The folder of Playwright is a link to another place.
      var home = tempHome();
      var kept = fileOf(
        '${home.path}/elsewhere/chromium-1260/chrome',
        size: 1 << 20,
      );
      Directory('${home.path}/Library/Caches').createSync(recursive: true);
      Link(folderOf(home)).createSync('${home.path}/elsewhere');
      var service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(playwright), isFalse);
      expect(service.measurement!.unreadable, isEmpty);
      var run = await finished(service.startClear(playwright));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(kept.existsSync(), isTrue);
      expect(Link(folderOf(home)).existsSync(), isTrue);

      // A link on the way to it.
      home = tempHome();
      kept = fileOf(
        '${home.path}/elsewhere/ms-playwright/chromium-1260/chrome',
        size: 1 << 20,
      );
      Directory('${home.path}/Library').createSync();
      Link('${home.path}/Library/Caches').createSync('${home.path}/elsewhere');
      service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(playwright), isFalse);
      run = await finished(service.startClear(playwright));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(kept.existsSync(), isTrue);

      // A file in its place.
      home = tempHome();
      final file = fileOf(folderOf(home));
      service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes.containsKey(playwright), isFalse);
      run = await finished(service.startClear(playwright));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(file.existsSync(), isTrue);
    });

    test('when it may not be listed, the row says so instead of a size, and '
        'nothing is cleared', () async {
      final home = tempHome();
      final download = downloadIn(home, 'chromium-1260');
      putOthers(home);
      final entry = entryOf(playwright)!;
      final service = serviceOf(home);
      await measured(service);
      expect(service.measurement!.bytes[playwright], greaterThan(0));

      Process.runSync('/bin/chmod', ['000', folderOf(home)]);
      service.remeasure();
      await idle(service);
      final measurement = service.measurement!;
      expect(measurement.unreadable, {playwright});
      expect(
        measurement.bytes.containsKey(playwright),
        isFalse,
        reason: 'not known is not nothing, and no number either',
      );
      expect(measurement.shown(VolumeGroup.clearNow), [entry]);
      expect(measurement.clearableBytes, 0);
      final run = await finished(service.startClear(playwright));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unreadable);

      Process.runSync('/bin/chmod', ['755', folderOf(home)]);
      expect(download.existsSync(), isTrue);
      expectOthers(home);
      service.remeasure();
      await idle(service);
      expect(service.measurement!.unreadable, isEmpty);
      expect(
        service.measurement!.bytes[playwright],
        allocatedIn(download.path),
      );
    });
  });

  group('programs that use it', () {
    test('a program that was started from a download, or works in one, '
        'keeps every download, with the real lsof and ps', () async {
      for (final isStartedFromIt in [true, false]) {
        final home = tempHome();
        final used = downloadIn(home, 'chromium-1260');
        final other = downloadIn(home, 'firefox-1589');
        putOthers(home);
        final browser = '${used.path}/app/Browser.app/Contents/MacOS/browser';
        final process = isStartedFromIt
            ? await Process.start('/usr/bin/perl', ['-e', 'sleep 60', browser])
            : await Process.start('/bin/sleep', [
                '60',
              ], workingDirectory: '${used.path}/app');
        addTearDown(process.kill);
        final service = serviceOf(home, realTools: true);
        final run = await finished(service.startClear(playwright));
        final reason = 'started from it: $isStartedFromIt';
        expect(run.phase, ClearPhase.inUse, reason: reason);
        expect(
          run.usedBy.single,
          contains(isStartedFromIt ? 'perl' : 'sleep'),
          reason: reason,
        );
        // The entry is cleared as a whole or not at all.
        expect(File(browser).existsSync(), isTrue, reason: reason);
        expect(other.existsSync(), isTrue, reason: reason);
        expect(
          File('${used.path}/INSTALLATION_COMPLETE').existsSync(),
          isTrue,
          reason: reason,
        );
        expectOthers(home, reason: reason);
        process.kill();
      }
    });

    test('a browser that only has a profile of the folder open keeps no '
        'download, and its profile stays', () async {
      final home = tempHome();
      final download = downloadIn(home, 'chromium-1260');
      putOthers(home);
      final profile = '${folderOf(home)}/mcp-chrome-profile';
      final service = serviceOf(
        home,
        // The Chrome of the Mac itself, with the profile of Playwright MCP.
        lsof: () async => [
          OpenFile(
            pid: 4100,
            command: 'Google Chrome',
            path: '$profile/Default/Cookies',
          ),
          OpenFile(pid: 4100, command: 'Google Chrome', path: profile),
        ],
        processes: (_) async => [
          ProcessLine(
            pid: 4100,
            line:
                '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome '
                '--user-data-dir=$profile',
          ),
        ],
        // Whatever really runs under this number on the Mac of the test.
        executable: (_) => null,
      );
      final run = await finished(service.startClear(playwright));
      expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
      expect(download.existsSync(), isFalse);
      expectOthers(home);
    });

    test('without knowing what is open or what runs, nothing is cleared, '
        'and nothing on a build that may only look', () async {
      for (final isWithoutLsof in [true, false]) {
        final home = tempHome();
        final download = downloadIn(home, 'chromium-1260');
        final service = isWithoutLsof
            ? serviceOf(home, lsof: () async => null)
            : serviceOf(home, processes: (_) async => null);
        final run = await finished(service.startClear(playwright));
        expect(run.phase, ClearPhase.refused);
        expect(run.trouble, ClearTrouble.checkFailed);
        expect(
          File('${download.path}/INSTALLATION_COMPLETE').existsSync(),
          isTrue,
        );
      }
      final home = tempHome();
      final download = downloadIn(home, 'chromium-1260');
      final service = serviceOf(home, clearingEnabled: false);
      expect(() => service.startClear(playwright), throwsStateError);
      expect(download.existsSync(), isTrue);
    });
  });

  group('the file that tells Playwright a download is complete', () {
    test('is gone from a download that could not be deleted whole, so that '
        'Playwright downloads it again', () async {
      final home = tempHome();
      final download = downloadIn(home, 'chromium-1260');
      final stubborn = fileOf('${download.path}/app/pinned.bin');
      Process.runSync('/usr/bin/chflags', ['uchg', stubborn.path]);
      final other = downloadIn(home, 'firefox-1589');

      final service = serviceOf(home);
      final run = await finished(service.startClear(playwright));
      expect(run.phase, ClearPhase.done);
      expect(run.leftBehind, 1);
      expect(run.leftReasons, contains('permission'));
      // The folder stays with what would not go, and without the marker.
      expect(stubborn.existsSync(), isTrue);
      expect(
        File('${download.path}/INSTALLATION_COMPLETE').existsSync(),
        isFalse,
      );
      expect(other.existsSync(), isFalse);
    });

    test('goes first: a clearing that is stopped halfway has taken it '
        'already', () async {
      final home = tempHome();
      final downloads = entryOf(playwright)!.downloads!;
      final folder = '${folderOf(home)}/chromium-1260';
      Directory(folder).createSync(recursive: true);
      for (var number = 0; number < 1500; number++) {
        File('$folder/part$number.bin').createSync();
      }
      final marker = File('$folder/${downloads.marker}')..createSync();

      // The deleting on its own, told to stop as soon as it can be told.
      final port = ReceivePort();
      Map<dynamic, dynamic>? result;
      port.listen((message) {
        if (message is! Map) return;
        if (message['port'] case final SendPort control) control.send('stop');
        if (message['done'] case final Map<dynamic, dynamic> done) {
          result = done;
        }
      });
      await clearIsolate((
        port.sendPort,
        home.path,
        [(relative: '${downloads.parent}/chromium-1260', removeRoot: true)],
        null,
        const <String>[],
        [downloads.marker!],
      ));
      final until = DateTime.now().add(const Duration(seconds: 10));
      while (result == null) {
        expect(DateTime.now().isBefore(until), isTrue, reason: 'no result');
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      port.close();

      expect(result!['stopped'], isTrue);
      final left = Directory(folder).listSync();
      expect(left, isNotEmpty, reason: 'it was stopped before the end');
      expect(left.length, lessThan(1500), reason: 'and after the beginning');
      expect(marker.existsSync(), isFalse);
    });
  });
}
