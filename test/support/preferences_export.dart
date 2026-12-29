import 'dart:convert';
import 'dart:io';

/// The stored data of the app as macOS exports it: the output of
/// `defaults export io.github.codehand.brainrot <file>`, or a copy of the .plist file.
class PreferencesExport {
  PreferencesExport(this.values);

  /// Reads [file], in the binary form too. plutil only prints here; it does
  /// not change the file.
  factory PreferencesExport.read(File file) {
    final result = Process.runSync('/usr/bin/plutil', [
      '-convert',
      'xml1',
      '-o',
      '-',
      '--',
      file.path,
    ], stdoutEncoding: utf8);
    if (result.exitCode != 0) {
      throw FormatException('${file.path} is not a preferences export');
    }
    return PreferencesExport.parse(result.stdout as String);
  }

  factory PreferencesExport.parse(String xml) {
    final root = _PlistReader(xml).read();
    if (root is! Map<String, Object?>) {
      throw const FormatException('A preferences export has a dict at its top');
    }
    return PreferencesExport({
      for (final MapEntry(:key, :value) in root.entries)
        // Everything else belongs to macOS, such as the place of the window.
        if (key.startsWith(_prefix) && value != null)
          key.substring(_prefix.length): value is List
              ? value.cast<String>()
              : value,
    });
  }

  static const String _prefix = 'flutter.';

  /// As the app stored them, without the prefix that Flutter adds to keys.
  final Map<String, Object> values;

  /// When the last record ended. The app looks then as it did for its user at
  /// that moment.
  DateTime get lastMoment {
    final stored = values['app_usage_data'];
    final ends = [
      for (final record in stored is String ? jsonDecode(stored) as List : [])
        (record as Map)['endTime'] as int,
    ];
    if (ends.isNotEmpty) {
      return DateTime.fromMillisecondsSinceEpoch(
        ends.reduce((a, b) => a > b ? a : b),
      );
    }
    final opened = values['last_interaction_date'];
    if (opened is String) return DateTime.parse(opened);
    throw const FormatException('The export contains no recorded time');
  }
}

/// Reads the XML that plutil writes, which has no comments and no CDATA.
class _PlistReader {
  _PlistReader(String xml)
    : _tags = RegExp('<(/?)([a-z]+)[^>]*?(/?)>([^<]*)').allMatches(xml).iterator
        ..moveNext();

  final Iterator<RegExpMatch> _tags;

  String get _name => _tags.current[2]!;
  bool get _isEnd => _tags.current[1]!.isNotEmpty;
  bool get _isEmpty => _tags.current[3]!.isNotEmpty;

  /// The value at the present tag. Null for dates and binary data, which
  /// Flutter never stores.
  Object? read() {
    final name = _name;
    if (_isEmpty) {
      _tags.moveNext();
      return switch (name) {
        'true' => true,
        'false' => false,
        'string' => '',
        'array' => <Object?>[],
        'dict' => <String, Object?>{},
        _ => null,
      };
    }
    final text = _unescape(_tags.current[4]!);
    _tags.moveNext();
    final Object? value;
    switch (name) {
      case 'plist':
        value = read();
      case 'dict':
        final entries = <String, Object?>{};
        while (!_isEnd) {
          final key = _unescape(_tags.current[4]!);
          _tags
            ..moveNext()
            ..moveNext();
          entries[key] = read();
        }
        value = entries;
      case 'array':
        final items = <Object?>[];
        while (!_isEnd) {
          items.add(read());
        }
        value = items;
      case 'string':
        value = text;
      case 'integer':
        value = int.parse(text);
      case 'real':
        value = double.parse(text);
      default:
        value = null;
    }
    _tags.moveNext();
    return value;
  }

  static String _unescape(String text) => text.replaceAllMapped(
    RegExp('&(#x?)?([0-9a-zA-Z]+);'),
    (match) => switch ((match[1], match[2]!)) {
      ('#', final code) => String.fromCharCode(int.parse(code)),
      ('#x', final code) => String.fromCharCode(int.parse(code, radix: 16)),
      (_, 'lt') => '<',
      (_, 'gt') => '>',
      (_, 'quot') => '"',
      (_, 'apos') => "'",
      (_, 'amp') => '&',
      _ => match[0]!,
    },
  );
}
