import 'package:flutter_test/flutter_test.dart';

import '../support/whole_app.dart';

/// The real app with a fake Mac whose keyboard and mouse the test moves.
void main() {
  testWidgets('typing on the Mac shows up in the Day view', (tester) async {
    final app = await WholeApp.start(
      tester,
      at: DateTime(2026, 12, 23, 10, 0),
    );

    app.input.typing(
      app.now.add(const Duration(seconds: 2)),
      const Duration(seconds: 30),
    );
    app.input.mousing(
      app.now.add(const Duration(seconds: 2)),
      const Duration(seconds: 10),
    );
    await app.pass(const Duration(seconds: 45));
    await app.refresh();

    final input = app.day.input;
    expect(input, isNotNull, reason: 'today has figures, even when zero');
    final totals = input!.ofApp('Orca');
    expect(totals.keyPresses, 30);
    expect(totals.keyboardTime, const Duration(seconds: 30));
    expect(totals.mouseTime, const Duration(seconds: 10));

    // The opened row shows them, and so does the whole-day panel.
    await app.tap(find.text('Orca'));
    expect(find.textContaining('30 phím'), findsNWidgets(2));

    await app.close();
  });

  testWidgets('nothing is counted while the screen is locked', (tester) async {
    final app = await WholeApp.start(
      tester,
      at: DateTime(2026, 12, 24, 10, 0),
    );
    await app.pass(const Duration(seconds: 10));

    app.mac.isLocked = true;
    app.input.typing(
      app.now.add(const Duration(seconds: 6)),
      const Duration(seconds: 20),
    );
    await app.pass(const Duration(seconds: 40));

    app.mac.isLocked = false;
    await app.pass(const Duration(seconds: 10));
    await app.refresh();

    expect(app.day.input!.ofApp('Orca').keyPresses, 0);

    await app.close();
  });
}
