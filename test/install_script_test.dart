@TestOn('mac-os')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// scripts/install.sh has to save and compare the data of the installed app,
/// also on a Mac where a Debug build of an older checkout has a container with
/// the same bundle ID.
/// scripts/install_check runs it for real with made-up apps; see check.sh
/// there for the cases. That needs a Mac nobody uses, so only in CI.
void main() {
  test(
    'install.sh saves the data of the installed app, or stops',
    () async {
      final run = await Process.run('scripts/install_check/check.sh', const []);
      printOnFailure('${run.stdout}\n${run.stderr}');
      expect(run.exitCode, 0);
      expect(run.stdout, contains('all right'));
    },
    skip: Platform.environment['GITHUB_ACTIONS'] == 'true'
        ? false
        : 'Only on a runner: it opens apps and makes containers',
    timeout: const Timeout(Duration(minutes: 8)),
  );

  test('no command for the preferences names only a bundle ID', () {
    // With the ID alone, `defaults` takes the container of a Debug build.
    final byId = RegExp(
      r'^\s*(?:///\s*)?defaults \w+ (?:-\w+ )*"?(?:\$|com\.|io\.).*$',
      multiLine: true,
    );
    for (final path in [
      'README.md',
      'Makefile',
      'test/tools/export_preview_test.dart',
      for (final file in Directory('scripts').listSync())
        if (file is File) file.path,
    ]) {
      final found = [
        for (final match in byId.allMatches(File(path).readAsStringSync()))
          if (!match[0]!.contains('defaults export "\$file"')) match[0]!.trim(),
      ];
      expect(found, isEmpty, reason: path);
    }
  });
}
