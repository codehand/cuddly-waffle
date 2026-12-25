import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The button with the moon in the menu bar panel has no words on it: its
/// tooltip and its name for screen readers say what it does. The panel is
/// told everything anew with every update, which is every second while a
/// focus session counts down. A tooltip that is set again each time may
/// begin its wait anew and never show, so both are set only when the words
/// change. Nobody has seen a tooltip stay away; this is a precaution, from
/// the review of the button.
///
/// macos/Runner/MenuBarPanelView.swift has no Flutter in it, so it is
/// compiled here with a few lines around it and run as a program of its
/// own. The program stands in for the two setters of AppKit, notes what the
/// button with the sign is given, and passes every call on. It makes the
/// panel as the app does, but opens no window and shows nothing.
const String harness = r'''
import Cocoa
import ObjectiveC

// How often AppKit is given a tooltip and a name for screen readers for the
// button with the sign, and which. The two setters of AppKit are stood in
// for, and each call is passed on to the real one.
var toolTips: [String] = []
var labels: [String] = []

func isTheSign(_ object: NSObject) -> Bool {
  (object as? PanelButton)?.icon != nil
}

extension NSObject {
  @objc dynamic func countedSetToolTip(_ words: String?) {
    if isTheSign(self) { toolTips.append(words ?? "") }
    // After the exchange this is AppKit's own.
    countedSetToolTip(words)
  }

  @objc dynamic func countedSetAccessibilityLabel(_ words: String?) {
    if isTheSign(self) { labels.append(words ?? "") }
    countedSetAccessibilityLabel(words)
  }
}

func standInFor(_ setter: String, with counted: Selector) {
  guard
    let own = class_getInstanceMethod(
      PanelButton.self, NSSelectorFromString(setter)),
    let mine = class_getInstanceMethod(NSObject.self, counted)
  else {
    print("{\"error\": \"no \(setter)\"}")
    exit(1)
  }
  method_exchangeImplementations(own, mine)
}

standInFor("setToolTip:", with: #selector(NSObject.countedSetToolTip(_:)))
standInFor(
  "setAccessibilityLabel:",
  with: #selector(NSObject.countedSetAccessibilityLabel(_:)))

func buttons(in view: NSView) -> [PanelButton] {
  view.subviews.flatMap { buttons(in: $0) }
    + [view as? PanelButton].compactMap { $0 }
}

var report: [String: Any] = [:]
func note(_ moment: String) {
  report[moment] = ["toolTips": toolTips, "labels": labels]
}

let controller = PanelViewController()
var state = MenuBarState()
state.heading = "Còn lại 25:00"
state.primary = "Tạm dừng"
state.secondary = "Kết thúc"
state.screenOff = "Tắt màn hình"
// Told before the panel was ever opened, as the app does.
controller.apply(state)
note("before")
_ = controller.view
note("opened")

// A session counts down: an update every second, and other words every time,
// but not on this button.
for second in 1...90 {
  state.title = "24:\(second)"
  state.heading = "Còn lại 24:\(second)"
  state.now = CGFloat(second) / 100
  controller.apply(state)
}
note("counted")

// The language of the app changes.
state.screenOff = "Turn off screen"
controller.apply(state)
controller.apply(state)
note("changed")

let sign = buttons(in: controller.view).first { $0.icon != nil }
report["toolTipNow"] = sign?.toolTip ?? "-"
report["labelNow"] = sign?.accessibilityLabel() ?? "-"
report["signs"] = buttons(in: controller.view).filter { $0.icon != nil }.count

let data = try! JSONSerialization.data(
  withJSONObject: report, options: [.sortedKeys])
print(String(data: data, encoding: .utf8)!)
''';

void main() {
  final folder = Directory.systemTemp.createTempSync('panel_words_test');
  tearDownAll(() => folder.deleteSync(recursive: true));

  /// Compiling takes its time on a runner, so each test has minutes.
  const patient = Timeout(Duration(minutes: 3));

  /// What the program noted; compiled and run once, by the first test.
  late final Future<Map<String, dynamic>> noted = () async {
    File('${folder.path}/main.swift').writeAsStringSync(harness);
    final compiled = await Process.run('/usr/bin/swiftc', [
      'macos/Runner/MenuBarPanelView.swift',
      '${folder.path}/main.swift',
      '-o',
      '${folder.path}/panel_words',
    ]);
    expect(compiled.exitCode, 0, reason: '${compiled.stderr}');
    final process = await Process.start('${folder.path}/panel_words', []);
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    final code = await process.exitCode.timeout(
      const Duration(seconds: 60),
      onTimeout: () {
        process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    final text = (await output).trim();
    expect(code, 0, reason: '$text\n${await errors}');
    return jsonDecode(text.split('\n').last) as Map<String, dynamic>;
  }();

  /// The tooltips or the names the button was given up to [moment], in
  /// order.
  Future<List<dynamic>> given(String moment, String what) async =>
      ((await noted)[moment] as Map<String, dynamic>)[what] as List<dynamic>;

  test(
    'the button gets its words once, when the panel opens',
    () async {
      // The app tells the panel its state before anybody has opened it.
      expect(await given('before', 'toolTips'), isEmpty);
      expect(await given('before', 'labels'), isEmpty);
      expect(await given('opened', 'toolTips'), ['Tắt màn hình']);
      expect(await given('opened', 'labels'), ['Tắt màn hình']);
      expect((await noted)['signs'], 1, reason: 'one button has a sign');
    },
    timeout: patient,
  );

  test(
    'ninety updates of a session that counts down set neither again',
    () async {
      expect(await given('counted', 'toolTips'), ['Tắt màn hình']);
      expect(await given('counted', 'labels'), ['Tắt màn hình']);
    },
    timeout: patient,
  );

  test(
    'other words are set once, and are what the button then has',
    () async {
      const both = ['Tắt màn hình', 'Turn off screen'];
      expect(await given('changed', 'toolTips'), both);
      expect(await given('changed', 'labels'), both);
      final report = await noted;
      expect(report['toolTipNow'], 'Turn off screen');
      expect(report['labelNow'], 'Turn off screen');
    },
    timeout: patient,
  );
}
