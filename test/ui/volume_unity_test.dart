import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/places.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/unity_folders.dart';
import 'package:cuddly_waffle/ui/volume_dialog.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';
import 'package:cuddly_waffle/ui/volume_view.dart';

import '../support/whole_app.dart';
import 'support/harness.dart';
import 'volume_view_golden_test.dart'
    show
        sampleClosedProject,
        sampleMeasurement,
        sampleProjects,
        sampleSearchFolders,
        withProjects;
import 'volume_whole_app_test.dart' show arrives, realService;

/// The `Library` folders of Unity projects, section 1 of issue #4, as the tab
/// shows them: one line that offers to choose folders, the chosen folders
/// below both groups, one row per project among the caches, and the dialog
/// that names the project before anything is deleted. Every project, folder
/// and size is made up.
const String unity = VolumeEntry.unityId;

/// What the rows of the sample take up together.
final int sampleProjectsBytes = unityBytes(sampleProjects);

const String spaceGame = 'Library của dự án Unity space-game';
const String offer =
    'Có dự án Unity? Chọn thư mục chứa chúng để dọn thư mục Library của '
    'từng dự án.';
const String chooseFolder = 'Chọn thư mục…';
const String addFolder = 'Thêm thư mục…';
const String lookingIn =
    'Tìm dự án Unity trong các thư mục này, sâu tối đa 4 cấp:';
const String noneFound =
    'Chưa thấy dự án Unity nào có thư mục Library từ 50 MB trở lên.';
const String consequence =
    'Unity tạo lại thư mục Library khi bạn mở dự án lần sau; lần mở đó sẽ '
    'chậm, vì Unity phải nhập và biên dịch lại mọi thứ. Chỉ những gì nằm '
    'trong Library bị xoá; Assets, Packages, ProjectSettings, UserSettings, '
    'Build và mọi thứ khác của dự án được giữ nguyên.';

/// What the view was asked to do, in the order of the presses.
class Asked {
  final List<ClearSubject> cleared = [];
  final List<String> removed = [];
  int chooser = 0;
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
      onAddFolder: () => asked.chooser++,
      onRemoveFolder: asked.removed.add,
    ),
    size: size,
  );
  return asked;
}

/// A size in the column of sizes, which is drawn digit by digit.
Finder sizeText(String size) => find.byWidgetPredicate(
  (widget) => widget is TabularText && widget.text == size,
);

Future<void> scrollToEnd(WidgetTester tester) async {
  await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -3000));
  await tester.pumpAndSettle();
}

Widget dialog(ClearRun? run, {UnityProject? project, String? name}) => Center(
  child: ClearDialogContent(
    subject: UnitySubject(
      project ?? sampleProjects.first,
      name ?? 'space-game',
    ),
    run: run,
    onCancel: () {},
    onConfirm: () {},
    onClose: () {},
    onStopGradle: () {},
  ),
);

ClearRun runIn(
  ClearPhase phase, {
  ClearTrouble? trouble,
  List<String> usedBy = const [],
  int? freed,
}) => ClearRun.forTesting(
  entryId: unity,
  phase: phase,
  trouble: trouble,
  usedBy: usedBy,
  expectedBytes: 9400000000,
  deletedFiles: freed == null ? 0 : 48112,
  deletedBytes: freed ?? 0,
  freedBytes: freed,
);

/// A Unity project on the disk whose Library is large enough for a row.
String projectOnDisk(Directory home, String relative) {
  final path = '${home.path}/$relative';
  for (final inside in [
    'Assets/Scenes/Main.unity',
    'Packages/manifest.json',
    'ProjectSettings/ProjectVersion.txt',
    'UserSettings/EditorUserSettings.asset',
    'Build/game.app/Contents/MacOS/game',
  ]) {
    File('$path/$inside')
      ..createSync(recursive: true)
      ..writeAsStringSync('keep $inside');
  }
  File('$path/Library/Artifacts/imported.bin')
    ..createSync(recursive: true)
    ..writeAsBytesSync(List.filled(60 * 1000 * 1000, 7));
  return path;
}

void main() {
  setUpAll(() async {
    await loadFonts();
    useTolerantGoldens();
  });

  group('before a folder is chosen', () {
    goldenTest('the tab offers it in one quiet line below both groups, and '
        'nothing else about Unity', (tester) async {
      for (final width in [1000, 700]) {
        final asked = await pumpView(
          tester,
          VolumeViewData(measurement: sampleMeasurement()),
          size: Size(width.toDouble(), 700),
        );
        // Nothing changed above the fold: no row, no warning, no number.
        expect(find.textContaining('Unity'), findsOneWidget);
        expect(
          find.text(
            VolumeStrings.diskClearable(sampleMeasurement().clearableBytes),
          ),
          findsOneWidget,
        );
        await scrollToEnd(tester);
        expect(find.text(offer), findsOneWidget);
        expect(
          tester.getRect(find.text(offer)).top,
          greaterThan(tester.getRect(find.text('Docker')).bottom),
        );
        expect(find.text(lookingIn), findsNothing);
        expect(find.text(noneFound), findsNothing);
        await expectGolden('volume_unity_offer_$width');

        // One button, which opens the folder chooser and clears nothing.
        final line = find.byType(UnityFolders);
        expect(
          find.descendant(of: line, matching: find.byType(TextButton)),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(TextButton, chooseFolder));
        expect(asked.chooser, 1);
        expect(asked.cleared, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('is also offered while nothing else was found, and not '
        'where the tab cannot measure at all', (tester) async {
      await pumpView(
        tester,
        VolumeViewData(
          measurement: VolumeMeasurement(
            at: DateTime(2026, 12, 23, 15, 5),
            bytes: {},
          ),
        ),
      );
      expect(find.text(offer), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      for (final data in const [
        VolumeViewData(measurement: null, available: false),
        VolumeViewData(measurement: null, measuring: {'go-build'}),
      ]) {
        await pumpView(tester, data);
        expect(find.byType(UnityFolders), findsNothing);
        expect(find.textContaining('Unity'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('the projects', () {
    goldenTest('have a row each among what can be cleared, by size, with '
        'the folder and what clearing costs', (tester) async {
      for (final width in [1000, 700]) {
        final asked = await pumpView(
          tester,
          withProjects(),
          size: Size(width.toDouble(), 700),
        );
        // Their sum counts as clearable, like every cache.
        expect(
          find.text(
            VolumeStrings.diskClearable(
              sampleMeasurement().clearableBytes + sampleProjectsBytes,
            ),
          ),
          findsOneWidget,
        );
        // The largest of them is the fourth row, after three caches.
        expect(find.text(spaceGame), findsOneWidget);
        expect(sizeText('≈9,4 GB'), findsOneWidget);
        expect(
          tester.getRect(find.text(spaceGame)).top,
          greaterThan(tester.getRect(find.text('Bộ nhớ đệm Gradle')).bottom),
        );
        expect(
          find.widgetWithText(TextButton, 'Dọn'),
          findsNWidgets(VolumeView.rowsBeforeMore),
        );
        // Behind the line for the rest: eight caches and two more projects.
        final more = VolumeStrings.showMore(
          10,
          sampleMeasurement().clearableBytes -
              21400000000 -
              11200000000 -
              9800000000 +
              8800000000 +
              8600000000,
        );
        expect(find.text(more), findsOneWidget);

        await tester.ensureVisible(find.text(spaceGame));
        await tester.pumpAndSettle();
        await tester.tap(find.text(spaceGame));
        await tester.pumpAndSettle();
        expect(
          find.text('~/Projects/games/space-game/Library'),
          findsOneWidget,
        );
        expect(find.text(consequence), findsOneWidget);
        // With the cache above it at the upper edge: the row, what it says
        // when open, and the line for the rest.
        await tester.ensureVisible(find.text('Bộ nhớ đệm Gradle'));
        await tester.pumpAndSettle();
        await expectGolden('volume_unity_projects_$width');

        // Its button asks about this project, by what the tab found.
        final row = find.ancestor(
          of: find.text(spaceGame),
          matching: find.byType(Stack),
        );
        await tester.tap(
          find.descendant(
            of: row.first,
            matching: find.widgetWithText(TextButton, 'Dọn'),
          ),
        );
        final subject = asked.cleared.single as UnitySubject;
        expect(identical(subject.project, sampleProjects.first), isTrue);
        expect(subject.name, 'space-game');

        // Two worktrees of one project are two rows, each called by one
        // folder more; the project that is too small has none.
        await tester.ensureVisible(find.text(more));
        await tester.pumpAndSettle();
        await tester.tap(find.text(more));
        await tester.pumpAndSettle();
        for (final name in [
          'Library của dự án Unity hotfix/unity',
          'Library của dự án Unity main/unity',
        ]) {
          expect(find.text(name), findsOneWidget, reason: name);
        }
        expect(sizeText('≈8,8 GB'), findsOneWidget);
        expect(sizeText('≈8,6 GB'), findsOneWidget);
        expect(find.textContaining('tiny-prototype'), findsNothing);
        expect(
          tester.getRect(find.text('Library của dự án Unity main/unity')).top,
          lessThan(tester.getRect(find.text('Bộ nhớ đệm npm')).top),
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a screen reader hears which project a row and its button '
        'are about', (tester) async {
      await pumpView(tester, withProjects());
      expect(
        find.bySemanticsLabel('Library của dự án Unity space-game, ≈9,4 GB'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Dọn Library của dự án Unity space-game'),
        findsOneWidget,
      );
    });

    testWidgets('a Library that could not be read has a row that says so: '
        'first, without a size and without a button', (tester) async {
      const name = 'Library của dự án Unity closed-game';
      final asked = await pumpView(
        tester,
        VolumeViewData(
          measurement: withProjects().measurement,
          searchFolders: sampleSearchFolders,
          unityProjects: const [...sampleProjects, sampleClosedProject],
        ),
      );
      expect(find.text(name), findsOneWidget);
      // Before every row that has a size: it may be the largest.
      expect(
        tester.getRect(find.text(name)).top,
        lessThan(tester.getRect(find.text('Bộ nhớ đệm build của Go')).top),
      );
      expect(
        find.bySemanticsLabel('$name, macOS không cho đọc'),
        findsOneWidget,
      );
      final row = find.ancestor(
        of: find.text(name),
        matching: find.byType(Stack),
      );
      expect(
        find.descendant(
          of: row.first,
          matching: find.text('macOS không cho đọc'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row.first, matching: find.text('Dọn')),
        findsNothing,
      );
      // Nothing is promised for it: the sum is that of the other projects.
      expect(
        find.text(
          VolumeStrings.diskClearable(
            sampleMeasurement().clearableBytes + sampleProjectsBytes,
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(find.text('~/Work/closed-game/Library'), findsOneWidget);
      expect(
        find.text(
          'brainrot không đọc được thư mục này, nên chưa biết ở đây có bao '
          'nhiêu.',
        ),
        findsOneWidget,
      );
      expect(asked.cleared, isEmpty);
    });

    testWidgets('while another clearing runs, or in a build that may only '
        'look, their buttons wait', (tester) async {
      for (final data in [
        VolumeViewData(
          measurement: withProjects().measurement,
          searchFolders: sampleSearchFolders,
          unityProjects: sampleProjects,
          clearingBusy: true,
        ),
        VolumeViewData(
          measurement: withProjects().measurement,
          searchFolders: sampleSearchFolders,
          unityProjects: sampleProjects,
          clearingEnabled: false,
        ),
      ]) {
        final asked = await pumpView(tester, data);
        final row = find.ancestor(
          of: find.text(spaceGame),
          matching: find.byType(Stack),
        );
        final button = find.descendant(
          of: row.first,
          matching: find.widgetWithText(TextButton, 'Dọn'),
        );
        expect(tester.widget<TextButton>(button).onPressed, isNull);
        await tester.tap(button, warnIfMissed: false);
        expect(asked.cleared, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a sum from before, without the names: no row yet, and the '
        'group says that it is looking', (tester) async {
      await pumpView(
        tester,
        VolumeViewData(
          measurement: withProjects().measurement,
          measuring: const {unity},
          searchFolders: sampleSearchFolders,
        ),
      );
      expect(find.textContaining('Library của dự án Unity'), findsNothing);
      expect(find.text('Đang đo…'), findsOneWidget);
      // What was measured before still counts.
      expect(
        find.text(
          VolumeStrings.diskClearable(
            sampleMeasurement().clearableBytes + sampleProjectsBytes,
          ),
        ),
        findsOneWidget,
      );
      await scrollToEnd(tester);
      expect(find.text(lookingIn), findsOneWidget);
      expect(find.text(noneFound), findsNothing);
    });
  });

  group('the chosen folders', () {
    goldenTest('stand below both groups, each with a button that takes it '
        'off the list, and say what could not be searched', (tester) async {
      for (final width in [1000, 700]) {
        final asked = await pumpView(
          tester,
          withProjects(
            troubles: const {'Documents/Unity': FolderTrouble.unreadable},
            refusal: FolderRefusal.home,
          ),
          size: Size(width.toDouble(), 700),
        );
        await scrollToEnd(tester);
        expect(find.text(offer), findsNothing);
        expect(find.text(lookingIn), findsOneWidget);
        for (final folder in sampleSearchFolders) {
          expect(find.text('~/$folder'), findsOneWidget, reason: folder);
        }
        expect(find.text('macOS không cho đọc'), findsOneWidget);
        expect(
          find.text(
            'Chưa thêm: đó là thư mục nhà của bạn hoặc thư mục chứa nó. App '
            'này không bao giờ tìm khắp thư mục nhà; hãy chọn thư mục chứa '
            'các dự án.',
          ),
          findsOneWidget,
        );
        expect(find.text(noneFound), findsNothing);
        await expectGolden('volume_unity_folders_$width');

        // One button per folder, and one that adds; none of them clears.
        expect(find.widgetWithText(TextButton, 'Bỏ'), findsNWidgets(3));
        expect(
          find.bySemanticsLabel('Bỏ ~/Work khỏi các thư mục tìm dự án Unity'),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(TextButton, 'Bỏ').at(1));
        expect(asked.removed, ['Work']);
        await tester.tap(find.widgetWithText(TextButton, addFolder));
        expect(asked.chooser, 1);
        expect(asked.cleared, isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('every reason for not taking a folder is said in plain '
        'words', (tester) async {
      for (final (refusal, words) in [
        (FolderRefusal.home, 'không bao giờ tìm khắp thư mục nhà'),
        (FolderRefusal.outside, 'nằm ngoài thư mục nhà của bạn'),
        (FolderRefusal.protected, 'nằm trong ~/Library hoặc Thùng rác'),
        (FolderRefusal.unusable, 'không phải là một thư mục thật của bạn'),
        (FolderRefusal.unreadable, 'macOS không cho brainrot đọc thư mục đó'),
      ]) {
        // Also when no folder was taken yet.
        await pumpView(
          tester,
          VolumeViewData(
            measurement: sampleMeasurement(),
            folderRefusal: refusal,
          ),
        );
        await scrollToEnd(tester);
        expect(find.text(offer), findsOneWidget);
        expect(
          find.textContaining(words),
          findsOneWidget,
          reason: refusal.name,
        );
        expect(find.textContaining('Chưa thêm: '), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('what is wrong with a folder stands beside it, and a folder '
        'that could not be searched does not count as holding nothing', (
      tester,
    ) async {
      await pumpView(
        tester,
        VolumeViewData(
          measurement: sampleMeasurement(),
          searchFolders: sampleSearchFolders,
          searchTroubles: const {
            'Projects/games': FolderTrouble.missing,
            'Work': FolderTrouble.unsafe,
            'Documents/Unity': FolderTrouble.unreadable,
          },
          unityProjects: const [],
        ),
      );
      await scrollToEnd(tester);
      for (final words in [
        'không còn thấy thư mục này',
        'không còn là thư mục thật của bạn',
        'macOS không cho đọc',
      ]) {
        expect(find.text(words), findsOneWidget, reason: words);
      }
      // Nowhere could the app look, so it does not say that nothing is there.
      expect(find.text(noneFound), findsNothing);
      await tester.pumpWidget(const SizedBox());

      // One folder was searched, and held nothing large enough for a row.
      await pumpView(
        tester,
        VolumeViewData(
          measurement: sampleMeasurement(),
          searchFolders: sampleSearchFolders,
          searchTroubles: const {
            'Work': FolderTrouble.unsafe,
            'Documents/Unity': FolderTrouble.unreadable,
          },
          unityProjects: [sampleProjects.last],
        ),
      );
      await scrollToEnd(tester);
      expect(find.text(noneFound), findsOneWidget);
      expect(find.textContaining('Library của dự án Unity'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      // Not said while the folders are still being searched, nor before.
      for (final data in [
        VolumeViewData(
          measurement: sampleMeasurement(),
          searchFolders: sampleSearchFolders,
          unityProjects: const [],
          measuring: const {unity},
        ),
        VolumeViewData(
          measurement: sampleMeasurement(),
          searchFolders: sampleSearchFolders,
        ),
      ]) {
        await pumpView(tester, data);
        await scrollToEnd(tester);
        expect(find.text(lookingIn), findsOneWidget);
        expect(find.text(noneFound), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('the dialog of a project', () {
    goldenTest('names the project and its folder, and says that Unity makes '
        'Library again and that the next opening is slow', (tester) async {
      await pumpInWindow(tester, dialog(null));
      expect(find.text('Dọn thư mục Library của dự án Unity?'), findsOneWidget);
      expect(find.text('space-game'), findsOneWidget);
      expect(find.text('~/Projects/games/space-game'), findsOneWidget);
      expect(
        find.text(
          'Khoảng 9,4 GB trong ~/Projects/games/space-game/Library sẽ bị xoá '
          'hẳn, không đưa vào Thùng rác và không hoàn tác được. $consequence',
        ),
        findsOneWidget,
      );
      // The safe button holds the focus.
      expect(find.widgetWithText(TextButton, 'Huỷ'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Xoá hẳn'), findsOneWidget);
      await expectGolden('volume_dialog_unity_confirm_1000');
    });

    testWidgets('a worktree is named by as much as its row, with its whole '
        'folder below', (tester) async {
      await pumpInWindow(
        tester,
        dialog(null, project: sampleProjects[2], name: 'main/unity'),
      );
      expect(find.text('main/unity'), findsOneWidget);
      expect(find.text('~/Work/maze-game/main/unity'), findsOneWidget);
      expect(
        find.textContaining(
          'Khoảng 8,6 GB trong ~/Work/maze-game/main/unity/Library',
        ),
        findsOneWidget,
      );
    });

    testWidgets('says which program has the project open', (tester) async {
      await pumpInWindow(
        tester,
        dialog(runIn(ClearPhase.inUse, usedBy: const ['Unity'])),
      );
      expect(
        find.text(
          'Chưa dọn: Unity đang dùng chỗ này. Đóng chương trình đó rồi thử '
          'lại.',
        ),
        findsOneWidget,
      );
      expect(find.text('Dừng Gradle rồi dọn'), findsNothing);
      expect(find.widgetWithText(TextButton, 'Đóng'), findsOneWidget);
    });

    goldenTest('says why a lock file that nobody holds still blocks, and '
        'when to try again', (tester) async {
      await pumpInWindow(
        tester,
        dialog(runIn(ClearPhase.refused, trouble: ClearTrouble.unityLocked)),
      );
      expect(
        find.text(
          'Chưa dọn: dự án này có tệp Temp/UnityLockfile, dấu hiệu là Unity '
          'đang mở nó, và chưa chắc đó là tệp sót lại sau khi Unity bị '
          'treo. Đóng Unity rồi thử lại; nếu Unity vừa bị treo, hãy thử lại '
          'sau 10 phút.',
        ),
        findsOneWidget,
      );
      await expectGolden('volume_dialog_unity_locked_1000');
    });

    testWidgets('says when the project is not what was found, when nobody '
        'knows what runs, and what became free', (tester) async {
      for (final (run, words) in [
        (
          runIn(ClearPhase.refused, trouble: ClearTrouble.unsafePath),
          'Thư mục không còn đúng như mong đợi, nên chưa dọn gì cả.',
        ),
        (
          runIn(ClearPhase.refused, trouble: ClearTrouble.checkFailed),
          'Không kiểm tra được có app nào đang dùng chỗ này không, nên chưa '
              'dọn gì cả.',
        ),
        (
          runIn(ClearPhase.refused, trouble: ClearTrouble.unreadable),
          'macOS không cho đọc thư mục này, nên chưa dọn gì cả.',
        ),
        (
          runIn(ClearPhase.done, freed: 9100000000),
          VolumeStrings.freed(9100000000),
        ),
      ]) {
        await pumpInWindow(tester, dialog(run));
        expect(find.text(words), findsOneWidget, reason: words);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('in the app', () {
    setUp(() => BackgroundTabs.current = BackgroundTab.running);
    tearDown(() {
      BackgroundTabs.current = BackgroundTab.running;
      VolumeService.useForTesting(null);
    });

    testWidgets('a folder is chosen with the folder chooser, its project '
        'gets a row, its Library goes after a word and nothing else of it, '
        'and the folder can be taken off again', (tester) async {
      final home = Directory.systemTemp.createTempSync('volume_unity_app');
      addTearDown(() => home.deleteSync(recursive: true));
      final project = projectOnDisk(home, 'Projects/space-game');
      final asked = <(String, String)>[];
      final answers = <String?>[home.path, '${home.path}/Projects'];
      VolumeService.useForTesting(
        realService(
          home,
          // An hour on: nothing here counts as written a moment ago.
          now: () => DateTime.now().add(const Duration(hours: 1)),
          chooseFolder: (message, button) async {
            asked.add((message, button));
            return answers.removeAt(0);
          },
        ),
      );

      final app = await WholeApp.start(tester, at: DateTime(2027, 1, 6, 9, 0));
      app.shell.go(AppPlace.background);
      await app.settle();
      await app.tap(find.text('Volume'));
      await arrives(tester, find.text(offer));
      expect(find.textContaining('space-game'), findsNothing);

      // The home folder itself is not taken, and the tab says why.
      await app.tap(find.text(chooseFolder));
      await arrives(tester, find.textContaining('Chưa thêm: '));
      expect(asked, [('Chọn thư mục chứa các dự án Unity', 'Chọn')]);
      expect(find.text(offer), findsOneWidget);

      // A folder in it is, and the project in it gets its row.
      await app.tap(find.text(chooseFolder));
      await arrives(tester, find.text(spaceGame));
      expect(find.textContaining('Chưa thêm: '), findsNothing);
      expect(find.text('~/Projects'), findsOneWidget);
      expect(find.text(lookingIn), findsOneWidget);

      // The dialog names the project and its folder; Enter does not delete.
      await app.tap(find.text('Dọn'));
      expect(find.text('Dọn thư mục Library của dự án Unity?'), findsOneWidget);
      expect(find.text('space-game'), findsOneWidget);
      expect(find.text('~/Projects/space-game'), findsOneWidget);
      expect(
        find.textContaining('trong ~/Projects/space-game/Library sẽ bị xoá'),
        findsOneWidget,
      );
      await app.tap(find.text('Xoá hẳn'));
      await arrives(tester, find.textContaining('Đã giải phóng'));
      expect(
        Directory('$project/Library').listSync(followLinks: false),
        isEmpty,
      );
      for (final kept in [
        'Assets/Scenes/Main.unity',
        'Packages/manifest.json',
        'ProjectSettings/ProjectVersion.txt',
        'UserSettings/EditorUserSettings.asset',
        'Build/game.app/Contents/MacOS/game',
      ]) {
        expect(File('$project/$kept').existsSync(), isTrue, reason: kept);
      }
      await app.tap(find.text('Đóng'));

      // Nothing is left to clear there, so the row goes and the tab says so.
      await arrives(tester, find.text(noneFound));
      expect(find.text(spaceGame), findsNothing);

      // Taking the folder off the list brings the one line back.
      await app.tap(find.text('Bỏ'));
      await arrives(tester, find.text(offer));
      expect(find.text('~/Projects'), findsNothing);
      expect(File('$project/Assets/Scenes/Main.unity').existsSync(), isTrue);
    });
  });
}
