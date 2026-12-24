import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/recorded_data.dart';
import 'package:cuddly_waffle/ui/rules_strings.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';

import 'support/storage.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final language = Language.instance;
  final storage = StorageService.instance;

  /// Sets the languages of the Mac, as "Language & Region" lists them.
  void macSpeaks(List<String> tags) {
    Language.languagesOfMacForTesting = tags;
    binding.platformDispatcher.localesTestValue = [
      for (final tag in tags)
        Locale(tag.split('-').first, tag.split('-').elementAtOrNull(1)),
    ];
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await clearStorage();
    macSpeaks(['en-AE', 'vi-AE']);
    language.reset();
  });

  tearDown(() {
    macSpeaks(['vi-VN']);
    binding.platformDispatcher.clearLocalesTestValue();
    language.reset();
  });

  test(
    'without a choice the app is Vietnamese, also on an English Mac',
    () async {
      await language.load();
      expect(language.choice, UiLanguage.vi);
      expect(language.current, UiLanguage.vi);
      expect(UiStrings.rules, 'App và quy tắc');
    },
  );

  test(
    'a choice takes effect at once and is there at the next start',
    () async {
      var told = 0;
      void listener() => told++;
      language.addListener(listener);
      addTearDown(() => language.removeListener(listener));

      final stored = language.choose(UiLanguage.en);
      expect(UiStrings.rules, 'Apps and rules', reason: 'before it is stored');
      expect(told, 1);
      await stored;

      language.reset();
      expect(UiStrings.rules, 'App và quy tắc');
      await language.load();
      expect(language.choice, UiLanguage.en);
      expect(UiStrings.rules, 'Apps and rules');
    },
  );

  test('a damaged choice is none', () async {
    for (final damaged in ['xx', '', 7, null]) {
      await storage.saveData(Language.storageKey, damaged);
      await language.load();
      expect(language.current, UiLanguage.vi, reason: '$damaged');
    }
  });

  group('like the Mac', () {
    for (final (tags, expected) in [
      (['en-AE', 'vi-AE'], UiLanguage.en),
      (['vi-VN', 'en-US'], UiLanguage.vi),
      (['fr-FR', 'vi-VN', 'en-US'], UiLanguage.vi),
      (['fr-FR', 'ja-JP', 'vi-VN'], UiLanguage.ja),
      (['ru-RU', 'en-US'], UiLanguage.ru),
      (['de-DE'], UiLanguage.en),
      (<String>[], UiLanguage.en),
    ]) {
      test('$tags speaks ${expected.ownName}', () async {
        macSpeaks(tags);
        await language.choose(null);
        expect(language.current, expected);

        language.reset();
        await language.load();
        expect(language.choice, isNull);
        expect(language.current, expected);
      });
    }

    test('follows when the Mac changes', () async {
      await language.choose(null);
      expect(language.current, UiLanguage.en);
      macSpeaks(['vi-VN']);
      await language.askMac();
      expect(language.current, UiLanguage.vi);
    });
  });

  group('what macOS calls its own things', () {
    test('is in the language of the Mac, whatever the app speaks', () async {
      await language.load();
      expect(RulesStrings.openSystemSettings, 'Mở System Settings');
      expect(UiStrings.permissionSteps, [
        'Trong mục Device Control and Data Access, bật brainrot.',
        'Trong mục Automation, cho brainrot điều khiển System Events.',
      ]);

      await language.choose(UiLanguage.en);
      macSpeaks(['vi-VN']);
      await language.askMac();
      expect(RulesStrings.openSystemSettings, 'Open Cài đặt hệ thống');
    });

    test('is English on a Mac in a language the app does not have', () async {
      // Its second language does not count: nothing on that Mac shows it.
      macSpeaks(['fr-FR', 'vi-VN']);
      await language.askMac();
      expect(RulesStrings.openSystemSettings, 'Mở System Settings');
    });

    test('tells the views when only these names change', () async {
      var told = 0;
      void listener() => told++;
      language.addListener(listener);
      addTearDown(() => language.removeListener(listener));
      await language.askMac();
      expect(told, 0, reason: 'nothing is new');
      macSpeaks(['vi-VN']);
      await language.askMac();
      expect(told, 1);
    });
  });

  test('deleting all data leaves the language alone', () async {
    await language.choose(UiLanguage.en);
    await RecordedData.delete();
    expect(await storage.getData(Language.storageKey), 'en');
    expect(language.current, UiLanguage.en);
  });

  test(
    'what is stored of a session or a score is no text of a language',
    () async {
      // Both write names of their own, which the interface translates.
      final before = UiStrings.focusType;
      await language.choose(UiLanguage.en);
      expect(before(FocusType.deepWork), 'Deep work');
      expect(FocusType.deepWork.name, 'deepWork');
    },
  );
}
