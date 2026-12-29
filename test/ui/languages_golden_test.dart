import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';

import 'support/harness.dart';
import 'support/tour.dart';

/// The main views and the dialogs that delete in the languages besides Vietnamese, which
/// every other image is in. Russian has the longest texts, so its images are
/// there for the narrow window too.
void main() {
  setUpAll(() async {
    await loadFonts(allJapaneseWeights: true);
    useTolerantGoldens();
  });

  const stops = {
    'day': 'day',
    'day_selected': 'day, a chosen block',
    'week': 'week',
    'month': 'month',
    'rules': 'rules',
    'focus_chooser': 'focus',
    'focus_run': 'session, distracted',
    'background': 'background',
    'storage': 'storage',
    'storage_unity': 'storage, Unity project',
    'docker': 'storage, docker',
    'dialog_delete': 'rules, before deleting everything',
    'dialog_delete_old':
        'rules, before deleting everything, with an old version',
    'dialog_clear': 'clear go-mod?',
    'dialog_docker': 'clear Docker?',
    'dialog_unity': 'clear a Unity project?',
  };
  for (final language in UiLanguage.values) {
    if (language == UiLanguage.vi) continue;
    for (final width in [1000, if (language == UiLanguage.ru) 700]) {
      for (final MapEntry(key: name, value: stop) in stops.entries) {
        final image = '${language.name}_${name}_$width';
        visitStop(
          image,
          stop,
          size: Size(width.toDouble(), 700),
          visit: (tester) async {
            await switchTo(tester, language);
            await expectGolden(image);
          },
        );
      }
    }
  }
}
