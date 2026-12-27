import 'dart:convert';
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

/// Stands in for the question of macOS. A first look that is about to list
/// a path that ends in [only], or any path without it, writes that path as
/// a line to `<gate>.log` and then waits for as long as the file [gate] is
/// there.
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

  /// The folders that a first look has gone on to list so far, each time
  /// it did: the question stands right before the listing.
  List<String> get listed {
    final log = File('$gate.log');
    return log.existsSync() ? log.readAsLinesSync() : const [];
  }

  /// How many first looks got as far as the listing.
  int get looks => listed.length;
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

/// A cache of Go beside the copies: one of the other rows. Its files lie
/// in folders that are called by two hexadecimal digits; this is one.
String goBuildIn(Directory home) {
  final folder = '${home.path}/Library/Caches/go-build/0a';
  fileOf('$folder/one.bin', size: 8192);
  return folder;
}

void main() {
  group('the first look', () {
    test('lists a real folder, and one that is missing or closed', () {
      final home = tempHome();
      final listed = <String>[];
      fileOf('${home.path}/work/one/a.txt');
      Directory('${home.path}/closed/inside').createSync(recursive: true);
      Process.runSync('/bin/chmod', ['000', '${home.path}/closed']);
      for (final isChosen in [false, true]) {
        // Closed on the way, not even lstat gets to the last one, which is
        // all the look can know of it. So it tries, as the measuring does.
        for (final folder in [
          'work',
          'work/one',
          'not-there',
          'closed',
          'closed/inside',
        ]) {
          expect(
            firstLook(
              home.path,
              folder,
              isChosen: isChosen,
              before: listed.add,
            ),
            isTrue,
            reason: '$folder, chosen: $isChosen',
          );
        }
      }
      expect(listed.toSet(), {
        for (final folder in [
          'work',
          'work/one',
          'not-there',
          'closed',
          'closed/inside',
        ])
          '${home.path}/$folder',
      });
    });

    // A chosen folder becomes a link when its projects move to another
    // disk. The search never went through a link; the look that goes ahead
    // of it must not either.
    test('reads nothing behind a link, in the place of the folder or on '
        'the way to it', () {
      final home = tempHome();
      final listed = <String>[];
      fileOf('${home.path}/elsewhere/games/one/a.txt');
      Directory('${home.path}/Documents').createSync();
      Link(
        '${home.path}/Documents/games',
      ).createSync('${home.path}/elsewhere/games');
      Link('${home.path}/Linked').createSync('${home.path}/elsewhere');
      // The cache of photo analysis, with a link where its folder was.
      final root = entry.nested!.root;
      final parent = root.substring(0, root.lastIndexOf('/'));
      Directory('${home.path}/$parent').createSync(recursive: true);
      Link('${home.path}/$root').createSync('${home.path}/elsewhere/games');
      // What the links lead to is there, and would be listed through them.
      expect(
        Directory('${home.path}/Documents/games').listSync(),
        hasLength(1),
      );
      expect(Directory('${home.path}/$root').listSync(), hasLength(1));

      for (final isChosen in [false, true]) {
        for (final folder in [
          'Documents/games',
          'Documents/games/one',
          'Linked',
          'Linked/games',
          root,
        ]) {
          expect(
            firstLook(
              home.path,
              folder,
              isChosen: isChosen,
              before: listed.add,
            ),
            isFalse,
            reason: '$folder, chosen: $isChosen',
          );
        }
      }
      expect(listed, isEmpty, reason: 'nothing got as far as a listing');

      // The folder itself, where it really lies, is looked at.
      expect(
        firstLook(
          home.path,
          'elsewhere/games',
          isChosen: true,
          before: listed.add,
        ),
        isTrue,
      );
      expect(listed, ['${home.path}/elsewhere/games']);
    });

    test('holds a chosen folder to what the search asks of it', () {
      final home = tempHome();
      final listed = <String>[];
      fileOf('${home.path}/Library/Caches/thing/a.txt');
      // A place of the catalog may lie in ~/Library. A chosen folder never
      // does, whatever a stored list says, and so nobody looks there for
      // one.
      expect(
        firstLook(home.path, 'Library/Caches/thing', before: listed.add),
        isTrue,
      );
      for (final folder in ['Library/Caches/thing', 'library/Caches', '..']) {
        expect(
          firstLook(home.path, folder, isChosen: true, before: listed.add),
          isFalse,
          reason: folder,
        );
      }
      expect(listed, ['${home.path}/Library/Caches/thing']);
    });
  });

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

    test('a chosen folder that became a link is not looked into, by the '
        'look as little as by the search', () async {
      final home = tempHome();
      projectIn(home, 'Documents/games/one');
      projectIn(home, 'work/two');
      // Never asks: its list says which folders a first look listed.
      final question = Question(home);
      final service = await chosen(home, question);
      expect(
        {for (final project in service.unityProjects!) project.relative},
        {'Documents/games/one', 'work/two'},
      );

      // The projects moved away, and a link stands where their folder was.
      Directory(
        '${home.path}/Documents/games',
      ).renameSync('${home.path}/moved');
      Link('${home.path}/Documents/games').createSync('${home.path}/moved');
      final before = question.looks;

      await measured(service);
      expect(service.searchTroubles, {'Documents/games': FolderTrouble.unsafe});
      expect(
        [for (final project in service.unityProjects!) project.relative],
        ['work/two'],
      );
      expect(service.askingFolders, isEmpty);
      // Since then the looks listed the folder that is still a real one,
      // and the place of the catalog that every round looks at. Nothing
      // through the link, and nothing where the link leads.
      expect(question.listed.skip(before).toSet(), {
        '${home.path}/work',
        '${home.path}/${entry.nested!.root}',
      });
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

  // Seen on a real Mac with the package of this branch: quit while the
  // question of macOS is open, open the app again within the hour, and the
  // row of the copies was gone. Nothing said that the place had not been
  // looked at, no question came, and the total left it out. The entry had
  // been dropped from what is stored, the round had still ended with its
  // time, and only the memory of that run knew that an answer was owed.
  group('after the app was started again', () {
    // What is stored stays fresh: every start below is at this moment.
    final now = DateTime(2026, 12, 25, 9, 0);

    /// What the app has stored of its last measuring.
    Map<String, dynamic> storedIn(Directory home) {
      final file = File('${home.path}/.volume-store/volume.json');
      if (!file.existsSync()) return const {};
      try {
        return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      } on FormatException {
        return const {}; // Being written at this moment.
      }
    }

    List<dynamic> unansweredIn(Directory home) =>
        storedIn(home)['unanswered'] as List<dynamic>? ?? const [];

    /// A run of the app, with its own memory and the same stored file.
    VolumeService started(Directory home, Question question) => serviceOf(
      home,
      now: () => now,
      askingAfter: soon,
      beforeLook: question.hook,
    );

    /// A run of the app that ends while macOS still asks: the round is over
    /// and stored with its time, and nobody has answered. The service it
    /// answers with has left the tab.
    Future<VolumeService> endedWhileAsked(
      Directory home,
      Question question,
    ) async {
      final service = started(home, question);
      await service.openTab();
      await until(() => service.asking.contains(id), 'macOS is asking');
      await idle(service);
      expect(service.measurement!.at, now, reason: 'the round has ended');
      await until(
        () => storedIn(home)['at'] != null && unansweredIn(home).isNotEmpty,
        'stored',
      );
      service.closeTab();
      return service;
    }

    test('the stored measurement says which place it has no answer for, '
        'and nothing else about it', () async {
      final home = tempHome();
      copyIn(home);
      goBuildIn(home);
      await endedWhileAsked(home, unanswered(home));

      final stored = storedIn(home);
      expect(stored['unanswered'], [id]);
      expect(stored['at'], now.millisecondsSinceEpoch);
      final entries = stored['entries'] as Map<String, dynamic>;
      expect(entries.containsKey(id), isFalse);
      expect(entries.containsKey('go-build'), isTrue);
      expect(stored.containsKey('unreadable'), isFalse);
    });

    test('a place that macOS was still asking about is looked at again, '
        'though the rest is fresh, and waits again', () async {
      final home = tempHome();
      copyIn(home);
      final goBuild = goBuildIn(home);
      final question = unanswered(home);
      await endedWhileAsked(home, question);
      final measuredBefore = (storedIn(home)['entries'] as Map)['go-build'];
      fileOf('$goBuild/two.bin', size: 16384);

      // A new run of the app: macOS asks anew, and still nobody answers.
      final service = started(home, question);
      await service.openTab();
      // At once the tab is measuring this one place, and says so until it
      // sees that macOS is asking.
      expect(service.measuring, {id});
      await until(() => service.asking.contains(id), 'macOS is asking again');
      await idle(service);

      expect(service.asking, {id});
      expect(service.measurement!.unanswered, {id});
      expect(service.measurement!.bytes.containsKey(id), isFalse);
      expect(service.measurement!.unreadable, isEmpty);
      // Nothing else was measured again: what is stored of it is fresh.
      expect(service.measurement!.bytes['go-build'], measuredBefore);
      expect(service.measurement!.at, now);
      await until(() => question.looks == 2, 'one look in each run');

      // And so on, for as long as nobody answers.
      service.closeTab();
      final third = started(home, question);
      await third.openTab();
      expect(third.measuring, {id});
      await until(() => third.asking.contains(id), 'macOS is asking again');
      await until(() => question.looks == 3, 'one look in each run');
    });

    test('allowed in the new run, the place is measured, and the run after '
        'that has nothing to look at again', () async {
      final home = tempHome();
      final copy = copyIn(home);
      goBuildIn(home);
      final question = unanswered(home);
      await endedWhileAsked(home, question);

      final service = started(home, question);
      await service.openTab();
      await until(() => service.asking.contains(id), 'macOS is asking again');
      await idle(service);

      question.answer();
      await until(
        () =>
            service.asking.isEmpty &&
            service.measuring.isEmpty &&
            service.measurement!.bytes.containsKey(id),
        'measured after the answer',
      );
      expect(service.measurement!.bytes[id], allocated(copy));
      expect(service.measurement!.unanswered, isEmpty);
      await until(
        () =>
            unansweredIn(home).isEmpty &&
            ((storedIn(home)['entries'] as Map?)?.containsKey(id) ?? false),
        'stored',
      );
      service.closeTab();

      final looks = question.looks;
      final third = started(home, question);
      await third.openTab();
      expect(third.measuring, isEmpty, reason: 'everything has its answer');
      expect(third.measurement!.bytes[id], allocated(copy));
      expect(question.looks, looks);
    });

    test('refused in the new run, the place is said to be closed, and the '
        'run after that does not look again', () async {
      final home = tempHome();
      copyIn(home);
      goBuildIn(home);
      final question = unanswered(home);
      await endedWhileAsked(home, question);

      final service = started(home, question);
      await service.openTab();
      await until(() => service.asking.contains(id), 'macOS is asking again');
      await idle(service);

      refuse(home);
      question.answer();
      await until(
        () =>
            service.asking.isEmpty &&
            service.measuring.isEmpty &&
            service.measurement!.unreadable.contains(id),
        'said to be closed after the answer',
      );
      expect(service.measurement!.unreadable, {id});
      expect(service.measurement!.unanswered, isEmpty);
      expect(service.measurement!.bytes.containsKey(id), isFalse);
      await until(
        () =>
            unansweredIn(home).isEmpty &&
            ((storedIn(home)['unreadable'] as List?)?.contains(id) ?? false),
        'stored',
      );
      service.closeTab();

      final looks = question.looks;
      final third = started(home, question);
      await third.openTab();
      expect(third.measuring, isEmpty, reason: 'a refusal is an answer');
      expect(third.measurement!.unreadable, {id});
      expect(question.looks, looks);
    });

    // The owner leaves the tab, answers macOS, and quits. Nothing was
    // measured behind the closed tab, and the run that knew that an answer
    // was owed is gone.
    for (final isAllowed in [true, false]) {
      test('an answer that came behind a closed tab is not lost with the '
          'run that got it: ${isAllowed ? 'allowed' : 'refused'}', () async {
        final home = tempHome();
        final copy = copyIn(home);
        goBuildIn(home);
        final question = unanswered(home);
        final first = await endedWhileAsked(home, question);

        if (!isAllowed) refuse(home);
        question.answer();
        await until(() => first.asking.isEmpty, 'the look is back');
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(first.measuring, isEmpty, reason: 'the tab is closed');
        expect(first.measurement!.unanswered, {id});
        expect(unansweredIn(home), [id], reason: 'still owed in the file');

        final second = started(home, question);
        await second.openTab();
        expect(second.measuring, {id});
        await until(
          () =>
              second.measuring.isEmpty &&
              second.asking.isEmpty &&
              second.measurement!.unanswered.isEmpty,
          'looked at in the new run',
        );
        if (isAllowed) {
          expect(second.measurement!.bytes[id], allocated(copy));
          expect(second.measurement!.unreadable, isEmpty);
        } else {
          expect(second.measurement!.bytes.containsKey(id), isFalse);
          expect(second.measurement!.unreadable, {id});
        }
        await until(() => unansweredIn(home).isEmpty, 'stored');
      });
    }

    // Issue #18. "Xoá toàn bộ dữ liệu" while macOS asks removes the stored
    // measurement, and with it the note that an answer is owed. The look is
    // still out, so the tab that opens next is told at once that macOS is
    // asking, by a service that had written the note only when macOS began
    // to ask. The new measurement ended with its time and without the note:
    // a fresh measurement in which the place looked like a folder that is
    // not there.
    group('when all recorded data was deleted while macOS asked', () {
      /// A run of the app in which macOS asks, its owner deletes all
      /// recorded data and opens the tab again, and the round of that tab
      /// has ended and is stored. Nobody has answered.
      Future<VolumeService> deletedWhileAsked(
        Directory home,
        Question question,
      ) async {
        final service = await endedWhileAsked(home, question);
        await service.deleteRecorded();
        expect(service.measurement, isNull);
        expect(storedIn(home), isEmpty, reason: 'the file is gone');
        expect(service.asking, {id}, reason: 'the look is still out');

        await service.openTab();
        await idle(service);
        expect(service.measurement!.at, now, reason: 'the round has ended');
        await until(() => storedIn(home)['at'] != null, 'stored again');
        expect(service.asking, {id});
        expect(question.looks, 1, reason: 'no second look beside the first');
        return service;
      }

      test('the new measurement says again which place it has no answer '
          'for, and nothing else about it', () async {
        final home = tempHome();
        copyIn(home);
        goBuildIn(home);
        final service = await deletedWhileAsked(home, unanswered(home));

        expect(service.measurement!.unanswered, {id});
        expect(service.measurement!.bytes.containsKey(id), isFalse);
        expect(service.measurement!.unreadable, isEmpty);
        final stored = storedIn(home);
        expect(stored['unanswered'], [id]);
        expect(stored['at'], now.millisecondsSinceEpoch);
        final entries = stored['entries'] as Map<String, dynamic>;
        expect(entries.containsKey(id), isFalse);
        expect(entries.containsKey('go-build'), isTrue);
        expect(stored.containsKey('unreadable'), isFalse);
      });

      test('the app ends without an answer and is started again: the place '
          'is looked at again, though the rest is fresh', () async {
        final home = tempHome();
        final copy = copyIn(home);
        final goBuild = goBuildIn(home);
        final question = unanswered(home);
        final first = await deletedWhileAsked(home, question);
        first.closeTab();
        final measuredBefore = (storedIn(home)['entries'] as Map)['go-build'];
        fileOf('$goBuild/two.bin', size: 16384);

        // A new run of the app: macOS asks anew, and still nobody answers.
        final second = started(home, question);
        await second.openTab();
        // The row is back at once, as one that is being measured.
        expect(second.measuring, {id});
        await until(() => second.asking.contains(id), 'macOS is asking again');
        await idle(second);
        expect(second.asking, {id});
        expect(second.measurement!.unanswered, {id});
        // Nothing else was measured again: what is stored of it is fresh.
        expect(second.measurement!.bytes['go-build'], measuredBefore);
        expect(second.measurement!.at, now);
        await until(() => question.looks == 2, 'one look in each run');

        // Now the owner allows it, and the row has its size.
        question.answer();
        await until(
          () =>
              second.asking.isEmpty &&
              second.measuring.isEmpty &&
              second.measurement!.bytes.containsKey(id),
          'measured after the answer',
        );
        expect(second.measurement!.bytes[id], allocated(copy));
        expect(second.measurement!.unanswered, isEmpty);
        await until(() => unansweredIn(home).isEmpty, 'stored');
      });

      for (final isAllowed in [true, false]) {
        test('the answer comes while the tab is closed: the place is looked '
            'at when the tab opens again, though the rest is fresh '
            '(${isAllowed ? 'allowed' : 'refused'})', () async {
          final home = tempHome();
          final copy = copyIn(home);
          final goBuild = goBuildIn(home);
          final question = unanswered(home);
          final service = await deletedWhileAsked(home, question);
          final measuredBefore = service.measurement!.bytes['go-build'];
          service.closeTab();

          // Nothing is measured behind a closed tab, whatever the answer.
          if (!isAllowed) refuse(home);
          question.answer();
          await until(() => service.asking.isEmpty, 'the look is back');
          await Future<void>.delayed(const Duration(milliseconds: 100));
          expect(service.measuring, isEmpty, reason: 'the tab is closed');
          expect(service.measurement!.bytes.containsKey(id), isFalse);
          expect(service.measurement!.unreadable, isEmpty);

          // What is stored is fresh, so nothing else is measured again. The
          // place that had to wait is.
          fileOf('$goBuild/two.bin', size: 16384);
          await service.openTab();
          expect(service.measuring, {id});
          await until(
            () =>
                service.measuring.isEmpty &&
                service.asking.isEmpty &&
                service.measurement!.unanswered.isEmpty,
            'looked at when the tab opened again',
          );
          if (isAllowed) {
            expect(service.measurement!.bytes[id], allocated(copy));
            expect(service.measurement!.unreadable, isEmpty);
          } else {
            expect(service.measurement!.bytes.containsKey(id), isFalse);
            expect(service.measurement!.unreadable, {id});
          }
          expect(service.measurement!.bytes['go-build'], measuredBefore);
          await until(() => unansweredIn(home).isEmpty, 'stored');
        });
      }
    });

    test('after a refusal the row says so from what is stored, and the '
        'place is not looked at again', () async {
      final home = tempHome();
      copyIn(home);
      goBuildIn(home);
      final question = unanswered(home);

      // Asked and refused in one run of the app.
      final first = started(home, question);
      await first.openTab();
      await until(() => first.asking.contains(id), 'macOS is asking');
      await idle(first);
      refuse(home);
      question.answer();
      await until(
        () =>
            first.measuring.isEmpty && first.measurement!.unreadable.isNotEmpty,
        'said to be closed after the answer',
      );
      await until(
        () =>
            unansweredIn(home).isEmpty &&
            ((storedIn(home)['unreadable'] as List?)?.contains(id) ?? false),
        'stored',
      );
      first.closeTab();

      final looks = question.looks;
      final second = started(home, question);
      await second.openTab();
      expect(second.measuring, isEmpty);
      expect(second.asking, isEmpty);
      expect(second.measurement!.unreadable, {id});
      expect(second.measurement!.unanswered, isEmpty);
      expect(second.measurement!.shown(VolumeGroup.clearNow).first, entry);
      expect(question.looks, looks);
    });

    test('a place that is not there, or too small to show, is not looked '
        'at again either', () async {
      for (final hasCopies in [false, true]) {
        final home = tempHome();
        // A few kilobytes: far below what gets a row.
        if (hasCopies) copyIn(home);
        final question = Question(home);
        final first = started(home, question);
        await first.openTab();
        await until(
          () => first.measuring.isEmpty && first.asking.isEmpty,
          'measured',
        );
        expect(first.measurement!.bytes.containsKey(id), hasCopies);
        expect(first.measurement!.unanswered, isEmpty);
        await until(
          () =>
              storedIn(home)['at'] != null &&
              !storedIn(home).containsKey('unanswered'),
          'stored, with nothing unanswered',
        );
        first.closeTab();

        final looks = question.looks;
        final second = started(home, question);
        await second.openTab();
        expect(second.measuring, isEmpty, reason: 'copies: $hasCopies');
        expect(second.measurement!.shown(VolumeGroup.clearNow), isEmpty);
        expect(question.looks, looks, reason: 'copies: $hasCopies');
      }
    });

    test('a file of an earlier version is read as it is, and nothing in it '
        'counts as unanswered', () async {
      final home = tempHome();
      copyIn(home);
      // As the version before wrote it: no word about what had no answer.
      final old = <String, dynamic>{
        'at': now.millisecondsSinceEpoch,
        'diskTotal': 1000,
        'diskFree': 500,
        'entries': {'go-build': 21400000000, 'gradle': 9800000000},
        'unreadable': ['pip'],
      };
      Directory('${home.path}/.volume-store').createSync();
      File(
        '${home.path}/.volume-store/volume.json',
      ).writeAsStringSync(jsonEncode(old));

      final question = Question(home);
      final service = started(home, question);
      await service.openTab();
      expect(service.measuring, isEmpty, reason: 'fresh, with every answer');
      expect(service.measurement!.at, now);
      expect(service.measurement!.bytes, old['entries']);
      expect(service.measurement!.unreadable, {'pip'});
      expect(service.measurement!.unanswered, isEmpty);
      expect(question.looks, 0);
      // Written again it is the same file, which the earlier version reads.
      expect(service.measurement!.toJson(), old);

      // The place it has no size for is found by the next measuring, as
      // ever.
      service.remeasure();
      await until(
        () => service.measuring.isEmpty && service.asking.isEmpty,
        'measured again',
      );
      expect(service.measurement!.bytes.containsKey(id), isTrue);
    });
  });
}
