import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/notification_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';

import '../support/fake_notifications.dart';
import 'support/harness.dart';
import 'support/sample_days.dart';
import 'support/texts.dart';
import 'support/tour.dart';

/// Opens everything there is and changes the language with it open. Then
/// every text has to be in that language, and nothing may be cut off.
void main() {
  setUpAll(() => loadFonts(allJapaneseWeights: true));

  final names = [...untranslated, ...madeUpNames];
  final others = [
    for (final language in UiLanguage.values)
      if (language != UiLanguage.vi) language,
  ];

  void expectIn(UiLanguage language, Iterable<String> texts) {
    final wrong = {
      for (final text in texts) text: ?strangeIn(language, text, names: names),
    };
    expect(wrong, isEmpty, reason: 'in ${language.ownName}');
  }

  tour(
    'every text',
    size: const Size(1000, 700),
    visit: (tester, stop) async {
      final vietnamese = textsOnScreen(tester);
      expectIn(UiLanguage.vi, vietnamese);
      expect(cutOffLabels(tester, names: names.toSet()), isEmpty);
      for (final language in others) {
        await switchTo(tester, language);
        expectIn(language, textsOnScreen(tester));
        expect(textsInOtherFonts(tester, language), isEmpty);
        expect(
          cutOffLabels(tester, names: names.toSet()),
          isEmpty,
          reason: 'in ${language.ownName}',
        );
      }
      await switchTo(tester, UiLanguage.vi);
      expect(textsOnScreen(tester), vietnamese);
      expect(textsInOtherFonts(tester, UiLanguage.vi), isEmpty);
    },
  );

  group('outside the window', () {
    tearDown(() {
      Language.languagesOfMacForTesting = ['vi'];
      Language.instance.reset();
    });

    for (final language in UiLanguage.values) {
      test('every notification in ${language.ownName}', () async {
        Language.languagesOfMacForTesting = [language.name];
        Language.instance.reset(language);
        final system = FakeSystem()..enabled = true;
        final service = NotificationService.forTesting(system: system)
          ..attach(
            showInWindow: (_) {},
            openPlace: (_) {},
            windowInFront: () => false,
          );
        for (final say in sampleNotices.values) {
          await service.deliver(say);
        }
        expect(system.shown, hasLength(sampleNotices.length));
        expectIn(language, [
          for (final (_, title, body, _) in system.shown) ...[title, ?body],
        ]);
      });

      test('the menu bar item in ${language.ownName}', () async {
        Language.instance.reset(language);
        final now = DateTime(2026, 12, 23, 15, 20);
        final summary = DaySummary.of(
          day: sampleDate,
          records: normalDay(),
          groupOf: defaultGroup,
          now: now,
        );
        final session = FocusSession(
          id: 's',
          type: FocusType.deepWork,
          state: FocusSessionState.active,
          startTime: now.subtract(const Duration(minutes: 10)),
          targetDuration: const Duration(minutes: 25),
        );
        for (final payload in [
          menuBarPayload(summary: summary, now: now),
          menuBarPayload(summary: null, now: now),
          menuBarPayload(summary: summary, now: now, session: session),
          menuBarPayload(
            summary: summary,
            now: now,
            session: session.copyWith(
              state: FocusSessionState.paused,
              pausedAt: now,
            ),
          ),
        ]) {
          expect(payload['language'], language.name);
          expectIn(language, [
            for (final MapEntry(:key, :value) in payload.entries)
              if (value is String &&
                  key != 'language' &&
                  !key.endsWith('Action'))
                value,
          ]);
        }
      });
    }
  });
}
