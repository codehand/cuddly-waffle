import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/tool_output.dart';

/// The environment in which the tools of macOS are run. An app that macOS
/// starts has no locale at all, and lsof and ps then write every letter
/// outside ASCII in a notation of their own; see docs/decisions/volume-tab.md.
void main() {
  tearDown(() => environmentOfApp = () => Platform.environment);

  test('a tool gets a UTF-8 locale, whatever the app was started with', () {
    for (final parent in <Map<String, String>>[
      // Started by macOS: nothing about language at all.
      {'HOME': '/Users/x', 'PATH': '/usr/bin:/bin'},
      // Started from a terminal that is set to something else.
      {
        'HOME': '/Users/x',
        'LANG': 'C',
        'LC_ALL': 'POSIX',
        'LC_CTYPE': 'ja_JP.eucJP',
        'LC_MESSAGES': 'vi_VN.UTF-8',
      },
    ]) {
      final given = toolEnvironment(parent);
      expect(given['LC_ALL'], 'en_US.UTF-8');
      expect(given['HOME'], '/Users/x', reason: 'the rest stays');
      expect(
        given.keys.where((key) => key == 'LANG' || key.startsWith('LC_')),
        ['LC_ALL'],
      );
    }
    expect(toolLocale, 'en_US.UTF-8');
  });

  test('and really runs with it: the locale of the test does not get '
      'through, the rest of the environment does', () async {
    environmentOfApp = () => {
      'PATH': '/usr/bin:/bin',
      'LANG': 'C',
      'LC_CTYPE': 'C',
      'BRAINROT_TEST_MARK': 'kept',
    };
    final printed = (await outputOf('/usr/bin/env', const []))!.split('\n');
    expect(printed, contains('LC_ALL=en_US.UTF-8'));
    expect(printed, contains('BRAINROT_TEST_MARK=kept'));
    expect(printed.where((line) => line.startsWith('LANG=')), isEmpty);
    expect(printed.where((line) => line.startsWith('LC_CTYPE=')), isEmpty);
    // Nothing of the environment the test itself runs in.
    expect(printed.where((line) => line.startsWith('HOME=')), isEmpty);
  });

  test(
    'every Mac has that locale: a tool that is asked for it gets it',
    () async {
      environmentOfApp = () => const {'PATH': '/usr/bin:/bin'};
      final charmap = await outputOf('/usr/bin/locale', const ['charmap']);
      expect(charmap?.trim(), 'UTF-8');
    },
  );
}
