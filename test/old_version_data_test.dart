import 'dart:io';

import 'package:cuddly_waffle/services/old_version_data.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bundle id stands in a few places that cannot read it from each other.
void main() {
  String read(String path) => File(path).readAsStringSync();
  String only(String path, String pattern) =>
      RegExp(pattern, multiLine: true).allMatches(read(path)).single.group(1)!;

  test('every place has the same new bundle id', () {
    final id = only(
      'macos/Runner/Configs/AppInfo.xcconfig',
      r'^PRODUCT_BUNDLE_IDENTIFIER = (.*)$',
    );
    expect(id, 'io.github.codehand.brainrot');
    expect(only('lib/services/system_settings.dart', r"\? '(.*)'$"), id);
    final tests = RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = (.*);')
        .allMatches(read('macos/Runner.xcodeproj/project.pbxproj'))
        .map((match) => match.group(1));
    expect(tests, List.filled(3, '$id.RunnerTests'));
  });

  test('Debug and Profile have another one', () {
    // With the same id, macOS moves the preferences of the installed app into
    // the container of the first Debug build.
    const debug = 'io.github.codehand.brainrot.debug';
    for (final configuration in ['Debug', 'Profile']) {
      expect(
        only(
          'macos/Runner/Configs/AppInfo.xcconfig',
          '^PRODUCT_BUNDLE_IDENTIFIER\\[config=$configuration\\] = (.*)\$',
        ),
        debug,
      );
    }
    expect(only('lib/services/system_settings.dart', r": '(.*)';$"), debug);
  });

  test(
    'and Xcode reads them so',
    () async {
      for (final MapEntry(key: configuration, value: id) in {
        'Release': 'io.github.codehand.brainrot',
        'Debug': 'io.github.codehand.brainrot.debug',
        'Profile': 'io.github.codehand.brainrot.debug',
      }.entries) {
        final run = await Process.run('xcodebuild', [
          ...['-project', 'macos/Runner.xcodeproj', '-target', 'Runner'],
          ...['-configuration', configuration, '-showBuildSettings'],
        ]);
        expect(
          RegExp(
            r'^ *PRODUCT_BUNDLE_IDENTIFIER = (.*)$',
            multiLine: true,
          ).allMatches('${run.stdout}').map((match) => match[1]),
          [id],
          reason: '$configuration ${run.stderr}',
        );
      }
    },
    skip: Platform.environment['GITHUB_ACTIONS'] == 'true'
        ? false
        : 'Needs Xcode',
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('and the same old one', () {
    const id = OldVersionData.bundleId;
    expect(id, 'com.example.brainrot');
    expect(only('scripts/app_info.sh', r'^OLD_ID=(.*)$'), id);
    expect(
      only('macos/Runner/DataMoveAtStart.swift', r'let oldID = "(.*)"'),
      id,
    );
  });

  test('the data is moved before Flutter starts', () {
    final window = read('macos/Runner/MainFlutterWindow.swift');
    final move = window.indexOf('DataMoveAtStart.run()');
    expect(move, isPositive);
    expect(move, lessThan(window.indexOf('FlutterViewController()')));
  });

  group('what the old version left', () {
    late Directory home;
    setUp(() {
      home = Directory.systemTemp.createTempSync('old_version_data_test');
      OldVersionData.home = home.path;
    });
    tearDown(() {
      OldVersionData.home = null;
      home.deleteSync(recursive: true);
    });

    const folder = 'Library/Application Support/com.example.brainrot';
    const file = 'Library/Preferences/com.example.brainrot.plist';

    test('is nothing on a Mac that never had it', () {
      expect(OldVersionData.places(), isEmpty);
    });

    test('is named, each only when it is there', () {
      File('${home.path}/$file').createSync(recursive: true);
      expect(OldVersionData.places(), ['~/$file']);
      Directory('${home.path}/$folder').createSync(recursive: true);
      expect(OldVersionData.places(), ['~/$folder', '~/$file']);
    });

    test('is not looked for without a home', () {
      OldVersionData.home = null;
      expect(OldVersionData.places(), isEmpty);
    });
  });
}
