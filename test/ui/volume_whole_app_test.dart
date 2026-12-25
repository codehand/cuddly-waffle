import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/places.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/volume_view.dart';

import '../support/fake_docker.dart';
import '../support/fake_gradle.dart';
import '../support/whole_app.dart';
import 'support/harness.dart';

/// A real service over a made-up home with one real cache in it.
VolumeService realService(
  Directory home, {
  String? dockerSocket,
  FakeGradleMac? gradle,
  DateTime Function()? now,
  String? outside,
  Future<void> Function(List<String> arguments)? open,
  Future<String?> Function(String message, String button)? chooseFolder,
}) {
  var free = 500;
  final service = VolumeService.forTesting(
    home: home.path,
    // The folder that stands for `/`, and never the real Finder or the real
    // folder chooser.
    outside: outside,
    open: open ?? (_) async {},
    chooseFolder: chooseFolder,
    folder: Directory('${home.path}/store'),
    lsof: () async => [
      for (final file in gradle?.open ?? const <OpenFile>[])
        if (gradle!.processes!.containsKey(file.pid)) file,
    ],
    processes: (_) async => await gradle?.daemons.processes() ?? const [],
    gradle: gradle?.daemons,
    df: () async => (total: 1000 * 1000, free: free += 1000),
    docker: dockerSocket == null ? () async => null : null,
    dockerSocket: dockerSocket,
    now: now,
    // The clock of a widget test runs ahead of what really happens in an
    // isolate. It must not get as far as taking a look that is under way
    // for a question of macOS.
    askingAfter: const Duration(minutes: 10),
  );
  addTearDown(service.closeTab);
  return service;
}

/// Waits for what really runs, in isolates or over a socket: the fake clock
/// of the test cannot hurry it, only real time can. Both go on together, for
/// the timers of the app.
Future<void> arrives(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 200; i++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  expect(finder, findsOneWidget, reason: 'never arrived');
}

void main() {
  setUpAll(loadFonts);

  setUp(() => BackgroundTabs.current = BackgroundTab.running);
  tearDown(() {
    BackgroundTabs.current = BackgroundTab.running;
    VolumeService.useForTesting(null);
  });

  testWidgets('the Volume tab measures, clears after a word, and keeps its '
      'place while the app runs', (tester) async {
    final home = Directory.systemTemp.createTempSync('volume_whole_app');
    addTearDown(() => home.deleteSync(recursive: true));
    final cache = Directory('${home.path}/Library/Caches/go-build/deep')
      ..createSync(recursive: true);
    File(
      '${cache.path}/junk.bin',
    ).writeAsBytesSync(List.filled(80 * 1000 * 1000, 7));
    VolumeService.useForTesting(realService(home));

    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 6, 9, 0));
    app.shell.go(AppPlace.background);
    await app.settle();

    // The place opens on its first tab, as it always did; without a native
    // side the sample never arrives, so it still says it is reading.
    expect(find.text('Đang đọc danh sách app.'), findsOneWidget);

    // The second tab measures the made-up home.
    await app.tap(find.text('Volume'));
    await arrives(tester, find.textContaining('Có thể dọn khoảng'));
    expect(find.text('Bộ nhớ đệm build của Go'), findsOneWidget);

    // Enter does not delete: the safe button holds the focus.
    await app.tap(find.text('Dọn'));
    expect(find.textContaining('không hoàn tác được'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await app.settle();
    expect(find.textContaining('không hoàn tác được'), findsNothing);
    expect(
      File('${cache.path}/junk.bin').existsSync(),
      isTrue,
      reason: 'cancelling must not delete',
    );

    // Said yes: the folder is emptied and the result reported.
    await app.tap(find.text('Dọn'));
    await app.tap(find.text('Xoá hẳn'));
    await arrives(tester, find.textContaining('Đã giải phóng'));
    expect(File('${cache.path}/junk.bin').existsSync(), isFalse);
    expect(
      Directory('${home.path}/Library/Caches/go-build').existsSync(),
      isTrue,
      reason: 'the folder itself stays',
    );
    await app.tap(find.text('Đóng'));

    // The chosen tab survives going away and coming back.
    app.shell.go(AppPlace.day);
    await app.settle();
    app.shell.go(AppPlace.background);
    await app.settle();
    expect(find.textContaining('Có thể dọn khoảng'), findsOneWidget);

    await app.close();
  });

  testWidgets('the unfinished copies of photo analysis are measured and go '
      'after a word, the finished model stays', (tester) async {
    final temp = Directory.systemTemp.createTempSync('volume_photo_app');
    addTearDown(() => temp.deleteSync(recursive: true));
    final home = Directory(temp.resolveSymbolicLinksSync());
    final folder =
        '${home.path}/${entryOf('photo-analysis')!.nested!.root}'
        '/24D70/${'0A1B' * 16}';
    final copy = Directory('$folder/${'2C3D' * 16}.tmp.501.bundle');
    File('${copy.path}/H13G.bundle/main/model.bin')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(80 * 1000 * 1000, 7));
    final model =
        File('$folder/${'2C3D' * 16}.bundle/H13G.bundle/main/model.bin')
          ..createSync(recursive: true)
          ..writeAsBytesSync(List.filled(4096, 7));
    // An hour later: a copy written a moment ago would stay.
    VolumeService.useForTesting(
      realService(
        home,
        now: () => DateTime.now().add(const Duration(hours: 1)),
      ),
    );

    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 9, 9, 0));
    app.shell.go(AppPlace.background);
    await app.settle();
    await app.tap(find.text('Volume'));
    await arrives(tester, find.text('Bản sao dở dang của phân tích ảnh macOS'));

    await app.tap(find.text('Dọn'));
    expect(find.textContaining('/*/*/*.tmp.*.bundle'), findsOneWidget);
    expect(
      find.textContaining('Model đã hoàn tất được giữ nguyên'),
      findsOneWidget,
    );
    await app.tap(find.text('Xoá hẳn'));
    await arrives(tester, find.textContaining('Đã giải phóng'));
    expect(copy.existsSync(), isFalse);
    expect(model.existsSync(), isTrue);
    expect(Directory(folder).listSync(), hasLength(1));
    await app.tap(find.text('Đóng'));

    await app.close();
  });

  testWidgets('the old versions of Claude Code go after a word and the '
      'current one stays; a folder in /private/tmp is only shown', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('volume_versions_app');
    addTearDown(() => temp.deleteSync(recursive: true));
    final top = Directory(temp.resolveSymbolicLinksSync());
    final home = Directory('${top.path}/home')..createSync();
    final versions = entryOf('claude-code')!.versions!;
    // Large enough for a row, and really taking up that much.
    File big(String path) => File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(Uint8List(60 * 1000 * 1000));
    final old = big('${home.path}/${versions.folder}/2.1.354');
    final current = big('${home.path}/${versions.folder}/2.1.356');
    Link(
      '${home.path}/${versions.current}',
    ).createSync(current.path, recursive: true);
    final left = big('${top.path}/slash/private/tmp/left-by-a-build/out.bin');
    final opened = <List<String>>[];
    // An hour later: a version written a moment ago would stay.
    VolumeService.useForTesting(
      realService(
        home,
        now: () => DateTime.now().add(const Duration(hours: 1)),
        outside: '${top.path}/slash',
        open: (arguments) async => opened.add(arguments),
      ),
    );

    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 10, 9, 0));
    app.shell.go(AppPlace.background);
    await app.settle();
    await app.tap(find.text('Volume'));
    await arrives(tester, find.text('Bản cũ của Claude Code'));
    await arrives(tester, find.text('Thư mục lớn trong /private/tmp'));

    // The folder has its row, its name and its way to the Finder, and the
    // only button that clears belongs to the versions.
    await app.tap(find.text('Thư mục lớn trong /private/tmp'));
    expect(find.text('left-by-a-build'), findsOneWidget);
    expect(find.text('Dọn'), findsOneWidget);
    await app.tap(find.text('Mở trong Finder').last);
    expect(opened, [
      ['-R', '${top.path}/slash/private/tmp/left-by-a-build'],
    ]);

    await app.tap(find.text('Dọn'));
    expect(
      find.textContaining('~/.local/share/claude/versions'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Bản mà lệnh claude đang trỏ tới được giữ nguyên'),
      findsOneWidget,
    );
    await app.tap(find.text('Xoá hẳn'));
    await arrives(tester, find.textContaining('Đã giải phóng'));
    expect(old.existsSync(), isFalse);
    expect(current.existsSync(), isTrue);
    expect(left.existsSync(), isTrue);
    await app.tap(find.text('Đóng'));

    await app.close();
  });

  testWidgets('one image of Docker goes after a word, the others stay', (
    tester,
  ) async {
    // A widget test answers every HTTP request itself; this one is meant.
    final overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = overrides);
    final home = Directory.systemTemp.createTempSync('volume_docker');
    addTearDown(() => home.deleteSync(recursive: true));
    final docker = (await tester.runAsync(() => FakeDocker.start(home)))!
      ..images.addAll([
        FakeImage(['shop:1', 'shop:latest'], own: 900000000),
        FakeImage(['db:1'], own: 300000000),
      ]);
    VolumeService.useForTesting(realService(home, dockerSocket: docker.socket));

    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 7, 9, 0));
    app.shell.go(AppPlace.background);
    await app.settle();
    await app.tap(find.text('Volume'));
    await arrives(tester, find.text('Docker'));
    // Nothing without a name and no build cache: no button for them.
    expect(find.textContaining('Dọn ≈'), findsNothing);
    await app.tap(find.text('Docker'));
    expect(find.text('shop:1'), findsOneWidget);

    // Enter does not delete: the safe button holds the focus.
    await app.tap(find.text('Xoá').first);
    expect(find.text('shop:latest'), findsOneWidget);
    expect(find.textContaining('không hoàn tác được'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await app.settle();
    expect(find.textContaining('không hoàn tác được'), findsNothing);
    expect(docker.changes, isEmpty);

    await app.tap(find.text('Xoá').first);
    await app.tap(find.text('Xoá hẳn'));
    await arrives(tester, find.textContaining('khoảng 900 MB'));
    expect(docker.changes, [
      'DELETE /images/shop:1',
      'DELETE /images/shop:latest',
    ]);
    await app.tap(find.text('Đóng'));
    expect(find.text('shop:1'), findsNothing);
    expect(find.text('db:1'), findsOneWidget);

    await app.close();
  });

  testWidgets('an idle Gradle is stopped on request, and its cache cleared '
      'without another question', (tester) async {
    final temp = Directory.systemTemp.createTempSync('volume_gradle_app');
    addTearDown(() => temp.deleteSync(recursive: true));
    // As lsof says it, without the link that leads to every temp folder.
    final home = Directory(temp.resolveSymbolicLinksSync());
    final cached = File('${home.path}/.gradle/caches/a.jar')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(60 * 1000 * 1000, 7));
    final gradle = FakeGradleMac(Directory('${home.path}/.gradle'))
      ..addGradle(4711)
      ..open.add(OpenFile(pid: 4711, command: 'java', path: cached.path));
    VolumeService.useForTesting(realService(home, gradle: gradle));

    final app = await WholeApp.start(tester, at: DateTime(2027, 1, 8, 9, 0));
    app.shell.go(AppPlace.background);
    await app.settle();
    await app.tap(find.text('Volume'));
    await arrives(tester, find.text('Bộ nhớ đệm Gradle'));

    /// Up to the offer, by keyboard alone: "Xoá hẳn" is the second button.
    Future<void> askToClear() async {
      await app.tap(find.text('Dọn'));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      // The circle turns while it looks, so nothing ever settles here.
      await arrives(tester, find.text('Dừng Gradle rồi dọn'));
    }

    // Enter once more stops nothing: "Để sau" holds the focus.
    await askToClear();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await app.settle();
    expect(find.text('Dừng Gradle rồi dọn'), findsNothing);
    expect(gradle.terminated, isEmpty);
    expect(cached.existsSync(), isTrue);

    await askToClear();
    await tester.tap(find.text('Dừng Gradle rồi dọn'));
    await arrives(tester, find.textContaining('Đã giải phóng'));
    expect(gradle.terminated, [4711]);
    expect(cached.existsSync(), isFalse);
    await app.tap(find.text('Đóng'));
    await app.close();
  });
}
