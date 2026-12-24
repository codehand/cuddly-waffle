import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/ui/background_view.dart';
import 'package:cuddly_waffle/ui/controls.dart';

import 'support/harness.dart';
import 'support/texts.dart';
import 'support/tour.dart';

/// Whether everything fits in a narrow window, in every language. At 1000x700
/// translation_test.dart looks at the same time.
///
/// It measures the laid-out labels themselves; a row that is too full fails
/// the test by itself.
void main() {
  setUpAll(() => loadFonts(allJapaneseWeights: true));

  final names = {...untranslated, ...madeUpNames};
  tour(
    'nothing is cut off',
    size: const Size(700, 700),
    visit: (tester, stop) async {
      for (final language in UiLanguage.values) {
        await switchTo(tester, language);
        expect(
          cutOffLabels(tester, names: names),
          isEmpty,
          reason: 'in ${language.ownName}',
        );
      }
    },
  );

  // The line about the background apps is the only way into their view. On a
  // row of its own it lies on the lower edge of the window.
  visitStop(
    'the background apps stand beside "show more" in every language',
    'day',
    size: const Size(1000, 700),
    visit: (tester) async {
      for (final language in UiLanguage.values) {
        await switchTo(tester, language);
        final line = find.descendant(
          of: find.byType(BackgroundDayLine),
          matching: find.byType(TextButton),
        );
        final more = find.byWidgetPredicate(
          (widget) =>
              widget is UiButton &&
              widget.label.contains('15') &&
              widget.label != '+ 15',
        );
        expect(more, findsOneWidget);
        expect(
          tester.getCenter(line).dy,
          closeTo(tester.getCenter(more).dy, 1),
          reason: 'in ${language.ownName}',
        );
        expect(tester.getRect(line).bottom, lessThan(690));
      }
    },
  );
}
