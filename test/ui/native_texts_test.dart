import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/ui/menu_bar_strings.dart';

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
}
