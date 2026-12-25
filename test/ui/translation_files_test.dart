import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';
import 'package:cuddly_waffle/i18n/language.dart';

import 'support/texts.dart';

/// Checks the files in lib/i18n themselves, text by text, also those that no
/// other test brings on screen.
void main() {
  final texts = {
    for (final language in UiLanguage.values) language: _readTexts(language),
  };
  final source = texts[UiLanguage.vi]!;

  /// The forms of a plural count as one text.
  String entryOf(String key) => key.replaceFirst(_pluralForm, '');
  Map<String, Set<String>> perEntry(
    Map<String, String> of,
    Iterable<String> Function(String text) read,
  ) {
    final found = <String, Set<String>>{};
    of.forEach((key, text) => (found[entryOf(key)] ??= {}).addAll(read(text)));
    return found;
  }

  Iterable<String> placeholders(String text) => RegExp(
    r'\{(\w+)\}|<(\w+)>',
  ).allMatches(text).map((match) => match.group(0)!);

  for (final language in UiLanguage.values) {
    group(language.ownName, () {
      final own = texts[language]!;

      test('has every text, with the same placeholders and marks', () {
        expect(own.keys.map(entryOf).toSet(), source.keys.map(entryOf).toSet());
        expect(perEntry(own, placeholders), perEntry(source, placeholders));
      });

      test('has the plural forms its numbers need', () {
        final forms = switch (language) {
          UiLanguage.vi || UiLanguage.ja => {'other'},
          UiLanguage.en => {'one', 'other'},
          UiLanguage.ru => {'one', 'few', 'many'},
        };
        final plurals = <String, Set<String>>{};
        for (final key in own.keys) {
          final form = _pluralForm.firstMatch(key)?.group(1);
          if (form != null && form != 'zero') {
            (plurals[entryOf(key)] ??= {}).add(form);
          }
        }
        expect(plurals, isNotEmpty);
        plurals.forEach((key, found) {
          // Russian abbreviates "ч", "мин" and "с", which have no forms.
          final isUnit = key.startsWith('format.') && language == UiLanguage.ru;
          expect(found, isUnit ? {'other'} : forms, reason: key);
        });
      });

      test('is in its own language', () {
        final wrong = {
          for (final MapEntry(:key, :value) in own.entries)
            if (!_isFormat(key))
              key: ?strangeIn(language, _words(value), names: untranslated),
        };
        expect(wrong, isEmpty);
      });

      test('is what the app was built from', () {
        // Somebody may change a text and forget `dart run slang`.
        final generated = File(
          'lib/i18n/strings_${language.name}.g.dart',
        ).readAsStringSync().replaceAll(r'\', '');
        for (final MapEntry(:key, :value) in own.entries) {
          final dart = value
              .replaceAllMapped(
                RegExp(r'\{(\w+)\}'),
                (match) => '\${${match.group(1)}}',
              )
              .replaceAll('\u00A0', '\u00A0');
          expect(generated, contains("'$dart'"), reason: key);
        }
      });

      if (language != UiLanguage.vi) {
        test('has no text left in Vietnamese', () {
          final same = [
            for (final MapEntry(:key, :value) in own.entries)
              if (value == source[key] &&
                  !_isFormat(key) &&
                  !_sameEverywhere.contains(key) &&
                  RegExp('[A-Za-z]').hasMatch(_withoutNames(value)))
                key,
          ];
          expect(same, isEmpty);
        });
      }
    });
  }
}

/// A text without what the app fills in and marks.
String _words(String text) => text
    .replaceAll(RegExp(r'\{\w+\}|</?\w+>'), ' ')
    .replaceAll(RegExp(' +'), ' ');

String _withoutNames(String text) => _words(text).replaceAll(
  RegExp('\\b(${untranslated.map(RegExp.escape).join('|')})\\b'),
  ' ',
);

/// Words that Vietnamese has from English, and a unit that every language
/// with a space before it writes alike.
const Set<String> _sameEverywhere = {
  'ui.focusType.pomodoro',
  'background.columnApp',
  'rules.columnApp',
  'format.celsius',
};

final RegExp _pluralForm = RegExp(
  r'\(plural\)\.(zero|one|two|few|many|other)$',
);

/// Patterns and units, which are not words.
bool _isFormat(String key) =>
    key.startsWith('format.') &&
    (key.contains('attern') ||
        key.contains('short') && !key.contains('Weekdays'));

/// Every text of a file by its path, as "ui.showMore(plural).other".
Map<String, String> _readTexts(UiLanguage language) {
  final texts = <String, String>{};
  void read(String path, Object? node) {
    switch (node) {
      case YamlMap():
        node.forEach(
          (key, value) => read(
            '$path${path.isEmpty ? '' : '.'}'
            '${key.toString().replaceFirst('(map)', '')}',
            value,
          ),
        );
      case YamlList():
        for (final (index, value) in node.indexed) {
          read('$path[$index]', value);
        }
      default:
        texts[path] = '$node';
    }
  }

  read(
    '',
    loadYaml(File('lib/i18n/${language.name}.i18n.yaml').readAsStringSync()),
  );
  return texts;
}
