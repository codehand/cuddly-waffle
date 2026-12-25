import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/ui/menu_bar_strings.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';

import 'support/texts.dart';

/// The native side knows a few things that lib/i18n decides.
void main() {
  tearDown(() => Language.instance.reset());

  test('the menu says the same before Dart speaks', () {
    final swift = File(
      'macos/Runner/MenuBarPanelView.swift',
    ).readAsStringSync();
    final words = {
      for (final match in RegExp(
        r'"(\w\w)": \("([^"]+)", "([^"]+)"\)',
      ).allMatches(swift))
        match.group(1): (match.group(2), match.group(3)),
    };
    expect(words.keys, [
      for (final language in UiLanguage.values) language.name,
    ]);
    for (final language in UiLanguage.values) {
      Language.instance.reset(language);
      expect(words[language.name], (MenuBarStrings.open, MenuBarStrings.quit));
    }
    expect(swift, contains('"flutter.${Language.storageKey}"'));
  });

  test('macOS is told every language of the app', () {
    final plist = File('macos/Runner/Info.plist').readAsStringSync();
    final list = RegExp(
      r'<key>CFBundleLocalizations</key>\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(plist)!.group(1)!;
    expect(
      [
        for (final match in RegExp('<string>(.*?)</string>').allMatches(list))
          match.group(1),
      ],
      [for (final language in UiLanguage.values) language.name],
    );
  });

  // Issue #17. When the app first looks into the cache of photo analysis,
  // macOS asks whether it may access data from other apps, and shows under
  // its own words the reason the app gives. It reads that reason from the
  // app on the disk, in the language of the Mac: `InfoPlist.strings` of that
  // language, and `Info.plist` when there is none. No test can bring up the
  // question; these hold the files to the words of lib/i18n and to the
  // project that builds them into the app.
  group('the reason in the question of macOS', () {
    const key = 'NSAppDataUsageDescription';
    const project = 'macos/Runner.xcodeproj/project.pbxproj';

    String stringsPath(UiLanguage language) =>
        'macos/Runner/${language.name}.lproj/InfoPlist.strings';

    /// What the file at [path] gives macOS: every key with its text. A
    /// comment is no part of it.
    Map<String, String> stringsOf(String path) {
      final lines = File(
        path,
      ).readAsStringSync().replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '');
      final entry = RegExp(
        r'^\s*"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;\s*$',
        multiLine: true,
      );
      String plain(String written) => written.replaceAllMapped(
        RegExp(r'\\(.)'),
        (match) => match.group(1) == 'n' ? '\n' : match.group(1)!,
      );
      expect(
        lines.replaceAll(entry, '').trim(),
        isEmpty,
        reason: '$path has a line that is neither a text nor a comment',
      );
      return {
        for (final match in entry.allMatches(lines))
          plain(match.group(1)!): plain(match.group(2)!),
      };
    }

    String reasonIn(UiLanguage language) {
      Language.instance.reset(language);
      return VolumeStrings.askingReason;
    }

    test('every language of the app has it, in the words of lib/i18n', () {
      for (final language in UiLanguage.values) {
        expect(stringsOf(stringsPath(language)), {
          key: reasonIn(language),
        }, reason: language.name);
      }
      // And no folder of a language the app does not speak.
      expect(
        {
          for (final folder in Directory('macos/Runner').listSync())
            if (folder.path.endsWith('.lproj') &&
                File('${folder.path}/InfoPlist.strings').existsSync())
              folder.path.split('/').last,
        },
        {for (final language in UiLanguage.values) '${language.name}.lproj'},
      );
    });

    test('Info.plist has the English one, for when macOS finds no file', () {
      final plist = File('macos/Runner/Info.plist').readAsStringSync();
      final values = RegExp(
        '<key>$key</key>\\s*<string>(.*?)</string>',
        dotAll: true,
      ).allMatches(plist);
      expect(values, hasLength(1));
      expect(values.single.group(1), reasonIn(UiLanguage.en));
      // English is also what the project names as the language of a Mac
      // that speaks none of the four.
      expect(
        File(project).readAsStringSync(),
        contains('developmentRegion = en;'),
      );
    });

    test('it says so in the words of the Volume tab, in one or two '
        'sentences', () {
      // As the glossary has them, in the form the sentence needs.
      const words = {
        UiLanguage.vi: [
          'phân tích ảnh của macOS',
          'bản sao dở dang',
          'bộ nhớ đệm',
          'đo',
          'dọn',
          'không có ảnh hay tài liệu nào',
        ],
        UiLanguage.en: [
          'macOS photo analysis',
          'unfinished copies',
          'cache',
          'measure',
          'clears',
          'no photos or documents',
        ],
        UiLanguage.ja: [
          'macOSの写真解析',
          '未完成のコピー',
          'キャッシュ',
          '計測',
          '消去',
          '写真や書類は含まれていません',
        ],
        // In Russian only a cache or a folder is «очистить»; copies are
        // «удалить», as in the row of the tab.
        UiLanguage.ru: [
          'анализа фото в macOS',
          'незавершённые копии',
          'кэш',
          'измерить',
          'удаляет',
          'Фото и документов в них нет',
        ],
      };
      for (final language in UiLanguage.values) {
        final reason = reasonIn(language);
        for (final word in words[language]!) {
          expect(reason, contains(word), reason: language.name);
        }
        expect(reason, startsWith('brainrot'), reason: language.name);
        expect(
          strangeIn(language, reason, names: untranslated),
          isNull,
          reason: language.name,
        );
        expect(
          RegExp('[.。]').allMatches(reason).length,
          inInclusiveRange(1, 2),
          reason: language.name,
        );
        // Nothing that a strings file or a property list would need to
        // write in another way.
        expect(reason, isNot(matches(RegExp(r'["\\<>&\n]'))));
      }
    });

    test('the Xcode project builds the file of every language into the '
        'app', () {
      final pbx = File(project).readAsStringSync();
      // One file per language, each in the folder of its language.
      final files = {
        for (final match in RegExp(
          r'(\w{24}) /\* (\w+) \*/ = \{isa = PBXFileReference;[^}]*'
          r'path = (\w+)\.lproj/InfoPlist\.strings;',
        ).allMatches(pbx))
          match.group(1)!: (match.group(2)!, match.group(3)!),
      };
      expect(files.values.toSet(), {
        for (final language in UiLanguage.values)
          (language.name, language.name),
      });
      expect(files, hasLength(UiLanguage.values.length));

      // All of them are the variants of one file, InfoPlist.strings, in
      // the folder where the files are.
      final variants = RegExp(
        r'(\w{24}) /\* InfoPlist\.strings \*/ = \{\s*isa = PBXVariantGroup;'
        r'\s*children = \((.*?)\);\s*name = InfoPlist\.strings;'
        r'\s*path = Runner;',
        dotAll: true,
      ).allMatches(pbx);
      expect(variants, hasLength(1));
      expect(
        RegExp(
          r'\w{24}',
        ).allMatches(variants.single.group(2)!).map((match) => match.group(0)),
        unorderedEquals(files.keys),
      );

      // That file is copied into the app: it is among the resources of the
      // target that also has the icon and the menu.
      final groupId = variants.single.group(1)!;
      final built = RegExp(
        '(\\w{24}) /\\* InfoPlist\\.strings in Resources \\*/ = '
        '\\{isa = PBXBuildFile; fileRef = $groupId ',
      ).allMatches(pbx);
      expect(built, hasLength(1));
      final phases = RegExp(
        r'isa = PBXResourcesBuildPhase;.*?files = \((.*?)\);',
        dotAll: true,
      ).allMatches(pbx).map((match) => match.group(1)!);
      expect(
        phases.where((phase) => phase.contains('Assets.xcassets in Resources')),
        [contains('${built.single.group(1)} /* InfoPlist.strings in ')],
      );

      // Xcode knows every language of the app.
      final regions = RegExp(
        r'knownRegions = \((.*?)\);',
        dotAll: true,
      ).firstMatch(pbx)!.group(1)!;
      for (final language in UiLanguage.values) {
        expect(regions, contains(RegExp('\\b${language.name},')));
      }
    });
  });
}
