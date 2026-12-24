import 'package:flutter_test/flutter_test.dart';

import 'support/preferences_export.dart';

void main() {
  String plist(String entries) =>
      '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
$entries
</dict>
</plist>
''';

  test('reads what the app stored and skips what belongs to macOS', () {
    final export = PreferencesExport.parse(
      plist('''
	<key>NSWindow Frame main</key>
	<string>0 0 1000 700</string>
	<key>NSNested</key>
	<dict>
		<key>flutter.inside</key>
		<array><string>a</string><dict/></array>
		<key>when</key>
		<date>2026-12-23T08:00:00Z</date>
	</dict>
	<key>flutter.text</key>
	<string>[{"appName":"Tom &amp; J &lt;1&gt;","x":"Đi&#10;"}]</string>
	<key>flutter.empty</key>
	<string></string>
	<key>flutter.count</key>
	<integer>42</integer>
	<key>flutter.share</key>
	<real>0.5</real>
	<key>flutter.on</key>
	<true/>
	<key>flutter.off</key>
	<false/>
	<key>flutter.list</key>
	<array>
		<string>a</string>
		<string>b</string>
	</array>
	<key>flutter.bytes</key>
	<data>AAAA</data>
	<key>flutter.last</key>
	<string>still read</string>'''),
    );

    expect(export.values, {
      'text': '[{"appName":"Tom & J <1>","x":"Đi\n"}]',
      'empty': '',
      'count': 42,
      'share': 0.5,
      'on': true,
      'off': false,
      'list': ['a', 'b'],
      'last': 'still read',
    });
    expect(export.values['list'], isA<List<String>>());
  });

  test('the present is the end of the last record', () {
    final late = DateTime(2026, 12, 23, 15, 20).millisecondsSinceEpoch;
    final export = PreferencesExport({
      'app_usage_data': '[{"endTime":$late},{"endTime":${late - 1000}}]',
      'last_interaction_date': '2026-12-24T00:00:30.000',
    });
    expect(export.lastMoment, DateTime(2026, 12, 23, 15, 20));
  });

  test('without records it is when the app was last used', () {
    final export = PreferencesExport({
      'last_interaction_date': '2026-12-24T09:30:00.000',
    });
    expect(export.lastMoment, DateTime(2026, 12, 24, 9, 30));
    expect(() => PreferencesExport({}).lastMoment, throwsFormatException);
  });
}
