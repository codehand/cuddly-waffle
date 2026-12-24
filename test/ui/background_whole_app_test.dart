import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';
import 'package:cuddly_waffle/ui/background_strings.dart';
import 'package:cuddly_waffle/ui/rules_strings.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';

import '../support/whole_app.dart';
import 'support/harness.dart';

const minute = Duration(minutes: 1);

ProcessSample orbstackHelper({required Duration cpu}) => ProcessSample(
  pid: 860,
  start: 1000,
  path:
      '/Applications/OrbStack.app/Contents/Frameworks/OrbStack Helper.app'
      '/Contents/MacOS/OrbStack Helper',
  cpu: cpu,
  memory: 6500000000,
  bundlePath: '/Applications/OrbStack.app',
  bundleId: 'dev.kdrag0n.MacVirt',
  bundleName: 'OrbStack',
);

ProcessSample orca() => ProcessSample(
  pid: 300,
  start: 1000,
  path: '/Applications/Orca.app/Contents/MacOS/Orca',
  cpu: const Duration(minutes: 2),
  memory: 400000000,
  bundlePath: '/Applications/Orca.app',
  bundleId: 'ai.orca.app',
  bundleName: 'Orca',
);

void main() {
  setUpAll(loadFonts);

  testWidgets('what runs unseen is one line in the day, and a place of its '
      'own', (tester) async {
    final folder = Directory.systemTemp.createTempSync('background_whole_app');
    addTearDown(() => folder.deleteSync(recursive: true));
    var vmCpu = const Duration(minutes: 151);
    final service = BackgroundAppsService.forTesting(
      sampler: () async => [orbstackHelper(cpu: vmCpu), orca()],
      folder: folder,
    );
    BackgroundAppsService.useForTesting(service);
    addTearDown(() => BackgroundAppsService.useForTesting(null));

    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 6, 9, 0, 7));

    // Ten minutes in Orca, with the virtual machine grinding away unseen.
    for (var i = 0; i < 10; i++) {
      await app.pass(minute, app: 'Orca');
      vmCpu += const Duration(seconds: 30);
      await service.sampleNow();
    }
    await app.refresh();

    // The day names what runs in the background; Orca is in front.
    final line = find.textContaining('app chạy ngầm');
    expect(line, findsOneWidget);
    expect(tester.widget<Text>(line).data, '1 app chạy ngầm, OrbStack 6,5 GB');
    expect(folder.listSync(), isNotEmpty, reason: 'the day is on disk');

    // The line opens the place: OrbStack ran ten minutes without being in
    // front and used five minutes of CPU, and a screen reader hears all of
    // that in one breath.
    await app.tap(line);
    expect(find.text(BackgroundStrings.notOpenedToday), findsOneWidget);
    // Only the virtual machine runs, not OrbStack itself, and the reader
    // hears that too.
    expect(
      find.bySemanticsLabel(
        'OrbStack, chạy ngầm 10 phút hôm nay, CPU 5 phút, bộ nhớ 6,5 GB, '
        'Hôm nay chưa mở, Chỉ có tiến trình phụ',
      ),
      findsOneWidget,
    );
    expect(find.text(BackgroundStrings.onlyHelpers), findsOneWidget);

    // Deleting everything takes the background days with it.
    await app.go(UiStrings.rules);
    await app.tap(find.text(RulesStrings.deleteAll));
    await app.tap(find.text(RulesStrings.delete));
    await app.go('Ngày');
    expect(find.textContaining('app chạy ngầm'), findsNothing);
    expect(folder.listSync(), isEmpty);

    await app.close();
  });
}
