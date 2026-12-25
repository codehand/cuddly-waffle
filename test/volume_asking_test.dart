import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'volume_more_places_test.dart' show allocatedIn;
import 'volume_photo_analysis_test.dart'
    show allocated, cacheOf, copyIn, entry, everythingIn, id, later;
import 'volume_service_test.dart'
    show fileOf, finished, idle, measured, serviceOf, tempHome;
import 'volume_unity_test.dart' show projectIn;

/// What the Volume tab does while macOS asks its owner whether the app may
/// look into a folder, and after each of the two answers (issue #7).
///
/// No test can bring up that question, and none may answer it. What stands
/// in for it is [questionOf]: the first look at a place waits for as long as
/// a file is there, in an isolate of its own, exactly where the real look
/// waits for macOS. "Allow" takes the file away. "Don't Allow" first closes
/// the folder with `chmod 000`, which is as close as a test gets to the
/// "Operation not permitted" of macOS, and then takes the file away.

/// How long a look may take here before macOS counts as asking. Long enough
/// for a look that nothing holds up on a busy runner; where one is late all
/// the same, the tab corrects itself as soon as it is back, so the tests
/// wait for what holds in the end.
const Duration soon = Duration(milliseconds: 400);

/// Stands in for the question of macOS. A first look at a path that ends in
/// [only], or every first look without it, writes a line to `<gate>.log` and
/// then waits for as long as the file [gate] is there.
///
/// Made here, at the top, so that nothing but the two words travels to the
/// isolate of the look.
void Function(String path) questionOf(String gate, {String? only}) => (path) {
  if (only != null && !path.endsWith(only)) return;
  File('$gate.log').writeAsStringSync('$path\n', mode: FileMode.append);
  while (File(gate).existsSync()) {
    sleep(const Duration(milliseconds: 5));
  }
};

/// The question of macOS about a place in [home], and its owner.
class Question {
  Question(Directory home, {this.only}) : gate = '${home.path}/.question';

  final String gate;
  final String? only;

  /// What the service gets as its `beforeLook`.
  void Function(String path) get hook => questionOf(gate, only: only);

  /// From now on macOS asks, and nobody answers.
  void ask() => File(gate).createSync();

  /// The owner answers. What the answer is, the folder says: open or closed.
  void answer() {
    if (File(gate).existsSync()) File(gate).deleteSync();
  }

  /// The first looks that were begun so far.
  int get looks {
    final log = File('$gate.log');
    return log.existsSync() ? log.readAsLinesSync().length : 0;
  }
}

/// The question, on the screen and unanswered from the start. When the test
/// ends it is answered, so that no look stays behind.
Question unanswered(Directory home, {String? only}) {
  final question = Question(home, only: only)..ask();
  addTearDown(question.answer);
  return question;
}

Future<void> until(bool Function() isSo, String what) async {
  final end = DateTime.now().add(const Duration(seconds: 30));
  while (!isSo()) {
    expect(DateTime.now().isBefore(end), isTrue, reason: 'never: $what');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// "Don't Allow": macOS keeps the folder of the copies closed.
void refuse(Directory home) =>
    Process.runSync('/bin/chmod', ['000', cacheOf(home)]);

/// A cache of Go beside the copies: one of the other rows.
String goBuildIn(Directory home) {
  final folder = '${home.path}/Library/Caches/go-build';
  fileOf('$folder/one.bin', size: 8192);
  return folder;
}

void main() {
  group('measuring', () {
    test('while macOS waits for its answer the entry says so, and nothing '
        'else waits for it', () async {
      final home = tempHome();
      copyIn(home);
      final goBuild = goBuildIn(home);
      final question = unanswered(home);
      final service = serviceOf(
        home,
        askingAfter: soon,
        beforeLook: question.hook,
      );

      await service.openTab();
      await until(() => service.asking.isNotEmpty, 'macOS is asking');
      expect(service.asking, {id});
      await idle(service);

      // The round is over without it: every other place has its number,
      // the tab is done measuring, and the button that measures again is
      // free.
      expect(service.measuring, isEmpty);
      expect(service.measurement!.at, isNotNull);
      expect(service.measurement!.bytes['go-build'], allocatedIn(goBuild));
      // Of the place itself nothing is known: neither a size nor a refusal.
      expect(service.measurement!.bytes.containsKey(id), isFalse);
      expect(service.measurement!.unreadable, isEmpty);

      // Measuring again measures the others again, and leaves the place
      // that waits alone: a second look would only wait beside the first.
      fileOf('$goBuild/two.bin', size: 16384);
      service.remeasure();
      expect(service.measuring, isNotEmpty);
      await idle(service);
      expect(service.measurement!.bytes['go-build'], allocatedIn(goBuild));
      expect(service.asking, {id});
      expect(question.looks, 1);
    });

    test('allowed, the entry is measured like every other', () async {
      final home = tempHome();
      final copy = copyIn(home);
      final goBuild = goBuildIn(home);
      final question = unanswered(home);
      final service = serviceOf(
        home,
        askingAfter: soon,
        beforeLook: question.hook,
      );
      var changes = 0;
      service.addListener(() => changes++);

      await service.openTab();
      await until(() => service.asking.contains(id), 'macOS is asking');
      await idle(service);
      final before = changes;

      question.answer();
      await until(
        () =>
            service.asking.isEmpty &&
            service.measuring.isEmpty &&
            service.measurement!.bytes.containsKey(id),
        'measured after the answer',
      );
      expect(service.measurement!.bytes[id], allocated(copy));
      expect(service.measurement!.unreadable, isEmpty);
      expect(service.measurement!.bytes['go-build'], allocatedIn(goBuild));
      expect(changes, greaterThan(before), reason: 'the tab is told');
    });

    test('refused, the entry says that macOS keeps the folder closed, and '
        'the other rows are as they were', () async {
      final home = tempHome();
      copyIn(home);
      final goBuild = goBuildIn(home);
      final question = unanswered(home);
      final service = serviceOf(
        home,
        askingAfter: soon,
        beforeLook: question.hook,
      );

      await service.openTab();
      await until(() => service.asking.contains(id), 'macOS is asking');
      await idle(service);
      final others = Map.of(service.measurement!.bytes);

      refuse(home);
      question.answer();
      await until(
        () =>
            service.asking.isEmpty &&
            service.measuring.isEmpty &&
            service.measurement!.unreadable.isNotEmpty,
        'said to be closed after the answer',
      );
      expect(service.measurement!.unreadable, {id});
      expect(service.measurement!.bytes, others);
      expect(service.measurement!.bytes['go-build'], allocatedIn(goBuild));
      // Like every folder that could not be read: first, and no part of
      // what can be cleared.
      service.measurement!.bytes['go-mod'] = 1 << 40;
      expect(service.measurement!.shown(VolumeGroup.clearNow).first, entry);
      expect(service.measurement!.clearableBytes, 1 << 40);

      // The no holds for as long as the app runs: measuring again finds the
      // folder closed, without a new question.
      service.remeasure();
      await until(
        () => service.measuring.isEmpty && service.asking.isEmpty,
        'measured again',
      );
      expect(service.measurement!.unreadable, {id});
    });

    test('an answer that comes while the tab is closed counts when it opens '
        'again', () async {
      final home = tempHome();
      final copy = copyIn(home);
      final goBuild = goBuildIn(home);
      final question = unanswered(home);
      final now = DateTime(2026, 12, 25, 9, 0);
      final service = serviceOf(
        home,
        now: () => now,
        askingAfter: soon,
        beforeLook: question.hook,
      );

      await service.openTab();
      await until(() => service.asking.contains(id), 'macOS is asking');
      await idle(service);
      final measuredBefore = service.measurement!.bytes['go-build'];
      service.closeTab();

      // Nothing is measured behind a closed tab, whatever the answer.
      question.answer();
      await until(() => service.asking.isEmpty, 'the look is back');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(service.measuring, isEmpty);
      expect(service.measurement!.bytes.containsKey(id), isFalse);

      // What is stored is fresh, so nothing else is measured again. The
      // place that had to wait is.
      fileOf('$goBuild/two.bin', size: 16384);
      await measured(service);
      expect(service.measurement!.bytes[id], allocated(copy));
      expect(service.measurement!.bytes['go-build'], measuredBefore);
    });

    test('leaving the tab and coming back while macOS asks starts no second '
        'look', () async {
      final home = tempHome();
      final copy = copyIn(home);
      final question = unanswered(home);
      final service = serviceOf(
        home,
        // Long enough to leave before the clock says that macOS is asking.
        askingAfter: const Duration(seconds: 1),
        beforeLook: question.hook,
      );

      await service.openTab();
      await until(() => question.looks == 1, 'the look is out');
      service.closeTab();
      expect(service.measuring, isEmpty);

      await service.openTab();
      await until(() => service.asking.contains(id), 'macOS is asking');
      await idle(service);
      expect(question.looks, 1);

      question.answer();
      await until(
        () => service.measurement!.bytes.containsKey(id),
        'measured after the answer',
      );
      expect(service.measurement!.bytes[id], allocated(copy));
    });

    test('without a question nothing ever says that macOS is asking', () async {
      final home = tempHome();
      final copy = copyIn(home);
      final question = Question(home);
      final service = serviceOf(home, beforeLook: question.hook);
      var asked = false;
      service.addListener(() => asked |= service.asking.isNotEmpty);

      await measured(service);
      expect(asked, isFalse);
      expect(service.measurement!.bytes[id], allocated(copy));
      expect(question.looks, 1, reason: 'the look went ahead of the measuring');
    });
  });

  group('the folders chosen for Unity projects', () {
    Future<VolumeService> chosen(Directory home, Question question) async {
      final answers = ['${home.path}/Documents/games', '${home.path}/work'];
      final service = serviceOf(
        home,
        chooseFolder: (_, _) async => answers.removeAt(0),
        askingAfter: soon,
        beforeLook: question.hook,
      );
      await service.addSearchFolder(message: 'Choose', button: 'Choose');
      await service.addSearchFolder(message: 'Choose', button: 'Choose');
      await idle(service);
      expect(service.searchFolders, ['Documents/games', 'work']);
      return service;
    }

    test('a folder that macOS asks about says so, and the others are '
        'searched meanwhile', () async {
      final home = tempHome();
      projectIn(home, 'Documents/games/one');
      projectIn(home, 'work/two');
      final question = Question(home, only: '/Documents/games');
      addTearDown(question.answer);
      final service = await chosen(home, question);

      // macOS asks about Documents when the tab opens after the next start.
      question.ask();
      await service.openTab();
      await until(
        () =>
            service.askingFolders.length == 1 &&
            service.asking.isEmpty &&
            service.measuring.isEmpty &&
            service.unityProjects?.length == 1,
        'the other folder is searched',
      );
      expect(service.askingFolders, {'Documents/games'});
      expect(
        [for (final project in service.unityProjects!) project.relative],
        ['work/two'],
      );
      // Not a folder that is gone or closed: nobody knows yet.
      expect(service.searchTroubles, isEmpty);

      question.answer();
      await until(
        () =>
            service.askingFolders.isEmpty &&
            service.measuring.isEmpty &&
            service.unityProjects!.length == 2,
        'searched after the answer',
      );
      expect(
        {for (final project in service.unityProjects!) project.relative},
        {'Documents/games/one', 'work/two'},
      );
      expect(service.searchTroubles, isEmpty);
    });

    test('refused, the folder says that macOS keeps it closed', () async {
      final home = tempHome();
      projectIn(home, 'Documents/games/one');
      projectIn(home, 'work/two');
      final question = Question(home, only: '/Documents/games');
      addTearDown(question.answer);
      final service = await chosen(home, question);

      question.ask();
      await service.openTab();
      await until(
        () => service.askingFolders.length == 1 && service.measuring.isEmpty,
        'macOS is asking',
      );
      expect(service.askingFolders, {'Documents/games'});

      Process.runSync('/bin/chmod', ['000', '${home.path}/Documents/games']);
      question.answer();
      await until(
        () =>
            service.askingFolders.isEmpty && service.searchTroubles.isNotEmpty,
        'said to be closed after the answer',
      );
      await idle(service);
      expect(service.searchTroubles, {
        'Documents/games': FolderTrouble.unreadable,
      });
      expect(
        [for (final project in service.unityProjects!) project.relative],
        ['work/two'],
      );
    });
  });

  group('clearing', () {
    /// A service that has measured the copies, as a tab shows them from what
    /// is stored, and a question that macOS asks only from now on: the app
    /// was started again since, and macOS keeps an answer only while the app
    /// runs.
    Future<(VolumeService, Question)> measuredThenAsked(Directory home) async {
      final question = Question(home);
      addTearDown(question.answer);
      final service = serviceOf(
        home,
        now: later,
        askingAfter: soon,
        beforeLook: question.hook,
      );
      await service.openTab();
      await until(
        () =>
            service.measuring.isEmpty &&
            service.asking.isEmpty &&
            (service.measurement!.bytes[id] ?? 0) > 0,
        'the copies are measured',
      );
      question.ask();
      return (service, question);
    }

    test('a clearing that meets the question says so, and called off it '
        'ends without a look and without deleting', () async {
      final home = tempHome();
      copyIn(home);
      final goBuild = goBuildIn(home);
      final (service, _) = await measuredThenAsked(home);
      final before = everythingIn(home);

      final run = service.startClear(id);
      await until(() => run.isAsking, 'the dialog says that macOS is asking');
      expect(run.phase, ClearPhase.checking);
      expect(service.asking, {id}, reason: 'and so does the row');
      // The size is from before macOS began to ask, and says nothing now.
      expect(service.measurement!.bytes.containsKey(id), isFalse);

      run.requestStop();
      await finished(run);
      expect(run.phase, ClearPhase.stopped);
      expect(run.isAsking, isFalse);
      expect(run.deletedFiles, 0);
      expect(everythingIn(home), before);

      // The question is still open, and nothing else waits for it: another
      // row can be cleared.
      expect(service.asking, {id});
      final other = await finished(service.startClear('go-build'));
      expect(other.phase, ClearPhase.done, reason: '${other.trouble}');
      expect(File('$goBuild/one.bin').existsSync(), isFalse);
      expect(everythingIn(home), before);
    });

    test('allowed, the clearing goes on and clears', () async {
      final home = tempHome();
      final copy = copyIn(home);
      final (service, question) = await measuredThenAsked(home);

      final run = service.startClear(id);
      await until(() => run.isAsking, 'the dialog says that macOS is asking');
      expect(copy.existsSync(), isTrue, reason: 'nothing before the answer');

      question.answer();
      await finished(run);
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.isAsking, isFalse);
      expect(run.leftBehind, 0);
      expect(copy.existsSync(), isFalse);
      await idle(service);
    });

    test('refused, the clearing says that macOS kept the folder closed and '
        'deletes nothing', () async {
      final home = tempHome();
      copyIn(home);
      final (service, question) = await measuredThenAsked(home);
      final before = everythingIn(home);

      final run = service.startClear(id);
      await until(() => run.isAsking, 'the dialog says that macOS is asking');

      refuse(home);
      question.answer();
      await finished(run);
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unreadable);
      expect(run.deletedFiles, 0);
      await idle(service);
      Process.runSync('/bin/chmod', ['700', cacheOf(home)]);
      expect(everythingIn(home), before);
    });
  });
}
