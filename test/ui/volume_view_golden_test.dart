import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/background_model.dart';
import 'package:cuddly_waffle/ui/docker_images.dart';
import 'package:cuddly_waffle/ui/docker_model.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/controls.dart';
import 'package:cuddly_waffle/ui/ui_theme.dart';
import 'package:cuddly_waffle/ui/volume_dialog.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';
import 'package:cuddly_waffle/ui/volume_view.dart';

import 'support/harness.dart';

/// Made-up sizes on a made-up 1 TB disk. The images never show anybody's
/// real folders.
VolumeMeasurement sampleMeasurement() => VolumeMeasurement(
  at: DateTime(2026, 12, 23, 15, 5),
  diskTotal: 1000 * 1000 * 1000 * 1000,
  diskFree: 182 * 1000 * 1000 * 1000,
  bytes: {
    'go-build': 21400000000,
    'go-mod': 11200000000,
    'gradle': 9800000000,
    'npm-cache': 6300000000,
    'npx': 4100000000,
    'uv': 2500000000,
    'bun': 1800000000,
    'updaters': 1200000000,
    'homebrew': 920000000,
    'pip': 350000000,
    'pnpm': 20000000, // Too small to show.
    'claude-vm': 6200000000,
    'android-avd': 3100000000,
    'codex-runtimes': 2400000000,
    'playwright': 1100000000,
    'simulators': 890000000,
    'codebase-memory': 640000000,
  },
  docker: sampleDocker.usage,
);

/// Made-up images of a made-up Docker: a digest without a tag, several names,
/// a long name, and dates from yesterday to never.
final DockerState sampleDocker = DockerState(
  usage: const DockerUsage(
    unusedImages: 7800000000,
    danglingImages: 1300000000,
    buildCache: 400000000,
    unusedVolumes: 2200000000,
    volumeCount: 9,
  ),
  images: [
    for (final (index, (names, megabytes, created)) in [
      (['acme/speech-model@$sampleDigest'], 2900, DateTime(2026, 9, 2)),
      (
        ['acme-shop-web:latest', 'acme-shop-web:before-login-fix'],
        1440,
        DateTime(2026, 12, 22),
      ),
      (['postgres:15'], 980, DateTime(2024, 11, 5)),
      (
        [
          'registry.example.com:5000/platform/internal/order-service-worker'
              ':2026.12.18-rc.1-arm64',
        ],
        640,
        DateTime(2026, 12, 18),
      ),
      (['golang:1.25-alpine'], 310, DateTime(2026, 8, 12)),
      (['example/reproducible:3'], 140, null),
      (['redis:7-alpine'], 60, DateTime(2026, 10, 3)),
      (['alpine:3.20'], 30, DateTime(2025, 2, 14)),
    ].indexed)
      DockerImage(
        id: 'sha256:$index',
        names: names,
        ownBytes: megabytes * 1000 * 1000,
        created: created,
      ),
  ],
  smallImages: 11,
);

const String sampleDigest =
    'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

/// Made-up folders of a made-up /private/tmp, largest first: what a build, a
/// script and an installer may leave there, and one with a very long name.
const List<LargeFolder> sampleFolders = [
  LargeFolder(name: 'render-cache-7f3a', bytes: 2800000000),
  LargeFolder(name: 'unpacked-backup', bytes: 1030000000),
  LargeFolder(name: 'build-artifacts-2026-12-18', bytes: 640000000),
  LargeFolder(name: 'node-compile-cache', bytes: 210000000),
  LargeFolder(
    name:
        'export-of-everything-that-a-script-left-behind-and-nobody-remembers'
        '-2026-12-01-full-copy-do-not-delete-yet',
    bytes: 130000000,
  ),
  LargeFolder(name: 'tmp.kX9aVq2Lmn', bytes: 95000000),
  LargeFolder(name: 'com.example.installer', bytes: 60000000),
];

/// What they take up together, as the row above them says it.
final int sampleFoldersBytes = sampleFolders.fold(
  0,
  (sum, folder) => sum + folder.bytes,
);

/// Made-up Unity projects in made-up folders, largest first: one in a folder
/// of games, two git worktrees of one project, which have the same last
/// folder, and one whose Library is too small for a row.
const List<UnityProject> sampleProjects = [
  UnityProject(
    folder: 'Projects/games',
    relative: 'Projects/games/space-game',
    device: 1,
    inode: 11,
    libraryInode: 12,
    bytes: 9400000000,
  ),
  UnityProject(
    folder: 'Work',
    relative: 'Work/maze-game/hotfix/unity',
    device: 1,
    inode: 21,
    libraryInode: 22,
    bytes: 8800000000,
  ),
  UnityProject(
    folder: 'Work',
    relative: 'Work/maze-game/main/unity',
    device: 1,
    inode: 31,
    libraryInode: 32,
    bytes: 8600000000,
  ),
  UnityProject(
    folder: 'Projects/games',
    relative: 'Projects/games/tiny-prototype',
    device: 1,
    inode: 41,
    libraryInode: 42,
    bytes: 30000000,
  ),
];

/// One more, whose Library macOS or its own permissions keep closed.
const UnityProject sampleClosedProject = UnityProject(
  folder: 'Work',
  relative: 'Work/closed-game',
  device: 1,
  inode: 51,
  libraryInode: 52,
  bytes: 0,
  isUnreadable: true,
);

/// The folders they were found in, and one more.
const List<String> sampleSearchFolders = [
  'Projects/games',
  'Work',
  'Documents/Unity',
];

/// The sample of the tab with three projects found in three chosen folders,
/// with what could not be searched and why the last choice was not taken.
VolumeViewData withProjects({
  Map<String, FolderTrouble> troubles = const {},
  FolderRefusal? refusal,
}) => VolumeViewData(
  measurement: sampleMeasurement()
    ..bytes[VolumeEntry.unityId] = unityBytes(sampleProjects),
  searchFolders: sampleSearchFolders,
  searchTroubles: troubles,
  unityProjects: sampleProjects,
  folderRefusal: refusal,
);

/// A service that shows [measurement] as freshly stored and never measures.
/// Its Docker answers unless [dockerAnswers] is false. [macOS] is the version
/// it believes to run on; without one it says nothing about Apple
/// Intelligence.
VolumeService storedService(
  VolumeMeasurement measurement, {
  DockerState? docker,
  bool dockerAnswers = true,
  int? macOS,
}) {
  final home = Directory.systemTemp.createTempSync('volume_golden_home');
  addTearDown(() => home.deleteSync(recursive: true));
  final store = Directory('${home.path}/store')..createSync();
  File(
    '${store.path}/volume.json',
  ).writeAsStringSync(jsonEncode(measurement.toJson()));
  final service = VolumeService.forTesting(
    home: home.path,
    macOS: macOS,
    // Never the real Finder.
    open: (_) async {},
    folder: store,
    now: () => DateTime(2026, 12, 23, 15, 20),
    df: () async => null,
    docker: () async => dockerAnswers ? docker ?? sampleDocker : null,
    lsof: () async => const [],
    processes: (_) async => const [],
  );
  addTearDown(service.closeTab);
  return service;
}

ProcessSample fakeApp(String name, {required int pid, required int memory}) =>
    ProcessSample(
      pid: pid,
      start: 1000,
      path: '/Applications/$name.app/Contents/MacOS/$name',
      cpu: Duration(minutes: pid % 7),
      memory: memory,
      bundlePath: '/Applications/$name.app',
      bundleName: name,
    );

/// Buttons of neighbouring rows must not stand edge to edge as one column.
void expectRoomBetween(WidgetTester tester, String label) {
  final buttons = [
    for (final element in find.widgetWithText(TextButton, label).evaluate())
      tester.getRect(find.byWidget(element.widget)),
  ]..sort((a, b) => a.top.compareTo(b.top));
  expect(buttons.length, greaterThan(1));
  for (var i = 1; i < buttons.length; i++) {
    expect(buttons[i].top - buttons[i - 1].bottom, greaterThanOrEqualTo(8));
  }
}

/// The sizes of a group end at one edge, whatever stands before and after
/// them in their rows.
void expectSizesAligned(WidgetTester tester, List<String> sizes) {
  final edges = {
    for (final size in sizes)
      tester
          .getRect(
            find.byWidgetPredicate(
              (widget) => widget is TabularText && widget.text == size,
            ),
          )
          .right
          .round(),
  };
  expect(edges, hasLength(1));
}

/// What scrolls ends at a line, with room between it and the tabs.
void expectRoomBelowTabs(WidgetTester tester) {
  final tabs = tester.getRect(find.byType(SegmentedControl<BackgroundTab>));
  final content = tester.getRect(find.byType(SingleChildScrollView));
  expect(content.top - tabs.bottom, greaterThanOrEqualTo(12));
}

Finder get lineBelowTabs => find.byWidgetPredicate(
  (widget) => widget is ColoredBox && widget.color == UiColors.line,
);

void main() {
  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  setUp(() {
    BackgroundTabs.current = BackgroundTab.running;
    AppClock.use(() => DateTime(2026, 12, 23, 15, 20));
  });
  tearDown(() {
    AppClock.use(null);
    BackgroundTabs.current = BackgroundTab.running;
    VolumeService.useForTesting(null);
    BackgroundAppsService.useForTesting(null);
  });

  goldenTest('the Volume tab at both sizes, both groups above the fold', (
    tester,
  ) async {
    VolumeService.useForTesting(storedService(sampleMeasurement()));
    BackgroundTabs.current = BackgroundTab.volume;

    await pumpInWindow(tester, const BackgroundTabs());
    // The way into each group lies above the fold of the small window.
    expect(
      tester.getRect(find.text('Bộ nhớ đệm build của Go')).bottom,
      lessThan(700),
      reason: 'the first clearable row is visible without scrolling',
    );
    expect(
      tester.getRect(find.text('Docker')).bottom,
      lessThan(700),
      reason: 'the first row needing a look is visible without scrolling',
    );
    // Every clearable row carries its own button: the list itself says
    // that clearing is possible.
    expect(
      find.widgetWithText(TextButton, 'Dọn'),
      findsNWidgets(VolumeView.rowsBeforeMore),
    );
    expectRoomBetween(tester, 'Dọn');
    expectSizesAligned(tester, ['≈21 GB', '≈11 GB', '≈9,8 GB', '≈6,3 GB']);
    await expectGolden('volume_1000');

    await pumpInWindow(
      tester,
      const BackgroundTabs(),
      size: const Size(700, 700),
    );
    await expectGolden('volume_700');
  });

  goldenTest('a build that may only look still shows the buttons, waiting', (
    tester,
  ) async {
    await pumpInWindow(
      tester,
      VolumeView(
        data: VolumeViewData(
          measurement: sampleMeasurement(),
          clearingEnabled: false,
        ),
      ),
    );
    final buttons = find.widgetWithText(TextButton, 'Dọn');
    expect(buttons, findsNWidgets(VolumeView.rowsBeforeMore));
    for (final element in buttons.evaluate()) {
      expect((element.widget as TextButton).onPressed, isNull);
    }
  });

  goldenTest('an opened row shows the path and what clearing costs', (
    tester,
  ) async {
    VolumeService.useForTesting(storedService(sampleMeasurement()));
    BackgroundTabs.current = BackgroundTab.volume;

    await pumpInWindow(tester, const BackgroundTabs());
    await tester.tap(find.text('Kho module Go đã tải'));
    await tester.pumpAndSettle();
    await expectGolden('volume_row_open_1000');
  });

  goldenTest('Playwright can be cleared, and its row says what may be left '
      'to do by hand', (tester) async {
    VolumeService.useForTesting(storedService(sampleMeasurement()));
    BackgroundTabs.current = BackgroundTab.volume;

    await pumpInWindow(tester, const BackgroundTabs());
    await tester.tap(find.textContaining('Xem thêm').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Trình duyệt của Playwright'));
    await tester.tap(find.text('Trình duyệt của Playwright'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('npx playwright install'));
    await tester.pumpAndSettle();
    // The folder holds more than what is cleared, and the row says what
    // stays: the profiles, with what their owner is logged in to.
    expect(find.text('~/Library/Caches/ms-playwright'), findsOneWidget);
    expect(
      find.textContaining(
        'Chỉ xoá những trình duyệt và công cụ mà Playwright đã tải về; mọi '
        'thứ khác trong thư mục này được giữ nguyên, chẳng hạn hồ sơ trình '
        'duyệt của Playwright MCP',
      ),
      findsOneWidget,
    );
    await expectGolden('volume_playwright_1000');
  });

  goldenTest('what needs a look: Docker with its one safe button, the others '
      'in the Finder', (tester) async {
    VolumeService.useForTesting(storedService(sampleMeasurement()));
    BackgroundTabs.current = BackgroundTab.volume;

    for (final width in [1000, 700]) {
      await pumpInWindow(
        tester,
        const BackgroundTabs(),
        size: Size(width.toDouble(), 700),
      );
      await tester.tap(find.text('Docker'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      // It says what it frees itself, less than the row says beside it.
      expect(find.text('Dọn ≈1,7 GB'), findsOneWidget);
      expect(
        find.text(
          '"Dọn ≈1,7 GB" chỉ xoá image không ai dùng và không có tên, cùng '
          'phần bộ đệm build không còn dùng.',
        ),
        findsOneWidget,
      );
      expectRoomBetween(tester, 'Mở trong Finder');
      expectSizesAligned(tester, ['≈8,2 GB', '≈6,2 GB', '≈3,1 GB', '≈2,4 GB']);
      expectRoomBelowTabs(tester);
      expect(lineBelowTabs, findsOneWidget);
      await expectGolden('volume_review_$width');
      await tester.pumpWidget(const SizedBox()); // Closes the tab.
    }
  });

  goldenTest('the sizes end at one edge in every language, however much the '
      'button of Docker says', (tester) async {
    addTearDown(() => Language.instance.reset());
    BackgroundTabs.current = BackgroundTab.volume;
    for (final language in UiLanguage.values) {
      Language.instance.reset(language);
      for (final cache in [400000000, 123400000000]) {
        final usage = DockerUsage(
          unusedImages: 7800000000,
          danglingImages: 1300000000,
          buildCache: cache,
        );
        VolumeService.useForTesting(
          storedService(
            sampleMeasurement()..docker = usage,
            docker: DockerState(usage: usage),
          ),
        );
        await pumpInWindow(tester, const BackgroundTabs());
        expect(
          find.text(VolumeStrings.dockerPruneButton(usage)),
          findsOneWidget,
        );
        expectSizesAligned(tester, [
          for (final bytes in [usage.clearable, 6200000000, 3100000000])
            VolumeStrings.size(bytes),
        ]);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  goldenTest('Docker says only what there is: no part of nothing, no button '
      'without work, no size for volumes', (tester) async {
    BackgroundTabs.current = BackgroundTab.volume;
    Future<void> open(DockerUsage usage) async {
      VolumeService.useForTesting(
        storedService(
          sampleMeasurement()..docker = usage,
          docker: DockerState(usage: usage),
        ),
      );
      await pumpInWindow(tester, const BackgroundTabs());
      await tester.ensureVisible(find.text('Docker'));
      await tester.tap(find.text('Docker'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('≈0'), findsNothing);
    }

    // Nothing left for the button.
    await open(
      const DockerUsage(
        unusedImages: 7800000000,
        buildCache: 0,
        unusedVolumes: 2200000000,
        volumeCount: 9,
      ),
    );
    expect(find.textContaining('Dọn ≈'), findsNothing);
    expect(
      find.textContaining('không dùng ≈'),
      findsNothing,
      reason: 'one part would repeat the number of the row',
    );
    await expectGolden('volume_docker_named_only_1000');
    await tester.pumpWidget(const SizedBox());

    // Nothing to clear at all: only the volumes, and no number in the row.
    await open(
      const DockerUsage(
        unusedImages: 0,
        buildCache: 0,
        unusedVolumes: 2200000000,
        volumeCount: 9,
      ),
    );
    expect(find.textContaining('không dùng ≈'), findsNothing);
    expect(find.textContaining('9 volume hiện không có'), findsOneWidget);
    await expectGolden('volume_docker_volumes_only_1000');
  });

  goldenTest('the opened Docker row lists the images one by one', (
    tester,
  ) async {
    BackgroundTabs.current = BackgroundTab.volume;
    for (final width in [1000, 700]) {
      VolumeService.useForTesting(storedService(sampleMeasurement()));
      await pumpInWindow(
        tester,
        const BackgroundTabs(),
        size: Size(width.toDouble(), 700),
      );
      await tester.tap(find.text('Docker'));
      await tester.pumpAndSettle();
      Future<void> scrollTo(Finder finder) async {
        await Scrollable.ensureVisible(
          tester.element(finder),
          alignment: 0.05,
          duration: Duration.zero,
        );
        await tester.pumpAndSettle();
      }

      await scrollTo(find.text('Trong máy ảo của OrbStack'));
      final delete = find.widgetWithText(TextButton, 'Xoá');
      expect(delete, findsNWidgets(DockerImages.linesBeforeMore));
      expectRoomBetween(tester, 'Xoá');
      expectSizesAligned(tester, ['≈2,9 GB', '≈1,4 GB', '≈980 MB', '≈640 MB']);
      expect(find.text('Xem thêm 3 image, ≈230 MB'), findsOneWidget);
      expect(find.textContaining('11 image khác'), findsOneWidget);
      await expectGolden('volume_docker_images_$width');

      await tester.tap(find.text('Xem thêm 3 image, ≈230 MB'));
      await tester.pumpAndSettle();
      expect(delete, findsNWidgets(sampleDocker.images.length));
      expectRoomBetween(tester, 'Xoá');
      await scrollTo(find.text('Image có tên mà không container nào dùng'));
      await expectGolden('volume_docker_images_all_$width');
      await tester.pumpWidget(const SizedBox());
    }
  });

  goldenTest('images wait like every other row while something is cleared or '
      'the build may only look', (tester) async {
    for (final (enabled, busy) in [(false, false), (true, true)]) {
      final asked = <ClearSubject>[];
      await pumpInWindow(
        tester,
        VolumeView(
          data: VolumeViewData(
            measurement: sampleMeasurement(),
            docker: sampleDocker,
            clearingEnabled: enabled,
            clearingBusy: busy,
          ),
          onClear: asked.add,
        ),
      );
      await tester.tap(find.text('Docker'));
      await tester.pumpAndSettle();
      final buttons = find.widgetWithText(TextButton, 'Xoá');
      expect(buttons, findsNWidgets(DockerImages.linesBeforeMore));
      for (final element in buttons.evaluate()) {
        expect((element.widget as TextButton).onPressed, isNull);
      }
      expect(asked, isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  goldenTest('the whole row answers the pointer and the keyboard, with its '
      'button on top', (tester) async {
    VolumeService.useForTesting(storedService(sampleMeasurement()));
    BackgroundTabs.current = BackgroundTab.volume;
    await pumpInWindow(tester, const BackgroundTabs());

    Finder rowOf(String name) =>
        find.ancestor(of: find.text(name), matching: find.byType(TextButton));
    final pointer = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: Offset.zero);

    // From line to line and from edge to edge: a neighbour starts where the
    // row ends, after the line of one pixel.
    final module = tester.getRect(rowOf('Kho module Go đã tải'));
    expect(module.width, 1000 - 2 * 24);
    expect(tester.getRect(rowOf('Bộ nhớ đệm Gradle')).top - module.bottom, 1);

    await pointer.moveTo(module.center);
    Focus.of(tester.element(find.text('Bộ nhớ đệm Gradle'))).requestFocus();
    await tester.pumpAndSettle();
    await expectGolden('volume_row_hover_1000');

    // At the far right, beside and above the button, it is still the row.
    await pointer.moveTo(module.topRight + const Offset(-3, 2));
    await tester.pumpAndSettle();
    await tester.tapAt(module.topRight + const Offset(-3, 2));
    await tester.pumpAndSettle();
    expect(find.text('~/go/pkg/mod'), findsOneWidget);

    await tester.tap(rowOf('Kho module Go đã tải'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    await pointer.moveTo(tester.getCenter(rowOf('Máy ảo Android')));
    Focus.of(tester.element(find.text('Runtime của Codex'))).requestFocus();
    await tester.pumpAndSettle();
    await expectGolden('volume_review_hover_1000');
  });

  goldenTest('a Docker that does not answer has no row and no button', (
    tester,
  ) async {
    VolumeService.useForTesting(
      storedService(sampleMeasurement(), dockerAnswers: false),
    );
    BackgroundTabs.current = BackgroundTab.volume;

    await pumpInWindow(tester, const BackgroundTabs());
    expect(find.text('Docker'), findsNothing);
    expect(find.textContaining('Dọn ≈'), findsNothing);
  });

  goldenTest('the first measuring fills in as it goes', (tester) async {
    final home = Directory.systemTemp.createTempSync('volume_golden_first');
    addTearDown(() => home.deleteSync(recursive: true));
    final service = VolumeService.forTesting(
      home: home.path,
      folder: Directory('${home.path}/store'),
      now: () => DateTime(2026, 12, 23, 15, 20),
      // The first two answers are in; the rest still measures.
      sizer: (entry) async => switch (entry.id) {
        'go-build' => 21400000000,
        'claude-vm' => 6200000000,
        _ => await Completer<int?>().future,
      },
      df: () async => null,
      docker: () async => null,
      lsof: () async => const [],
      processes: (_) async => const [],
    );
    addTearDown(service.closeTab);
    VolumeService.useForTesting(service);
    BackgroundTabs.current = BackgroundTab.volume;

    await pumpInWindow(tester, const BackgroundTabs());
    await expectGolden('volume_first_measuring_1000');
  });

  goldenTest('the other tab keeps the background list, under the tabs', (
    tester,
  ) async {
    final service = BackgroundAppsService.forTesting(
      sampler: () async => [
        fakeApp('OrbStack', pid: 860, memory: 6500000000),
        fakeApp('Telegram', pid: 421, memory: 659000000),
        fakeApp('Tailscale', pid: 541, memory: 68000000),
      ],
      now: () => DateTime(2026, 12, 23, 15, 20),
    );
    BackgroundAppsService.useForTesting(service);

    await pumpInWindow(tester, const BackgroundTabs());
    await expectGolden('volume_tab_background_1000');

    await pumpInWindow(
      tester,
      const BackgroundTabs(),
      size: const Size(700, 700),
    );
    await expectGolden('volume_tab_background_700');
  });

  goldenTest('the background list scrolls under a line as well, which goes '
      'with the scrolling', (tester) async {
    BackgroundAppsService.useForTesting(
      BackgroundAppsService.forTesting(
        sampler: () async => [
          for (var i = 0; i < 14; i++)
            fakeApp('App ${i + 1}', pid: 100 + i, memory: 90000000 * (i + 1)),
        ],
        now: () => DateTime(2026, 12, 23, 15, 20),
      ),
    );
    VolumeService.useForTesting(storedService(sampleMeasurement()));

    await pumpInWindow(tester, const BackgroundTabs());
    expect(lineBelowTabs, findsNothing);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    expectRoomBelowTabs(tester);
    expect(lineBelowTabs, findsOneWidget);
    await expectGolden('volume_tab_background_scrolled_1000');

    // The other tab starts at its top, without a line.
    await tester.tap(find.text('Volume'));
    await tester.pumpAndSettle();
    expect(lineBelowTabs, findsNothing);
  });

  group('the dialog', () {
    final entry = entryOf('go-build')!;
    const bytes = 21400000000;

    Widget dialog(ClearRun? run, {ClearSubject? of}) => Center(
      child: ClearDialogContent(
        subject: of ?? FolderSubject(entry, bytes),
        run: run,
        onCancel: () {},
        onConfirm: () {},
        onClose: () {},
        onStopGradle: () {},
      ),
    );

    goldenTest('asks with the size, the place and the cost', (tester) async {
      await pumpInWindow(tester, dialog(null));
      await expectGolden('volume_dialog_confirm_1000');
    });

    goldenTest('shows its progress and can be stopped', (tester) async {
      await pumpInWindow(
        tester,
        dialog(
          ClearRun.forTesting(
            entryId: entry.id,
            phase: ClearPhase.running,
            expectedBytes: bytes,
            deletedFiles: 12840,
            deletedBytes: 9100000000,
          ),
        ),
      );
      await expectGolden('volume_dialog_progress_1000');
    });

    goldenTest('reports what became free and what stayed', (tester) async {
      await pumpInWindow(
        tester,
        dialog(
          ClearRun.forTesting(
            entryId: entry.id,
            phase: ClearPhase.done,
            expectedBytes: bytes,
            deletedFiles: 48112,
            deletedBytes: 21300000000,
            freedBytes: 19800000000,
            leftBehind: 3,
            leftReasons: const {'permission'},
          ),
        ),
      );
      await expectGolden('volume_dialog_done_1000');
    });

    goldenTest('refuses what something is using', (tester) async {
      Future<void> refused(String id, List<String> usedBy) => pumpInWindow(
        tester,
        dialog(
          ClearRun.forTesting(
            entryId: id,
            phase: ClearPhase.inUse,
            usedBy: usedBy,
          ),
          of: FolderSubject(entryOf(id)!, bytes),
        ),
      );
      await refused('uv', ['python3.12']);
      await expectGolden('volume_dialog_inuse_1000');
    });

    goldenTest('of Gradle offers to stop it, or says why not', (tester) async {
      final gradle = entryOf(VolumeEntry.gradleId)!;
      Future<void> show(ClearRun run) =>
          pumpInWindow(tester, dialog(run, of: FolderSubject(gradle, bytes)));

      await show(
        ClearRun.forTesting(
          entryId: gradle.id,
          phase: ClearPhase.inUse,
          canStopGradle: true,
        ),
      );
      final later = find.widgetWithText(TextButton, 'Để sau');
      expect(tester.widget<TextButton>(later).autofocus, isTrue);
      await expectGolden('volume_dialog_gradle_offer_1000');

      await show(
        ClearRun.forTesting(
          entryId: gradle.id,
          phase: ClearPhase.refused,
          trouble: ClearTrouble.gradleBuilding,
        ),
      );
      expect(find.text('Dừng Gradle rồi dọn'), findsNothing);
      await expectGolden('volume_dialog_gradle_building_1000');

      await show(
        ClearRun.forTesting(
          entryId: gradle.id,
          phase: ClearPhase.refused,
          trouble: ClearTrouble.gradleStays,
          usedBy: const ['Gradle', 'Kotlin'],
        ),
      );
      expect(find.text('Dừng Gradle rồi dọn'), findsNothing);
      await expectGolden('volume_dialog_gradle_stays_1000');

      await show(
        ClearRun.forTesting(
          entryId: gradle.id,
          phase: ClearPhase.inUse,
          usedBy: const ['editor', 'Gradle'],
        ),
      );
      expect(find.text('Dừng Gradle rồi dọn'), findsNothing);
      expect(find.textContaining('editor, Gradle đang dùng'), findsOneWidget);
    });

    goldenTest('while Gradle stops has nothing to press', (tester) async {
      await pumpInWindow(
        tester,
        // Holds the turning circle still.
        TickerMode(
          enabled: false,
          child: dialog(
            ClearRun.forTesting(
              entryId: VolumeEntry.gradleId,
              phase: ClearPhase.stoppingGradle,
            ),
            of: FolderSubject(entryOf(VolumeEntry.gradleId)!, bytes),
          ),
        ),
      );
      expect(find.text('Đang dừng Gradle…'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ClearDialogContent),
          matching: find.byType(TextButton),
        ),
        findsNothing,
      );
      await expectGolden('volume_dialog_gradle_stopping_1000');
    });

    goldenTest('says which program keeps an npx package', (tester) async {
      final npx = entryOf('npx')!;
      await pumpInWindow(
        tester,
        dialog(
          ClearRun.forTesting(
            entryId: npx.id,
            phase: ClearPhase.done,
            freedBytes: 3300000000,
            skippedInUse: 2,
            usedBy: const ['node'],
          ),
          of: FolderSubject(npx, bytes),
        ),
      );
      await expectGolden('volume_dialog_npx_1000');
    });

    goldenTest('of Docker names what goes and what stays', (tester) async {
      final docker = DockerPruneSubject(sampleDocker.usage);
      await pumpInWindow(tester, dialog(null, of: docker));
      await expectGolden('volume_dialog_docker_1000');

      await pumpInWindow(
        tester,
        dialog(
          ClearRun.forTesting(
            entryId: VolumeEntry.dockerId,
            phase: ClearPhase.done,
            freedBytes: 1500000000,
          ),
          of: docker,
        ),
      );
      expect(find.textContaining('khoảng 1,5 GB'), findsOneWidget);

      await pumpInWindow(
        tester,
        dialog(
          ClearRun.forTesting(
            entryId: VolumeEntry.dockerId,
            phase: ClearPhase.refused,
            trouble: ClearTrouble.dockerFailed,
          ),
          of: docker,
        ),
      );
      expect(find.textContaining('Docker ngừng trả lời'), findsOneWidget);
    });

    group('of an image', () {
      ClearRun runIn(
        ClearPhase phase, {
        ClearTrouble? trouble,
        List<String> usedBy = const [],
        List<String> removedNames = const [],
        int? freedBytes,
      }) => ClearRun.forTesting(
        entryId: VolumeEntry.dockerId,
        phase: phase,
        trouble: trouble,
        usedBy: usedBy,
        removedNames: removedNames,
        freedBytes: freedBytes,
      );

      goldenTest('asks with the full name, or all of them', (tester) async {
        for (final (image, name) in [
          (sampleDocker.images.first, 'digest'),
          (
            DockerImage(
              id: 'x',
              names: [
                'acme-shop-web:latest',
                'acme-shop-web:before-login-fix',
                sampleDocker.images[3].names.single,
              ],
              ownBytes: 1440000000,
            ),
            'three',
          ),
        ]) {
          await pumpInWindow(tester, dialog(null, of: ImageSubject(image)));
          for (final name in image.names) {
            expect(find.text(name), findsOneWidget);
          }
          final cancel = find.widgetWithText(TextButton, 'Huỷ');
          expect(tester.widget<TextButton>(cancel).autofocus, isTrue);
          await expectGolden('volume_dialog_image_${name}_1000');
        }

        // However many names there are, both buttons stay in the window.
        await pumpInWindow(
          tester,
          dialog(
            null,
            of: ImageSubject(
              DockerImage(
                id: 'x',
                names: [for (var i = 0; i < 60; i++) 'acme-shop-web:build-$i'],
                ownBytes: 1440000000,
              ),
            ),
          ),
        );
        expect(tester.getRect(find.text('Xoá hẳn')).bottom, lessThan(700));
      });

      goldenTest('says who uses it, and what is left after half the names', (
        tester,
      ) async {
        final subject = ImageSubject(sampleDocker.images[1]);
        await pumpInWindow(
          tester,
          dialog(
            runIn(ClearPhase.inUse, usedBy: ['acme-shop-web-1']),
            of: subject,
          ),
        );
        await expectGolden('volume_dialog_image_inuse_1000');

        await pumpInWindow(
          tester,
          dialog(
            runIn(
              ClearPhase.inUse,
              usedBy: ['acme-shop-web-1'],
              removedNames: ['acme-shop-web:latest'],
            ),
            of: subject,
          ),
        );
        await expectGolden('volume_dialog_image_half_1000');
      });

      goldenTest('reports what became free', (tester) async {
        final subject = ImageSubject(sampleDocker.images.first);
        await pumpInWindow(
          tester,
          dialog(runIn(ClearPhase.done, freedBytes: 2900000000), of: subject),
        );
        await expectGolden('volume_dialog_image_done_1000');

        for (final (freed, words) in [
          (20000, 'hầu như không thêm được chỗ trống'),
          (null, 'không cho biết'),
        ]) {
          await pumpInWindow(
            tester,
            dialog(runIn(ClearPhase.done, freedBytes: freed), of: subject),
          );
          expect(find.textContaining(words), findsOneWidget);
        }
      });

      goldenTest('has plain words for every trouble', (tester) async {
        for (final (trouble, words) in [
          (ClearTrouble.dockerSilent, 'chưa xoá gì cả'),
          (ClearTrouble.imageChanged, 'không còn đúng như lúc hỏi'),
          (ClearTrouble.imageRefused, 'Docker không cho xoá'),
          (ClearTrouble.dockerFailed, 'chưa rõ image còn hay mất'),
        ]) {
          await pumpInWindow(
            tester,
            dialog(
              runIn(ClearPhase.refused, trouble: trouble),
              of: ImageSubject(sampleDocker.images.first),
            ),
          );
          expect(find.textContaining(words), findsOneWidget);
        }
      });
    });
  });
}
