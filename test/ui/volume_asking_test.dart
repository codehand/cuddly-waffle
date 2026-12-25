import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';
import 'package:cuddly_waffle/ui/volume_dialog.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';
import 'package:cuddly_waffle/ui/volume_view.dart';

import 'support/harness.dart';
import 'volume_view_golden_test.dart' show sampleMeasurement;

/// What the Volume tab says while macOS asks its owner whether the app may
/// look into the cache of photo analysis, and after a no (issue #7). What
/// the service makes of the question and of its answers:
/// test/volume_asking_test.dart.
const String id = 'photo-analysis';
const String name = 'Bản sao dở dang của phân tích ảnh macOS';
const String asking = 'macOS đang hỏi bạn';
const String refused = 'macOS không cho đọc';
const int bytes = 48000000000;

final VolumeEntry entry = entryOf(id)!;

/// macOS asks, and nothing is known about the folder. What an earlier run
/// of the app knew, the service has dropped by then.
VolumeViewData whileAsking() =>
    VolumeViewData(measurement: sampleMeasurement(), asking: const {id});

class Pressed {
  final List<ClearSubject> cleared = [];
  int measuredAgain = 0;
}

Future<Pressed> pumpView(
  WidgetTester tester,
  VolumeViewData data, {
  Size size = const Size(1000, 700),
}) async {
  final pressed = Pressed();
  await pumpInWindow(
    tester,
    VolumeView(
      data: data,
      onRemeasure: () => pressed.measuredAgain++,
      onClear: pressed.cleared.add,
      onAddFolder: () {},
      onRemoveFolder: (_) {},
    ),
    size: size,
  );
  return pressed;
}

/// A size in the column of sizes, which is drawn digit by digit.
Finder sizeText(String size) => find.byWidgetPredicate(
  (widget) => widget is TabularText && widget.text == size,
);

Widget dialog(ClearRun run) => Center(
  child: ClearDialogContent(
    subject: FolderSubject(entry, bytes),
    run: run,
    onCancel: () {},
    onConfirm: () {},
    onClose: () {},
    onStopGradle: () {},
  ),
);

/// The Mac speaks [language], and so does the app.
void speak(UiLanguage language) {
  Language.languagesOfMacForTesting = [language.name];
  Language.instance.reset(language);
}

void main() {
  setUpAll(() async {
    await loadFonts(allJapaneseWeights: true);
    useTolerantGoldens();
  });

  tearDown(() {
    Language.languagesOfMacForTesting = ['vi-VN'];
    Language.instance.reset();
  });

  group('while macOS waits for its answer', () {
    goldenTest('the row says so: first, without a size and without a button, '
        'and the rest of the tab is as ever', (tester) async {
      for (final width in [1000, 700]) {
        final pressed = await pumpView(
          tester,
          whileAsking(),
          size: Size(width.toDouble(), 700),
        );
        expect(find.text(asking), findsOneWidget);
        // Before every row with a size: its owner has something to do there.
        expect(
          tester.getRect(find.text(name)).top,
          lessThan(tester.getRect(find.text('Bộ nhớ đệm build của Go')).top),
        );
        expect(find.text(refused), findsNothing);
        // The words stand where the sizes of the other rows end.
        expect(
          tester.getRect(find.text(asking)).right,
          closeTo(tester.getRect(sizeText('≈21 GB')).right, 1),
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == '$name, $asking',
          ),
          findsOneWidget,
          reason: 'a screen reader hears the same',
        );

        // The tab is not measuring any more: it says when it did, and the
        // button that measures again can be pressed.
        expect(find.textContaining('Đang đo'), findsNothing);
        expect(
          find.textContaining(
            VolumeStrings.measuredWhen(sampleMeasurement().at!),
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Đo lại'));
        expect(pressed.measuredAgain, 1);

        // One row less has a button, and every button asks about its own
        // row.
        final buttons = find.widgetWithText(TextButton, 'Dọn');
        expect(buttons, findsNWidgets(VolumeView.rowsBeforeMore - 1));
        for (final element in buttons.evaluate().toList()) {
          await tester.tap(find.byWidget(element.widget));
        }
        expect(
          [
            for (final subject in pressed.cleared)
              (subject as FolderSubject).entry.id,
          ],
          ['go-build', 'go-mod', 'gradle'],
        );

        // Opened, the row says what macOS asks and where to look for it.
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            'macOS đang hỏi có cho brainrot truy cập dữ liệu của app khác '
            'không, vì thư mục này thuộc về một chương trình khác.',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('có thể nó nằm sau một cửa sổ khác'),
          findsOneWidget,
        );
        expect(find.textContaining('macOS không cho brainrot'), findsNothing);
        expect(find.textContaining('*/*/*.tmp.*.bundle'), findsOneWidget);
        await expectGolden('volume_photo_analysis_asking_$width');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a folder that was never measured has the same row', (
      tester,
    ) async {
      await pumpView(tester, whileAsking());
      expect(find.text(name), findsOneWidget);
      expect(find.text(asking), findsOneWidget);
      // And goes back to none when the question is gone and nothing is
      // there.
      await pumpView(tester, VolumeViewData(measurement: sampleMeasurement()));
      expect(find.text(name), findsNothing);
      expect(find.text(asking), findsNothing);
    });

    testWidgets('in every language the name is whole and the words stand on '
        'one line, also in the narrow window', (tester) async {
      for (final language in UiLanguage.values) {
        speak(language);
        for (final width in [1000, 700]) {
          await pumpView(
            tester,
            whileAsking(),
            size: Size(width.toDouble(), 700),
          );
          final reason = '${language.name} at $width';
          final shownName = find.text(VolumeStrings.name(id));
          final words = find.text(VolumeStrings.asking);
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

          await tester.tap(shownName);
          await tester.pumpAndSettle();
          expect(
            find.text(VolumeStrings.askingMeaning),
            findsOneWidget,
            reason: reason,
          );
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('a chosen folder says so beside its name, and nobody says '
        'that it holds no project', (tester) async {
      const folders = ['Documents/games', 'work'];
      for (final language in UiLanguage.values) {
        speak(language);
        await pumpView(
          tester,
          VolumeViewData(
            measurement: sampleMeasurement(),
            searchFolders: folders,
            askingFolders: const {'Documents/games'},
            searchTroubles: const {'work': FolderTrouble.missing},
            unityProjects: const [],
          ),
        );
        final folder = find.text('~/Documents/games');
        final words = find.text(VolumeStrings.asking);
        await tester.ensureVisible(folder);
        await tester.pump();
        expect(words, findsOneWidget, reason: language.name);
        expect(
          tester.getRect(words).left,
          greaterThan(tester.getRect(folder).right),
          reason: language.name,
        );
        expect(
          tester.getCenter(words).dy,
          closeTo(tester.getCenter(folder).dy, 2),
          reason: language.name,
        );
        // Nowhere could the app look: one folder is gone, macOS asks about
        // the other.
        expect(find.text(VolumeStrings.unityNoneFound), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }

      // Where it could look into another folder and found nothing, it says
      // so as before.
      speak(UiLanguage.vi);
      await pumpView(
        tester,
        VolumeViewData(
          measurement: sampleMeasurement(),
          searchFolders: folders,
          askingFolders: const {'Documents/games'},
          unityProjects: const [],
        ),
      );
      expect(find.text(VolumeStrings.unityNoneFound), findsOneWidget);
    });

    goldenTest('the dialog says so while its check waits, and can still be '
        'called off', (tester) async {
      var calledOff = 0;
      for (final language in UiLanguage.values) {
        speak(language);
        await pumpInWindow(
          tester,
          // Holds the turning circle still.
          TickerMode(
            enabled: false,
            child: Center(
              child: ClearDialogContent(
                subject: FolderSubject(entry, bytes),
                run: ClearRun.forTesting(
                  entryId: id,
                  phase: ClearPhase.checking,
                  isAsking: true,
                ),
                onCancel: () => calledOff++,
                onConfirm: () {},
                onClose: () {},
                onStopGradle: () {},
              ),
            ),
          ),
        );
        expect(
          find.text(VolumeStrings.askingNow),
          findsOneWidget,
          reason: language.name,
        );
        expect(find.text(VolumeStrings.checking), findsNothing);
        await tester.tap(find.widgetWithText(TextButton, VolumeStrings.cancel));
        if (language == UiLanguage.vi) {
          expect(
            find.text(
              'macOS đang hỏi có cho brainrot đọc thư mục này không. Hãy trả '
              'lời câu hỏi đó, có thể nó nằm sau một cửa sổ khác. Sau đó '
              'việc kiểm tra sẽ tiếp tục.',
            ),
            findsOneWidget,
          );
          await expectGolden('volume_dialog_photo_analysis_asking_1000');
        }
        await tester.pumpWidget(const SizedBox());
      }
      expect(calledOff, UiLanguage.values.length);

      // Without a question it checks as ever.
      speak(UiLanguage.vi);
      await pumpInWindow(
        tester,
        TickerMode(
          enabled: false,
          child: dialog(
            ClearRun.forTesting(entryId: id, phase: ClearPhase.checking),
          ),
        ),
      );
      expect(find.text(VolumeStrings.checking), findsOneWidget);
      expect(find.text(VolumeStrings.askingNow), findsNothing);
    });
  });

  group('after a no', () {
    VolumeViewData closed() =>
        VolumeViewData(measurement: sampleMeasurement()..unreadable.add(id));

    testWidgets('the opened row says how long the answer holds, how to be '
        'asked again, and the one place in System Settings', (tester) async {
      await pumpView(tester, closed());
      expect(find.text(refused), findsOneWidget);
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'macOS không cho brainrot đọc thư mục này vì nó thuộc về một chương '
          'trình khác, nên chưa biết ở đây có bao nhiêu. Nếu bạn đã từ chối '
          'khi macOS hỏi, câu trả lời đó có hiệu lực đến khi brainrot thoát. '
          'Muốn được hỏi lại, hãy thoát brainrot, mở lại rồi bấm "Đo lại". '
          'Trong Cài đặt hệ thống chỉ có Quyền riêng tư & Bảo mật › Quyền '
          'truy cập đầy đủ vào ổ đĩa mở được thư mục này, nhưng nó mở nhiều '
          'hơn thế rất nhiều, và brainrot không cần đến nó.',
        ),
        findsOneWidget,
      );
      // No button that leads there: the app does not ask for that access.
      expect(find.text(VolumeStrings.openSystemSettings), findsNothing);
    });

    testWidgets('in every language, with the names the Mac itself has for '
        'System Settings and its pages', (tester) async {
      for (final language in UiLanguage.values) {
        for (final ofMac in UiLanguage.values) {
          // The app in one language on a Mac in another: the names follow
          // the Mac, because that is what stands in System Settings.
          Language.languagesOfMacForTesting = [ofMac.name];
          Language.instance.reset(language);
          final reason = '${language.name} on a Mac in ${ofMac.name}';
          final words = VolumeStrings.unreadableMeaning;
          final names = UiStrings.ofMac;
          expect(words, isNot(contains('{')), reason: reason);
          expect(words, contains(VolumeStrings.remeasure), reason: reason);
          expect(words, contains(names.systemSettings), reason: reason);
          expect(words, contains(names.privacyAndSecurity), reason: reason);
          expect(words, contains(names.fullDiskAccess), reason: reason);
          expect(names.fullDiskAccess, switch (ofMac) {
            UiLanguage.vi => 'Quyền truy cập đầy đủ vào ổ đĩa',
            UiLanguage.en => 'Full Disk Access',
            UiLanguage.ja => 'フルディスクアクセス',
            UiLanguage.ru => 'Полный доступ к диску',
          }, reason: reason);
          if (language != ofMac) continue;

          await pumpView(tester, closed());
          await tester.tap(find.text(VolumeStrings.name(id)));
          await tester.pumpAndSettle();
          expect(find.text(words), findsOneWidget, reason: reason);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('the other rows are as they were', (tester) async {
      final pressed = await pumpView(tester, closed());
      for (final (row, size) in [
        ('Bộ nhớ đệm build của Go', '≈21 GB'),
        ('Kho module Go đã tải', '≈11 GB'),
      ]) {
        expect(find.text(row), findsOneWidget);
        expect(sizeText(size), findsOneWidget);
      }
      final buttons = find.widgetWithText(TextButton, 'Dọn');
      expect(buttons, findsNWidgets(VolumeView.rowsBeforeMore - 1));
      await tester.tap(buttons.first);
      expect((pressed.cleared.single as FolderSubject).entry.id, 'go-build');
      await tester.tap(find.text('Đo lại'));
      expect(pressed.measuredAgain, 1);
    });
  });
}
