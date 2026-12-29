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

  // Once: StorageService keeps the store it first opened, and the test of a
  // damaged one has to write into that very store.
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  setUp(() async {
    await clearStorage();
    macSpeaks(['en-AE', 'vi-AE']);
    language.reset();
  });

  tearDown(() {
    macSpeaks(['vi-VN']);
    binding.platformDispatcher.clearLocalesTestValue();
    language.reset();
  });

  group('a new copy, with nothing stored,', () {
    for (final (tags, expected) in [
      (['en-AE', 'vi-AE'], UiLanguage.en),
      (['vi-VN'], UiLanguage.vi),
      (['ja-JP'], UiLanguage.ja),
      (['ru-RU'], UiLanguage.ru),
      (['fr-FR'], UiLanguage.en),
    ]) {
      test('speaks ${expected.ownName} on a Mac in $tags', () async {
        macSpeaks(tags);
        await language.load();
        expect(language.choice, isNull);
        expect(language.current, expected);
        expect(await storage.getData(Language.storageKey), 'mac');

        // The next start finds data.
        await storage.saveData('app_usage_data', <Object>[]);
        language.reset();
        await language.load();
        expect(language.choice, isNull);
        expect(language.current, expected);
      });
    }
  });

  test('with data but no choice the app stays Vietnamese', () async {
    await storage.saveData('app_usage_data', <Object>[]);
    for (var start = 1; start <= 2; start++) {
      language.reset();
      await language.load();
      expect(language.choice, UiLanguage.vi, reason: 'start $start');
      expect(language.current, UiLanguage.vi);
      expect(UiStrings.rules, 'App và quy tắc');
      expect(
        await storage.getKeys(),
        {'app_usage_data'},
        reason: 'nothing was chosen, so nothing is stored',
      );
    }
  });

  test('a stored choice stays, with and without data', () async {
    for (final hasData in [false, true]) {
      if (hasData) await storage.saveData('app_usage_data', <Object>[]);
      for (final stored in ['mac', 'vi', 'en', 'ja', 'ru']) {
        await storage.saveData(Language.storageKey, stored);
        language.reset();
        await language.load();
        expect(language.choice?.name ?? 'mac', stored);
        expect(await storage.getData(Language.storageKey), stored);
      }
    }
  });

  test('a store that cannot be read leaves the app Vietnamese', () async {
    // Not JSON, so reading it throws.
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(Language.storageKey, '{');
    await language.load();
    expect(language.current, UiLanguage.vi);
    expect(preferences.getString(Language.storageKey), '{');
  });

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
      await language.choose(UiLanguage.vi);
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
