import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/services/system_settings.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/volume_dialog.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';
import 'package:cuddly_waffle/ui/volume_view.dart';

import 'support/harness.dart';
import 'volume_view_golden_test.dart'
    show sampleFolders, sampleFoldersBytes, sampleMeasurement, storedService;

/// The places that came with issue #4, as the tab shows them: more caches to
/// clear, the old versions of Claude Code, the large folders of /private/tmp,
/// which are only shown, and the advice about Apple Intelligence, which
/// stands apart from everything that can be cleared. All sizes and names are
/// made up.
const String claude = 'claude-code';
const String tmp = 'tmp';
const String models = VolumeEntry.appleIntelligenceId;

const String tmpName = 'Thư mục lớn trong /private/tmp';
const String modelsName = 'Model của Apple Intelligence';
const String adviceTitle = 'Chỉ macOS dọn được';
const String openInFinder = 'Mở trong Finder';
const String openSettings = 'Mở Cài đặt hệ thống';
const String hideNote = 'Ẩn ghi chú này';
const String noteHidden = 'Ghi chú về Apple Intelligence đang được ẩn.';
const String showAgain = 'Hiện lại';

/// What the view was asked to do, in the order of the presses.
class Asked {
  final List<ClearSubject> cleared = [];
  final List<String> revealed = [];
  final List<(String, LargeFolder)> folders = [];
  int settings = 0;

  /// The advice that was to be hidden, and to be shown again.
  final List<String> hidden = [];
  final List<String> shownAgain = [];
}

Future<Asked> pumpView(
  WidgetTester tester,
  VolumeViewData data, {
  Size size = const Size(1000, 700),
}) async {
  final asked = Asked();
  await pumpInWindow(
    tester,
    VolumeView(
      data: data,
      // As in the app, where the button that measures again can be pressed.
      onRemeasure: () {},
      onClear: asked.cleared.add,
      onReveal: asked.revealed.add,
      onRevealFolder: (id, folder) => asked.folders.add((id, folder)),
      onOpenSettings: () => asked.settings++,
      onHideAdvice: asked.hidden.add,
      onShowAdvice: asked.shownAgain.add,
      // And where the line below both groups can open the folder chooser.
      onAddFolder: () {},
    ),
    size: size,
  );
  return asked;
}

VolumeViewData withFolders() => VolumeViewData(
  measurement: sampleMeasurement()..bytes[tmp] = sampleFoldersBytes,
  largeFolders: const {tmp: sampleFolders},
);

VolumeViewData withModels([int bytes = 9700000000]) =>
    VolumeViewData(measurement: sampleMeasurement()..bytes[models] = bytes);

/// As on a Mac where the app has no Full Disk Access: macOS says that the
/// folders of the models are there, and nothing about what is in them.
VolumeViewData withUnmeasuredModels() =>
    VolumeViewData(measurement: sampleMeasurement()..unreadable.add(models));

const String unmeasured =
    'macOS không cho brainrot xem bên trong các thư mục này, nên không biết '
    'model của Apple Intelligence đang chiếm bao nhiêu. Khi Apple '
    'Intelligence đang bật, chúng thường chiếm vài GB; khi đã tắt, macOS tự '
    'xoá chúng lúc cần chỗ trống.';
const String advice =
    'Không dùng Apple Intelligence? Tắt trong Cài đặt hệ thống › '
    'Apple Intelligence & Siri. Khi đó các tính năng cần đến nó, như '
    '"Công cụ viết" và Image Playground, sẽ ngừng hoạt động.';
const String numberMayStay =
    'macOS tự xoá các model này khi cần chỗ trống, nên sau khi tắt, '
    'con số ở đây có thể vẫn giữ nguyên một thời gian.';

/// A size in the column of sizes, which is drawn digit by digit.
Finder sizeText(String size) => find.byWidgetPredicate(
  (widget) => widget is TabularText && widget.text == size,
);

/// A text that a screen reader says as [label] instead of what it shows.
Finder spokenAs(String label) => find.byWidgetPredicate(
  (widget) => widget is Text && widget.semanticsLabel == label,
);

Future<void> scrollToEnd(WidgetTester tester) async {
  await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -3000));
  await tester.pumpAndSettle();
}

Widget dialog(String id, int bytes, ClearRun? run) => Center(
  child: ClearDialogContent(
    subject: FolderSubject(entryOf(id)!, bytes),
    run: run,
    onCancel: () {},
    onConfirm: () {},
    onClose: () {},
    onStopGradle: () {},
  ),
);

void main() {
  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  group('more caches', () {
    goldenTest('Chrome, the browsers of Puppeteer and Camoufox and the old '
        'versions of Claude Code are rows that can be cleared', (tester) async {
      final measurement = sampleMeasurement()
        ..bytes['chrome'] = 970000000
        ..bytes['puppeteer'] = 480000000
        ..bytes['camoufox'] = 670000000
        ..bytes[claude] = 680000000;
      final asked = await pumpView(
        tester,
        VolumeViewData(measurement: measurement),
      );
      // All of them count as clearable.
      expect(
        measurement.clearableBytes,
        sampleMeasurement().clearableBytes +
            970000000 +
            480000000 +
            670000000 +
            680000000,
      );
      await tester.tap(find.textContaining('Xem thêm').first);
      await tester.pumpAndSettle();
      for (final name in [
        'Bộ nhớ đệm Chrome',
        'Trình duyệt của Puppeteer',
        'Trình duyệt của Camoufox',
        'Bản cũ của Claude Code',
      ]) {
        expect(find.text(name), findsOneWidget, reason: name);
      }

      await tester.ensureVisible(find.text('Bản cũ của Claude Code'));
      await tester.tap(find.text('Bản cũ của Claude Code'));
      await tester.pumpAndSettle();
      expect(find.text('~/.local/share/claude/versions'), findsOneWidget);
      expect(
        find.textContaining('Bản mà lệnh claude đang trỏ tới được giữ nguyên'),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.textContaining('Bản mà lệnh claude đang trỏ tới được giữ nguyên'),
      );
      await tester.pumpAndSettle();
      await expectGolden('volume_claude_code_1000');

      // Its button asks about this entry, with the size of the row.
      await tester.ensureVisible(find.text('Bản cũ của Claude Code'));
      await tester.pumpAndSettle();
      final row = find.ancestor(
        of: find.text('Bản cũ của Claude Code'),
        matching: find.byType(Stack),
      );
      await tester.tap(
        find.descendant(
          of: row.first,
          matching: find.widgetWithText(TextButton, 'Dọn'),
        ),
      );
      final subject = asked.cleared.single as FolderSubject;
      expect(subject.entry.id, claude);
      expect(subject.bytes, 680000000);
    });

    testWidgets('Camoufox and Camoucat have a row each, and each button asks '
        'about its own folder', (tester) async {
      final measurement = VolumeMeasurement(
        at: DateTime(2026, 12, 23, 15, 5),
        bytes: {'camoufox': 670000000, 'camoucat': 710000000},
      );
      final asked = await pumpView(
        tester,
        VolumeViewData(measurement: measurement),
      );
      expect(measurement.clearableBytes, 670000000 + 710000000);
      for (final (id, name, path) in [
        ('camoucat', 'Trình duyệt của Camoucat', 'camoucat/browsers'),
        ('camoufox', 'Trình duyệt của Camoufox', 'camoufox'),
      ]) {
        expect(find.text(name), findsOneWidget, reason: id);
        final row = find.ancestor(
          of: find.text(name),
          matching: find.byType(Stack),
        );
        await tester.tap(
          find.descendant(
            of: row.first,
            matching: find.widgetWithText(TextButton, 'Dọn'),
          ),
        );
        final subject = asked.cleared.last as FolderSubject;
        expect(subject.entry.id, id);
        expect(subject.entry.paths, ['Library/Caches/$path']);
        expect(subject.bytes, measurement.bytes[id]);
      }
      expect(asked.cleared, hasLength(2));

      // A Mac with only the old folder has only the old row.
      await tester.pumpWidget(const SizedBox());
      await pumpView(
        tester,
        VolumeViewData(
          measurement: VolumeMeasurement(
            at: DateTime(2026, 12, 23, 15, 5),
            bytes: {'camoufox': 670000000},
          ),
        ),
      );
      expect(find.text('Trình duyệt của Camoufox'), findsOneWidget);
      expect(find.text('Trình duyệt của Camoucat'), findsNothing);
    });

    testWidgets('the row of Camoufox says why it was not cleared when the '
        'sessions of the paid mode may be in its folder', (tester) async {
      const words =
          'Thư mục này có thể còn chứa các phiên trình duyệt mà Camoucat Pro '
          'lưu lại (trong pro/profiles), là thứ không tải lại được, nên chưa '
          'dọn gì cả.';
      await pumpInWindow(
        tester,
        dialog(
          'camoufox',
          670000000,
          ClearRun.forTesting(
            entryId: 'camoufox',
            phase: ClearPhase.refused,
            trouble: ClearTrouble.holdsData,
          ),
        ),
      );
      expect(find.text(words), findsOneWidget);
      // Refused, so there is nothing to confirm and nothing was deleted.
      expect(find.text('Xoá hẳn'), findsNothing);
      expect(find.textContaining('Đã giải phóng'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      // For an entry without such words the refusal says the general thing.
      await pumpInWindow(
        tester,
        dialog(
          'go-build',
          670000000,
          ClearRun.forTesting(
            entryId: 'go-build',
            phase: ClearPhase.refused,
            trouble: ClearTrouble.holdsData,
          ),
        ),
      );
      expect(find.text(words), findsNothing);
      expect(find.text(VolumeStrings.unsafePath), findsOneWidget);
    });

    testWidgets('each says what clearing costs, and Chrome that it has to be '
        'closed first', (tester) async {
      for (final (id, name, words) in [
        ('chrome', 'Bộ nhớ đệm Chrome', 'Hãy thoát Chrome trước khi dọn'),
        (
          'puppeteer',
          'Trình duyệt của Puppeteer',
          '"npx puppeteer browsers install"',
        ),
        ('camoufox', 'Trình duyệt của Camoufox', '"python3 -m camoufox fetch"'),
        // Its packages under their new name can still be using it.
        ('camoufox', 'Trình duyệt của Camoufox', '"python3 -m camoucat fetch"'),
        ('camoucat', 'Trình duyệt của Camoucat', '"python3 -m camoucat fetch"'),
        ('camoucat', 'Trình duyệt của Camoucat', '"npx camoucat fetch"'),
      ]) {
        await pumpView(
          tester,
          VolumeViewData(
            measurement: VolumeMeasurement(
              at: DateTime(2026, 12, 23, 15, 5),
              bytes: {id: 970000000},
            ),
          ),
        );
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        expect(find.textContaining(words), findsOneWidget, reason: id);
        expect(
          find.text('~/${entryOf(id)!.paths.single}'),
          findsOneWidget,
          reason: id,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('a cache that could not be read', () {
    testWidgets('has a row that says so, without a size and without a '
        'button, and promises nothing about how to open it', (tester) async {
      const name = 'Trình duyệt của Puppeteer';
      const refused = 'macOS không cho đọc';
      final asked = await pumpView(
        tester,
        VolumeViewData(
          measurement: sampleMeasurement()..unreadable.add('puppeteer'),
        ),
      );
      expect(find.text(refused), findsOneWidget);
      // Before every row with a size: nobody knows how large it is.
      expect(
        tester.getRect(find.text(name)).top,
        lessThan(tester.getRect(find.text('Bộ nhớ đệm build của Go')).top),
      );
      // One row less has a button, and no button belongs to this one.
      final buttons = find.widgetWithText(TextButton, 'Dọn');
      expect(buttons, findsNWidgets(VolumeView.rowsBeforeMore - 1));
      for (final element in buttons.evaluate().toList()) {
        await tester.tap(find.byWidget(element.widget));
      }
      expect(
        [
          for (final subject in asked.cleared)
            (subject as FolderSubject).entry.id,
        ],
        ['go-build', 'go-mod', 'gradle'],
      );
      // Not counted: nothing is promised for it.
      expect(
        find.text(
          VolumeStrings.diskClearable(sampleMeasurement().clearableBytes),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'brainrot không đọc được thư mục này, nên chưa biết ở đây có bao '
          'nhiêu.',
        ),
        findsOneWidget,
      );
      expect(find.text('~/.cache/puppeteer'), findsOneWidget);
      // The words for the container of another program are not for this.
      expect(find.textContaining('chương trình khác'), findsNothing);
      expect(find.textContaining('hãy cho phép'), findsNothing);
    });
  });

  group('the dialog of the old versions', () {
    goldenTest('asks with their folder and says which versions stay', (
      tester,
    ) async {
      await pumpInWindow(tester, dialog(claude, 680000000, null));
      expect(find.text('Dọn bản cũ của Claude Code?'), findsOneWidget);
      expect(
        find.textContaining(
          'Khoảng 680 MB trong ~/.local/share/claude/versions sẽ bị xoá hẳn',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('bản nào đang chạy hoặc vừa được ghi thì để lại'),
        findsOneWidget,
      );
      await expectGolden('volume_dialog_versions_confirm_1000');
    });

    goldenTest('says how many versions stayed, and why', (tester) async {
      await pumpInWindow(
        tester,
        dialog(
          claude,
          680000000,
          ClearRun.forTesting(
            entryId: claude,
            phase: ClearPhase.done,
            expectedBytes: 680000000,
            deletedFiles: 1,
            deletedBytes: 339000000,
            freedBytes: 339000000,
            skippedInUse: 2,
            usedBy: const ['2.1.355'],
          ),
        ),
      );
      expect(
        find.text('Giữ lại 2 bản đang chạy hoặc vừa được ghi.'),
        findsOneWidget,
      );
      // Not the words for the packages of npx, and no version as a "program".
      expect(find.textContaining('gói'), findsNothing);
      expect(find.textContaining('2.1.355'), findsNothing);
      await expectGolden('volume_dialog_versions_kept_1000');
    });

    testWidgets('says what to close while every old version runs, without '
        'calling a version a program', (tester) async {
      await pumpInWindow(
        tester,
        dialog(
          claude,
          680000000,
          ClearRun.forTesting(
            entryId: claude,
            phase: ClearPhase.inUse,
            usedBy: const ['2.1.354', '2.1.355'],
          ),
        ),
      );
      expect(
        find.text(
          'Chưa dọn: các bản cũ này đang chạy hoặc vừa được ghi. Đóng những '
          'phiên Claude Code đang dùng chúng rồi thử lại.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('2.1.35'), findsNothing);
      expect(find.text('Dừng Gradle rồi dọn'), findsNothing);
      expect(find.widgetWithText(TextButton, 'Đóng'), findsOneWidget);
    });

    testWidgets('says that nobody knows which version is in use', (
      tester,
    ) async {
      await pumpInWindow(
        tester,
        dialog(
          claude,
          680000000,
          ClearRun.forTesting(
            entryId: claude,
            phase: ClearPhase.refused,
            trouble: ClearTrouble.currentUnknown,
          ),
        ),
      );
      expect(
        find.text(
          'Không xác định được lệnh claude đang trỏ tới bản nào, nên chưa '
          'dọn gì cả.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('a running Chrome is named like any program in the way', (
      tester,
    ) async {
      await pumpInWindow(
        tester,
        dialog(
          'chrome',
          970000000,
          ClearRun.forTesting(
            entryId: 'chrome',
            phase: ClearPhase.inUse,
            usedBy: const ['Google Chrome'],
          ),
        ),
      );
      expect(
        find.text(
          'Chưa dọn: Google Chrome đang dùng chỗ này. Đóng chương trình đó '
          'rồi thử lại.',
        ),
        findsOneWidget,
      );
    });
  });

  group('the folders of /private/tmp', () {
    goldenTest('have a row among those to look at first; opened, it lists '
        'them, each with its way to the Finder and none with a button that '
        'clears', (tester) async {
      for (final width in [1000, 700]) {
        final asked = await pumpView(
          tester,
          withFolders(),
          size: Size(width.toDouble(), 700),
        );
        // Not a part of what can be cleared.
        expect(
          find.text(
            VolumeStrings.diskClearable(sampleMeasurement().clearableBytes),
          ),
          findsOneWidget,
        );
        expect(
          tester.getRect(find.text(tmpName)).top,
          greaterThan(tester.getRect(find.text('Cần bạn xem trước')).bottom),
        );
        expect(sizeText('≈5,0 GB'), findsOneWidget);
        final clearButtons = find.widgetWithText(TextButton, 'Dọn');
        expect(clearButtons, findsNWidgets(VolumeView.rowsBeforeMore));

        await tester.ensureVisible(find.text(tmpName));
        await tester.tap(find.text(tmpName));
        await tester.pumpAndSettle();
        expect(find.text('/private/tmp'), findsOneWidget);
        expect(find.text('Thư mục từ 50 MB trở lên'), findsOneWidget);
        expect(find.textContaining('App này không xoá chúng'), findsOneWidget);
        // Five of the seven, largest first, and a line for the rest.
        for (final folder in sampleFolders.take(5)) {
          expect(find.text(folder.name), findsOneWidget, reason: folder.name);
        }
        expect(find.text(sampleFolders[5].name), findsNothing);
        expect(find.text('Xem thêm 2 thư mục, ≈155 MB'), findsOneWidget);
        expect(sizeText('≈2,8 GB'), findsOneWidget);
        // Opening the row added ways to the Finder, and nothing that clears.
        expect(clearButtons, findsNWidgets(VolumeView.rowsBeforeMore));
        expect(find.widgetWithText(TextButton, 'Xoá'), findsNothing);
        // Docker has a button of its own; the three rows beside it and the
        // five folders have this one.
        expect(
          find.widgetWithText(TextButton, openInFinder),
          findsNWidgets(3 + 5),
        );

        await tester.ensureVisible(find.text('Xem thêm 2 thư mục, ≈155 MB'));
        await tester.pumpAndSettle();
        await expectGolden('volume_tmp_folders_$width');

        // The button of a line leads to its own folder.
        await tester.ensureVisible(find.text(sampleFolders[2].name));
        await tester.pumpAndSettle();
        final line = find.ancestor(
          of: find.text(sampleFolders[2].name),
          matching: find.byType(Row),
        );
        await tester.tap(
          find.descendant(
            of: line.first,
            matching: find.widgetWithText(TextButton, openInFinder),
          ),
        );
        expect(asked.folders, [(tmp, sampleFolders[2])]);
        expect(asked.revealed, isEmpty);
        expect(asked.cleared, isEmpty);

        await tester.ensureVisible(find.text('Xem thêm 2 thư mục, ≈155 MB'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Xem thêm 2 thư mục, ≈155 MB'));
        await tester.pumpAndSettle();
        for (final folder in sampleFolders) {
          expect(find.text(folder.name), findsOneWidget, reason: folder.name);
        }
        expect(clearButtons, findsNWidgets(VolumeView.rowsBeforeMore));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the button of the row itself asks for the place, and a '
        'screen reader hears which folder a button opens', (tester) async {
      final asked = await pumpView(tester, withFolders());
      await tester.ensureVisible(find.text(tmpName));
      await tester.pumpAndSettle();
      final row = find.ancestor(
        of: find.text(tmpName),
        matching: find.byType(Stack),
      );
      await tester.tap(
        find.descendant(
          of: row.first,
          matching: find.widgetWithText(TextButton, openInFinder),
        ),
      );
      expect(asked.revealed, [tmp]);
      expect(asked.folders, isEmpty);

      await tester.tap(find.text(tmpName));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Mở render-cache-7f3a trong Finder'),
        findsOneWidget,
      );
    });

    testWidgets('a size from before, without the names: the row says what '
        'it is, and lists nothing', (tester) async {
      await pumpView(
        tester,
        VolumeViewData(
          measurement: sampleMeasurement()..bytes[tmp] = sampleFoldersBytes,
        ),
      );
      await tester.ensureVisible(find.text(tmpName));
      await tester.tap(find.text(tmpName));
      await tester.pumpAndSettle();
      expect(find.text('/private/tmp'), findsOneWidget);
      expect(find.textContaining('App này không xoá chúng'), findsOneWidget);
      expect(find.text('Thư mục từ 50 MB trở lên'), findsNothing);
    });
  });

  group('the advice about Apple Intelligence', () {
    goldenTest('stands below both groups, with the size, the switch and '
        'what it costs, and counts as nothing that can be cleared', (
      tester,
    ) async {
      for (final width in [1000, 700]) {
        final asked = await pumpView(
          tester,
          withModels(),
          size: Size(width.toDouble(), 700),
        );
        // The same sentence at the top and the same bar as without it.
        expect(
          find.text(
            VolumeStrings.diskClearable(sampleMeasurement().clearableBytes),
          ),
          findsOneWidget,
        );
        await scrollToEnd(tester);
        expect(find.text(adviceTitle), findsOneWidget);
        expect(
          tester.getRect(find.text(adviceTitle)).top,
          greaterThan(tester.getRect(find.text('Docker')).bottom),
        );
        expect(find.text(modelsName), findsOneWidget);
        expect(sizeText('≈9,7 GB'), findsOneWidget);
        expect(
          find.text(
            'App này không bao giờ xoá những tệp này và không tính chúng '
            'vào phần dọn được.',
          ),
          findsOneWidget,
        );
        // In full, without anything to open: the advice is all there is.
        expect(find.text(advice), findsOneWidget);
        expect(find.text(numberMayStay), findsOneWidget);
        // Measured, so nothing is said about not being allowed to.
        expect(find.text(unmeasured), findsNothing);
        expect(
          find.textContaining('com_apple_MobileAsset_UAF_FM_GenerativeModels'),
          findsOneWidget,
        );
        await expectGolden('volume_advice_$width');

        // Two buttons: one only opens System Settings, the other hides the
        // card. Neither clears or opens anything.
        final card = find.ancestor(
          of: find.text(modelsName),
          matching: find.byType(Column),
        );
        expect(
          find.descendant(of: card.first, matching: find.byType(TextButton)),
          findsNWidgets(2),
        );
        expect(
          find.descendant(
            of: card.first,
            matching: find.widgetWithText(TextButton, hideNote),
          ),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(TextButton, openSettings));
        expect(asked.settings, 1);
        expect(asked.cleared, isEmpty);
        expect(asked.revealed, isEmpty);
        expect(asked.hidden, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    goldenTest('where macOS does not let the app measure the models, it '
        'stands there all the same, without a size, and says why', (
      tester,
    ) async {
      for (final width in [1000, 700]) {
        final asked = await pumpView(
          tester,
          withUnmeasuredModels(),
          size: Size(width.toDouble(), 700),
        );
        // Nothing of it in what can be cleared.
        expect(
          find.text(
            VolumeStrings.diskClearable(sampleMeasurement().clearableBytes),
          ),
          findsOneWidget,
        );
        await scrollToEnd(tester);
        expect(find.text(adviceTitle), findsOneWidget);
        expect(find.text(modelsName), findsOneWidget);
        final card = find.ancestor(
          of: find.text(modelsName),
          matching: find.byType(Column),
        );
        // No size, and no zero in its place.
        expect(
          find.descendant(of: card.first, matching: find.byType(TabularText)),
          findsNothing,
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.label == modelsName,
          ),
          findsOneWidget,
          reason: 'a screen reader hears the name, and no size',
        );
        // First why there is no size, then the advice. The sentence about
        // the number is left out: there is none.
        expect(find.text(unmeasured), findsOneWidget);
        expect(find.text(advice), findsOneWidget);
        expect(find.text(numberMayStay), findsNothing);
        expect(
          tester.getRect(find.text(unmeasured)).bottom,
          lessThanOrEqualTo(tester.getRect(find.text(advice)).top),
        );
        expect(
          find.textContaining('com_apple_MobileAsset_UAF_FM_GenerativeModels'),
          findsOneWidget,
        );
        // Nobody is asked for an access the app does not need, and there is
        // nothing to measure again for.
        expect(find.textContaining('hãy cho phép'), findsNothing);
        expect(find.textContaining('Đo lại"'), findsNothing);
        await expectGolden('volume_advice_unmeasured_$width');

        // Two buttons: one only opens System Settings, the other hides the
        // card. Neither clears or opens anything.
        expect(
          find.descendant(of: card.first, matching: find.byType(TextButton)),
          findsNWidgets(2),
        );
        expect(
          find.descendant(
            of: card.first,
            matching: find.widgetWithText(TextButton, hideNote),
          ),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(TextButton, openSettings));
        expect(asked.settings, 1);
        expect(asked.cleared, isEmpty);
        expect(asked.revealed, isEmpty);
        expect(asked.hidden, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('in every language the card without a size keeps its name '
        'whole, also in the narrow window', (tester) async {
      addTearDown(() => Language.instance.reset());
      for (final language in UiLanguage.values) {
        Language.instance.reset(language);
        for (final width in [1000, 700]) {
          await pumpView(
            tester,
            withUnmeasuredModels(),
            size: Size(width.toDouble(), 700),
          );
          final reason = '${language.name} at $width';
          final name = find.text(VolumeStrings.name(models));
          expect(name, findsOneWidget, reason: reason);
          expect(
            tester.renderObject<RenderParagraph>(name).didExceedMaxLines,
            isFalse,
            reason: reason,
          );
          expect(
            find.text(VolumeStrings.appleIntelligenceUnmeasured),
            findsOneWidget,
            reason: reason,
          );
          final button = find.widgetWithText(
            TextButton,
            VolumeStrings.openSystemSettings,
          );
          expect(tester.getRect(button).right, lessThan(width), reason: reason);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    goldenTest('its owner can hide it with the last button of the card, and '
        'one line then stands in its place and brings it back', (tester) async {
      for (final width in [1000, 700]) {
        // Without a size, as on nearly every Mac, and with one.
        for (final data in [withUnmeasuredModels(), withModels()]) {
          final asked = await pumpView(
            tester,
            data,
            size: Size(width.toDouble(), 700),
          );
          await scrollToEnd(tester);
          final hide = find.widgetWithText(TextButton, hideNote);
          expect(hide, findsOneWidget);
          // Below everything the card says, never beside its name.
          expect(
            tester.getRect(hide).top,
            greaterThanOrEqualTo(tester.getRect(find.text(advice)).bottom),
          );
          expect(tester.getRect(hide).right, lessThan(width));
          expect(
            spokenAs('Ẩn ghi chú về Apple Intelligence'),
            findsOneWidget,
            reason: 'a screen reader hears what is hidden',
          );
          await tester.ensureVisible(hide);
          await tester.tap(hide);
          expect(asked.hidden, [models]);
          expect(asked.shownAgain, isEmpty);
          expect(asked.settings, 0);
          expect(asked.cleared, isEmpty);
          await tester.pumpWidget(const SizedBox());
        }

        final hidden = sampleMeasurement();
        hidden.unreadable.add(models);
        hidden.hidden.add(models);
        final asked = await pumpView(
          tester,
          VolumeViewData(measurement: hidden),
          size: Size(width.toDouble(), 700),
        );
        // Nothing of it in what can be cleared, as before.
        expect(
          find.text(
            VolumeStrings.diskClearable(sampleMeasurement().clearableBytes),
          ),
          findsOneWidget,
        );
        await scrollToEnd(tester);
        for (final gone in [adviceTitle, modelsName, unmeasured, advice]) {
          expect(find.text(gone), findsNothing, reason: gone);
        }
        expect(find.text(openSettings), findsNothing);
        expect(find.text(hideNote), findsNothing);
        expect(
          find.textContaining('com_apple_MobileAsset_UAF_FM_GenerativeModels'),
          findsNothing,
        );
        // One line, last in the tab, below the line about Unity projects.
        expect(find.text(noteHidden), findsOneWidget);
        expect(
          tester.getRect(find.text(noteHidden)).top,
          greaterThan(
            tester.getRect(find.text(VolumeStrings.unityOffer)).bottom,
          ),
        );
        final show = find.widgetWithText(TextButton, showAgain);
        expect(show, findsOneWidget);
        expect(tester.getRect(show).right, lessThan(width));
        expect(
          spokenAs('Hiện lại ghi chú về Apple Intelligence'),
          findsOneWidget,
        );
        await expectGolden('volume_advice_hidden_$width');

        await tester.tap(show);
        expect(asked.shownAgain, [models]);
        expect(asked.hidden, isEmpty);
        expect(asked.settings, 0);
        expect(asked.cleared, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a hidden note is not offered again where there is nothing '
        'to say, and with a size it is hidden like the one without', (
      tester,
    ) async {
      final without = sampleMeasurement();
      without.hidden.add(models);
      final tooFew = sampleMeasurement();
      tooFew.bytes[models] = adviceThreshold - 1;
      tooFew.hidden.add(models);
      for (final measurement in [without, tooFew]) {
        await pumpView(tester, VolumeViewData(measurement: measurement));
        await scrollToEnd(tester);
        expect(find.text(adviceTitle), findsNothing);
        expect(find.text(noteHidden), findsNothing);
        expect(find.text(showAgain), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
      final measured = sampleMeasurement();
      measured.bytes[models] = 9700000000;
      measured.hidden.add(models);
      await pumpView(tester, VolumeViewData(measurement: measured));
      await scrollToEnd(tester);
      expect(find.text(adviceTitle), findsNothing);
      expect(sizeText('≈9,7 GB'), findsNothing);
      expect(find.text(noteHidden), findsOneWidget);
    });

    testWidgets('in every language the button that hides the note and the '
        'line that brings it back fit, also in the narrow window', (
      tester,
    ) async {
      addTearDown(() => Language.instance.reset());
      for (final language in UiLanguage.values) {
        Language.instance.reset(language);
        for (final width in [1000, 700]) {
          final reason = '${language.name} at $width';
          await pumpView(
            tester,
            withUnmeasuredModels(),
            size: Size(width.toDouble(), 700),
          );
          await scrollToEnd(tester);
          final hide = find.widgetWithText(
            TextButton,
            VolumeStrings.appleIntelligenceHide,
          );
          expect(hide, findsOneWidget, reason: reason);
          expect(tester.getRect(hide).right, lessThan(width), reason: reason);
          await tester.pumpWidget(const SizedBox());

          final hidden = sampleMeasurement();
          hidden.unreadable.add(models);
          hidden.hidden.add(models);
          await pumpView(
            tester,
            VolumeViewData(measurement: hidden),
            size: Size(width.toDouble(), 700),
          );
          await scrollToEnd(tester);
          final line = find.text(VolumeStrings.appleIntelligenceHidden);
          expect(line, findsOneWidget, reason: reason);
          final show = find.widgetWithText(
            TextButton,
            VolumeStrings.appleIntelligenceShow,
          );
          expect(tester.getRect(show).right, lessThan(width), reason: reason);
          // The line ends before its button begins.
          expect(
            tester.getRect(line).right,
            lessThanOrEqualTo(tester.getRect(show).left),
            reason: reason,
          );
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('in the tab of the app: the button hides the note at once '
        'and for the next start, and the line brings it back', (tester) async {
      addTearDown(() {
        VolumeService.useForTesting(null);
        BackgroundTabs.current = BackgroundTab.running;
      });
      final home = Directory.systemTemp.createTempSync('volume_hidden_home');
      addTearDown(() => home.deleteSync(recursive: true));
      final store = Directory('${home.path}/store')..createSync();
      final file = File('${store.path}/volume.json');
      // As on a Mac where the app may not look into the folders.
      final stored = sampleMeasurement();
      stored.unreadable.add(models);
      file.writeAsStringSync(jsonEncode(stored.toJson()));
      Map<String, dynamic> storedNow() =>
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

      /// The app, started on what is stored.
      Future<VolumeService> start() async {
        final service = VolumeService.forTesting(
          home: home.path,
          macOS: 15,
          open: (_) async {},
          folder: store,
          now: () => DateTime(2026, 12, 23, 15, 20),
          df: () async => null,
          docker: () async => null,
          lsof: () async => const [],
          processes: (_) async => const [],
        );
        addTearDown(service.closeTab);
        VolumeService.useForTesting(service);
        BackgroundTabs.current = BackgroundTab.volume;
        await pumpInWindow(tester, const BackgroundTabs());
        await scrollToEnd(tester);
        return service;
      }

      var service = await start();
      expect(find.text(adviceTitle), findsOneWidget);
      expect(find.text(unmeasured), findsOneWidget);
      expect(find.text(noteHidden), findsNothing);

      final hide = find.widgetWithText(TextButton, hideNote);
      await tester.ensureVisible(hide);
      await tester.tap(hide);
      await tester.pumpAndSettle();
      expect(find.text(adviceTitle), findsNothing);
      expect(find.text(unmeasured), findsNothing);
      expect(find.text(openSettings), findsNothing);
      expect(find.text(noteHidden), findsOneWidget);
      expect(service.measurement!.hidden, {models});
      expect(storedNow()['hidden'], [models]);
      expect(storedNow()['unreadable'], [models]);

      // The app is started again: still hidden, and the line is there.
      await tester.pumpWidget(const SizedBox());
      service = await start();
      expect(find.text(adviceTitle), findsNothing);
      expect(find.text(noteHidden), findsOneWidget);

      final show = find.widgetWithText(TextButton, showAgain);
      await tester.ensureVisible(show);
      await tester.tap(show);
      await tester.pumpAndSettle();
      expect(find.text(adviceTitle), findsOneWidget);
      expect(find.text(unmeasured), findsOneWidget);
      expect(find.text(noteHidden), findsNothing);
      expect(service.measurement!.hidden, isEmpty);
      expect(storedNow().containsKey('hidden'), isFalse);

      // And after one more start it is still back.
      await tester.pumpWidget(const SizedBox());
      service = await start();
      expect(find.text(adviceTitle), findsOneWidget);
      expect(find.text(noteHidden), findsNothing);
      expect(service.measurement!.hidden, isEmpty);
    });

    testWidgets('is not there for a few megabytes, and not without the '
        'models', (tester) async {
      for (final data in [
        VolumeViewData(measurement: sampleMeasurement()),
        withModels(adviceThreshold - 1),
        // Not known to be measured at all.
        const VolumeViewData(measurement: null, measuring: {models}),
      ]) {
        await pumpView(tester, data);
        expect(find.text(adviceTitle), findsNothing);
        expect(find.text(modelsName), findsNothing);
        expect(find.text(openSettings), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('in the tab of the app: shown where macOS has the switch, '
        'and its button opens the page of Apple Intelligence', (tester) async {
      final opened = <String>[];
      final opener = SystemSettings.opener;
      SystemSettings.opener = (url) async => opened.add(url);
      addTearDown(() {
        SystemSettings.opener = opener;
        VolumeService.useForTesting(null);
        BackgroundTabs.current = BackgroundTab.running;
      });
      // Measured, as with Full Disk Access, and refused, as without.
      for (final measurement in [
        sampleMeasurement()..bytes[models] = 9700000000,
        sampleMeasurement()..unreadable.add(models),
      ]) {
        final isMeasured = measurement.bytes.containsKey(models);
        // macOS 27 has no switch, so what was stored is not shown.
        for (final (macOS, isShown) in [(15, true), (26, true), (27, false)]) {
          VolumeService.useForTesting(storedService(measurement, macOS: macOS));
          BackgroundTabs.current = BackgroundTab.volume;
          await pumpInWindow(tester, const BackgroundTabs());
          await scrollToEnd(tester);
          final reason = 'macOS $macOS, measured: $isMeasured';
          expect(
            find.text(adviceTitle),
            isShown ? findsOneWidget : findsNothing,
            reason: reason,
          );
          expect(
            find.text(unmeasured),
            isShown && !isMeasured ? findsOneWidget : findsNothing,
            reason: reason,
          );
          expect(
            sizeText('≈9,7 GB'),
            isShown && isMeasured ? findsOneWidget : findsNothing,
            reason: reason,
          );
          if (isShown) {
            await tester.tap(find.widgetWithText(TextButton, openSettings));
            await tester.pump();
          }
          await tester.pumpWidget(const SizedBox());
        }
      }
      expect(
        opened,
        List.filled(
          4,
          'x-apple.systempreferences:com.apple.Siri-Settings.extension',
        ),
      );
    });
  });
}
