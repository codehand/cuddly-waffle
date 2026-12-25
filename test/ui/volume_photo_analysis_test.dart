import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/volume_dialog.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';
import 'package:cuddly_waffle/ui/volume_view.dart';

import 'support/harness.dart';
import 'volume_view_golden_test.dart' show sampleMeasurement;

/// The row of the copies that the photo analysis of macOS leaves behind: with
/// a size, and when macOS keeps their folder closed. The sizes are made up.
const String id = 'photo-analysis';
const String name = 'Bản sao dở dang của phân tích ảnh macOS';
const String refused = 'macOS không cho đọc';
const int bytes = 48000000000;

final VolumeEntry entry = entryOf(id)!;

VolumeMeasurement measuredCopies() => sampleMeasurement()..bytes[id] = bytes;

VolumeMeasurement closedFolder() => sampleMeasurement()..unreadable.add(id);

Future<List<ClearSubject>> pumpView(
  WidgetTester tester,
  VolumeMeasurement measurement, {
  Size size = const Size(1000, 700),
}) async {
  final asked = <ClearSubject>[];
  await pumpInWindow(
    tester,
    VolumeView(
      data: VolumeViewData(measurement: measurement),
      // As in the app, where the button that measures again can be pressed,
      // and the one that opens the folder chooser.
      onRemeasure: () {},
      onClear: asked.add,
      onAddFolder: () {},
    ),
    size: size,
  );
  return asked;
}

/// A size in the column of sizes, which is drawn digit by digit.
Finder sizeText(String size) => find.byWidgetPredicate(
  (widget) => widget is TabularText && widget.text == size,
);

Widget dialog(ClearRun? run) => Center(
  child: ClearDialogContent(
    subject: FolderSubject(entry, bytes),
    run: run,
    onCancel: () {},
    onConfirm: () {},
    onClose: () {},
    onStopGradle: () {},
  ),
);

void main() {
  setUpAll(() async {
    await loadFonts(allJapaneseWeights: true);
    useTolerantGoldens();
  });

  goldenTest('the copies have a row with their size, and the opened row '
      'says where they lie and what stays', (tester) async {
    final asked = await pumpView(tester, measuredCopies());
    // The largest of the sample, so the first.
    expect(
      tester.getRect(find.text(name)).top,
      lessThan(tester.getRect(find.text('Bộ nhớ đệm build của Go')).top),
    );
    expect(sizeText('≈48 GB'), findsOneWidget);

    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
    expect(
      find.text(
        '~/Library/Containers/com.apple.mediaanalysisd/Data/Library/Caches'
        '/com.apple.mediaanalysisd/com.apple.e5rt.e5bundlecache'
        '/*/*/*.tmp.*.bundle',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Model đã hoàn tất được giữ nguyên'),
      findsOneWidget,
    );
    expect(find.textContaining('macOS không cho'), findsNothing);
    await expectGolden('volume_photo_analysis_1000');

    // Its button asks about this entry, with the size of the row.
    await tester.tap(find.widgetWithText(TextButton, 'Dọn').first);
    final subject = asked.single as FolderSubject;
    expect(subject.entry, entry);
    expect(subject.bytes, bytes);
  });

  goldenTest('a folder that macOS keeps closed has a row that says so, '
      'without a size and without a button', (tester) async {
    for (final width in [1000, 700]) {
      final asked = await pumpView(
        tester,
        closedFolder(),
        size: Size(width.toDouble(), 700),
      );
      expect(find.text(refused), findsOneWidget);
      // Before every row with a size: nobody knows how large it is.
      expect(
        tester.getRect(find.text(name)).top,
        lessThan(tester.getRect(find.text('Bộ nhớ đệm build của Go')).top),
      );
      // Nothing is promised for it and nothing is offered: one row less has
      // a button, and the words stand where the sizes of the others end.
      final buttons = find.widgetWithText(TextButton, 'Dọn');
      expect(buttons, findsNWidgets(VolumeView.rowsBeforeMore - 1));
      expect(
        tester.getRect(find.text(refused)).right,
        closeTo(tester.getRect(sizeText('≈21 GB')).right, 1),
      );
      expect(
        tester.getRect(buttons.first).top,
        greaterThan(tester.getRect(find.text(refused)).bottom),
        reason: 'the first button belongs to the row below',
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == '$name, $refused',
        ),
        findsOneWidget,
        reason: 'a screen reader hears the same',
      );
      for (final element in buttons.evaluate().toList()) {
        await tester.tap(find.byWidget(element.widget));
      }
      expect(
        [for (final subject in asked) (subject as FolderSubject).entry.id],
        ['go-build', 'go-mod', 'gradle'],
        reason: 'every button asks about its own row',
      );

      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('macOS không cho brainrot đọc thư mục này'),
        findsOneWidget,
      );
      expect(find.textContaining('rồi bấm "Đo lại"'), findsOneWidget);
      expect(find.textContaining('*/*/*.tmp.*.bundle'), findsOneWidget);
      await expectGolden('volume_photo_analysis_closed_$width');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('in every language the name is whole and the words stand on '
      'one line, also in the narrow window', (tester) async {
    addTearDown(() => Language.instance.reset());
    for (final language in UiLanguage.values) {
      Language.instance.reset(language);
      for (final width in [1000, 700]) {
        await pumpView(
          tester,
          closedFolder(),
          size: Size(width.toDouble(), 700),
        );
        final reason = '${language.name} at $width';
        final shownName = find.text(VolumeStrings.name(id));
        final words = find.text(VolumeStrings.unreadable);
        expect(shownName, findsOneWidget, reason: reason);
        expect(words, findsOneWidget, reason: reason);
        expect(
          tester.renderObject<RenderParagraph>(shownName).didExceedMaxLines,
          isFalse,
          reason: reason,
        );
        expect(
          tester.getSize(words).height,
          lessThan(tester.getSize(shownName).height * 1.5),
          reason: reason,
        );
        expect(tester.getRect(words).right, lessThan(width), reason: reason);
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  group('the dialog', () {
    goldenTest('asks with the place of the copies and what stays', (
      tester,
    ) async {
      await pumpInWindow(tester, dialog(null));
      expect(
        find.text('Dọn bản sao dở dang của phân tích ảnh macOS?'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Khoảng 48 GB trong ~/Library/Containers/com.apple.mediaanalysisd/',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('/*/*/*.tmp.*.bundle sẽ bị xoá hẳn'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Model đã hoàn tất được giữ nguyên'),
        findsOneWidget,
      );
      await expectGolden('volume_dialog_photo_analysis_confirm_1000');
    });

    goldenTest('says how many copies stayed, without blaming a program '
        'nobody can close', (tester) async {
      await pumpInWindow(
        tester,
        dialog(
          ClearRun.forTesting(
            entryId: id,
            phase: ClearPhase.done,
            expectedBytes: bytes,
            deletedFiles: 5210,
            deletedBytes: 47800000000,
            freedBytes: 47800000000,
            skippedInUse: 3,
            usedBy: const ['mediaanalysisd'],
          ),
        ),
      );
      expect(
        find.text('Giữ lại 3 bản sao đang được dùng hoặc vừa được ghi.'),
        findsOneWidget,
      );
      expect(find.textContaining('gói'), findsNothing);
      await expectGolden('volume_dialog_photo_analysis_kept_1000');
    });

    testWidgets('says when to try again while every copy is in use or just '
        'written', (tester) async {
      for (final usedBy in [
        const <String>[],
        const ['mediaanalysisd'],
      ]) {
        await pumpInWindow(
          tester,
          dialog(
            ClearRun.forTesting(
              entryId: id,
              phase: ClearPhase.inUse,
              usedBy: usedBy,
            ),
          ),
        );
        expect(
          find.text(
            'Chưa dọn: các bản sao này đang được dùng hoặc vừa được ghi. '
            'Thử lại sau ít phút.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Đóng chương trình'), findsNothing);
        expect(find.text('Dừng Gradle rồi dọn'), findsNothing);
        expect(find.widgetWithText(TextButton, 'Đóng'), findsOneWidget);
      }
    });

    testWidgets('says that macOS kept the folder closed', (tester) async {
      await pumpInWindow(
        tester,
        dialog(
          ClearRun.forTesting(
            entryId: id,
            phase: ClearPhase.refused,
            trouble: ClearTrouble.unreadable,
          ),
        ),
      );
      expect(
        find.text('macOS không cho đọc thư mục này, nên chưa dọn gì cả.'),
        findsOneWidget,
      );
    });
  });
}
