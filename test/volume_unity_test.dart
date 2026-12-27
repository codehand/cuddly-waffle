import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import 'volume_more_places_test.dart' show allocatedIn, bigFile;
import 'volume_photo_analysis_test.dart' show later, writeAt;
import 'volume_service_test.dart'
    show fileOf, finished, idle, measured, serviceOf, tempHome;

/// The `Library` folders of Unity projects, section 1 of issue #4: where the
/// projects are looked for, what counts as one, and what has to hold before
/// anything in a `Library` is deleted. Every project here is made up, in a
/// made-up home folder, and the folder chooser of macOS is a list of answers.
const String unity = VolumeEntry.unityId;

final UnityLibraries rules = entryOf(unity)!.projects!;

/// A Unity project as it stands on a disk after some work: what somebody
/// made, what Unity made of it, and a build. Without [library] it was never
/// opened on this Mac.
String projectIn(
  Directory home,
  String relative, {
  bool library = true,
  int size = 8192,
}) {
  final path = '${home.path}/$relative';
  fileOf('$path/Assets/Scenes/Main.unity');
  fileOf('$path/Assets/Scripts/Player.cs', size: 512);
  fileOf('$path/Packages/manifest.json', size: 256);
  fileOf('$path/ProjectSettings/ProjectVersion.txt', size: 64);
  fileOf('$path/ProjectSettings/ProjectSettings.asset', size: 512);
  fileOf('$path/UserSettings/EditorUserSettings.asset', size: 256);
  fileOf('$path/Build/game.app/Contents/MacOS/game');
  fileOf('$path/Logs/AssetImportWorker0.log', size: 128);
  if (library) {
    fileOf('$path/Library/ArtifactDB', size: size);
    fileOf('$path/Library/PackageCache/com.unity.render@1a2b/package.json');
    fileOf('$path/Library/ScriptAssemblies/Assembly-CSharp.dll', size: 2048);
  }
  return path;
}

/// The lock file of a project that Unity has open, or that a crash left.
File lockIn(String project) => fileOf('$project/Temp/UnityLockfile', size: 0);

/// Everything under [folder] that does not lie inside [inside]: what it is
/// and how large, for comparing before and after.
Map<String, String> around(String folder, String inside) => {
  for (final entity in Directory(
    folder,
  ).listSync(recursive: true, followLinks: false))
    if (!entity.path.startsWith('$inside/'))
      entity.path:
          '${FileSystemEntity.typeSync(entity.path, followLinks: false)}'
          ' ${entity is File ? entity.lengthSync() : ''}',
};

/// A service whose owner chose [folders] with the folder chooser, one after
/// the other, and that has looked for projects in them. A folder is given
/// below [home], or with its whole path.
Future<VolumeService> searching(
  Directory home,
  List<String> folders, {
  Future<List<OpenFile>?> Function()? lsof,
  Future<List<ProcessLine>?> Function(bool withEnvironment)? processes,
  bool realTools = false,
  DateTime Function()? now,
  Future<({int total, int free})?> Function()? df,
  bool clearingEnabled = true,
}) async {
  final answers = [
    for (final folder in folders)
      folder.startsWith('/') ? folder : '${home.path}/$folder',
  ];
  final service = serviceOf(
    home,
    chooseFolder: (_, _) async => answers.removeAt(0),
    lsof: lsof,
    processes: processes,
    // The made-up programs have made-up numbers. What really runs under
    // such a number on this Mac, perhaps a service of macOS, must not decide.
    executable: realTools ? null : (_) => null,
    realTools: realTools,
    now: now,
    df: df,
    clearingEnabled: clearingEnabled,
  );
  for (var left = folders.length; left > 0; left--) {
    await service.addSearchFolder(message: 'Choose', button: 'Choose');
  }
  await idle(service);
  // A folder that an earlier service stored for this home is chosen
  // already, and choosing it again starts no search: the tab does, when it
  // opens.
  if (service.unityProjects == null) await measured(service);
  return service;
}

/// What the owner is told after choosing [path].
Future<FolderRefusal?> refusalFor(Directory home, String path) async {
  final service = serviceOf(home, chooseFolder: (_, _) async => path);
  await service.addSearchFolder(message: 'Choose', button: 'Choose');
  await idle(service);
  expect(service.searchFolders, isEmpty, reason: path);
  return service.folderRefusal;
}

List<String> foundBy(VolumeService service) =>
    [for (final project in service.unityProjects!) project.relative]..sort();

UnityProject projectOf(VolumeService service, String relative) => service
    .unityProjects!
    .singleWhere((project) => project.relative == relative);

File storedFolders(Directory home) =>
    File('${home.path}/.volume-store/volume-folders.json');

void main() {
  group('choosing where to look', () {
    test('a folder in the home folder is taken, stored relative to it, and '
        'kept between starts', () async {
      final home = tempHome();
      projectIn(home, 'Projects/space-game');
      final service = await searching(home, ['Projects']);
      expect(service.searchFolders, ['Projects']);
      expect(service.folderRefusal, isNull);
      expect(foundBy(service), ['Projects/space-game']);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      final stored = storedFolders(home).readAsStringSync();
      expect(jsonDecode(stored), {
        'unity': ['Projects'],
      });
      // Not where the home folder is, and nothing about what was found.
      expect(stored, isNot(contains(home.path)));
      expect(stored, isNot(contains('space-game')));

      final next = serviceOf(home);
      await measured(next);
      expect(next.searchFolders, ['Projects']);
      expect(foundBy(next), ['Projects/space-game']);
    });

    test(
      'before any folder is chosen nothing is looked for, anywhere',
      () async {
        final home = tempHome();
        projectIn(home, 'Projects/space-game');
        final service = serviceOf(home);
        await measured(service);
        expect(service.searchFolders, isEmpty);
        expect(service.unityProjects, isNull);
        expect(service.measurement!.bytes.containsKey(unity), isFalse);
        expect(storedFolders(home).existsSync(), isFalse);
      },
    );

    test('the home folder, what stands above it, what lies outside it and '
        'what macOS protects are refused, each with its reason', () async {
      final home = tempHome();
      final elsewhere = tempHome();
      projectIn(elsewhere, 'Projects/space-game');
      projectIn(home, 'Projects/space-game');
      fileOf('${home.path}/Library/Application Support/Tool/data.bin');
      fileOf('${home.path}/.Trash/old-game/Assets/a.bin');
      fileOf('${home.path}/notes.txt');
      Link('${home.path}/to-home').createSync(home.path);
      Link('${home.path}/to-elsewhere').createSync(elsewhere.path);
      Link('${home.path}/to-library').createSync('${home.path}/Library');
      // On the disk of a Mac "library" is the same folder as "Library".
      final otherCase = '${home.path}/library';
      final isSameFolder = Directory(otherCase).existsSync();

      for (final (path, why) in [
        (home.path, FolderRefusal.home),
        ('${home.path}/', FolderRefusal.home),
        (home.parent.path, FolderRefusal.home),
        (home.parent.parent.path, FolderRefusal.home),
        ('/', FolderRefusal.home),
        ('${home.path}/to-home', FolderRefusal.home),
        ('${home.path}/Projects/..', FolderRefusal.home),
        (elsewhere.path, FolderRefusal.outside),
        ('${elsewhere.path}/Projects', FolderRefusal.outside),
        ('/private/tmp', FolderRefusal.outside),
        ('/Applications', FolderRefusal.outside),
        ('${home.path}/to-elsewhere', FolderRefusal.outside),
        ('${home.path}/Library', FolderRefusal.protected),
        ('${home.path}/Library/Application Support', FolderRefusal.protected),
        (
          '${home.path}/Library/Application Support/Tool',
          FolderRefusal.protected,
        ),
        ('${home.path}/.Trash', FolderRefusal.protected),
        ('${home.path}/.Trash/old-game', FolderRefusal.protected),
        ('${home.path}/to-library', FolderRefusal.protected),
        (
          otherCase,
          isSameFolder ? FolderRefusal.protected : FolderRefusal.unusable,
        ),
        ('${home.path}/missing', FolderRefusal.unusable),
        ('${home.path}/notes.txt', FolderRefusal.unusable),
        ('Projects', FolderRefusal.unusable),
        ('', FolderRefusal.unusable),
      ]) {
        expect(await refusalFor(home, path), why, reason: path);
      }
      expect(storedFolders(home).existsSync(), isFalse);
    });

    test('a folder that the app is not let into is not taken, and that is '
        'what the owner is told, not that it is missing', () async {
      final home = tempHome();
      projectIn(home, 'Closed/Unity/space-game');
      // As macOS answers for a folder it guards, and as a folder does that
      // nobody may enter.
      Process.runSync('/bin/chmod', ['000', '${home.path}/Closed']);
      expect(
        await refusalFor(home, '${home.path}/Closed/Unity'),
        FolderRefusal.unreadable,
      );
      expect(examineChoice(home.path, '${home.path}/Closed/Unity'), (
        relative: null,
        refusal: FolderRefusal.unreadable,
      ));
      // Not there at all is another matter.
      expect(
        examineChoice(home.path, '${home.path}/Open/Unity').refusal,
        FolderRefusal.unusable,
      );
      // The folder itself may be closed and still be chosen: its row then
      // says that it could not be read.
      final service = await searching(home, ['Closed']);
      expect(service.searchFolders, ['Closed']);
      expect(service.searchTroubles, {'Closed': FolderTrouble.unreadable});
      expect(service.unityProjects, isEmpty);
    });

    test('Desktop, Documents and Downloads may be chosen, and a folder '
        'chosen through a link is stored where it really is', () async {
      final home = tempHome();
      projectIn(home, 'Documents/Unity/space-game');
      projectIn(home, 'Desktop/jam-entry');
      Directory('${home.path}/Downloads').createSync();
      Link('${home.path}/shortcut').createSync('${home.path}/Documents/Unity');
      final service = await searching(home, [
        'Desktop',
        'Downloads',
        'shortcut',
        // The same folder once more, by its own name.
        'Documents/Unity',
      ]);
      expect(service.searchFolders, [
        'Desktop',
        'Downloads',
        'Documents/Unity',
      ]);
      expect(service.folderRefusal, isNull);
      expect(foundBy(service), [
        'Desktop/jam-entry',
        'Documents/Unity/space-game',
      ]);
    });

    test('a refusal is said until the next choice, and calling the chooser '
        'off changes nothing', () async {
      final home = tempHome();
      projectIn(home, 'Projects/space-game');
      final answers = <String?>[home.path, null, '${home.path}/Projects', null];
      final service = serviceOf(
        home,
        chooseFolder: (_, _) async => answers.removeAt(0),
      );
      Future<void> choose() =>
          service.addSearchFolder(message: 'Choose', button: 'Choose');

      await choose();
      expect(service.folderRefusal, FolderRefusal.home);
      await choose(); // Called off: the reason stays to be read.
      expect(service.folderRefusal, FolderRefusal.home);
      expect(service.searchFolders, isEmpty);
      await choose();
      expect(service.folderRefusal, isNull);
      expect(service.searchFolders, ['Projects']);
      await choose();
      expect(service.searchFolders, ['Projects']);
      await idle(service);
      expect(foundBy(service), ['Projects/space-game']);
    });

    test('the chooser is told what to say, and is asked for nothing '
        'else', () async {
      final home = tempHome();
      final asked = <(String, String)>[];
      final service = serviceOf(
        home,
        chooseFolder: (message, button) async {
          asked.add((message, button));
          return null;
        },
      );
      await service.addSearchFolder(message: 'Where?', button: 'Here');
      expect(asked, [('Where?', 'Here')]);
    });

    test('taking a folder off the list makes its projects leave the tab, '
        'and changes nothing on the disk', () async {
      final home = tempHome();
      final first = projectIn(home, 'Projects/space-game');
      final second = projectIn(home, 'Work/client/racing');
      final service = await searching(home, ['Projects', 'Work']);
      expect(foundBy(service), ['Projects/space-game', 'Work/client/racing']);
      final before = {...around(first, '-'), ...around(second, '-')};

      service.removeSearchFolder('Projects');
      // At once, before the folders that are left were looked at again.
      expect(service.searchFolders, ['Work']);
      expect(foundBy(service), ['Work/client/racing']);
      await idle(service);
      expect(foundBy(service), ['Work/client/racing']);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(jsonDecode(storedFolders(home).readAsStringSync()), {
        'unity': ['Work'],
      });

      service.removeSearchFolder('Work');
      service.removeSearchFolder('never-chosen');
      expect(service.searchFolders, isEmpty);
      expect(service.unityProjects, isEmpty);
      await idle(service);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(storedFolders(home).existsSync(), isFalse);
      expect(service.measurement!.bytes.containsKey(unity), isFalse);
      expect({...around(first, '-'), ...around(second, '-')}, before);
    });

    test(
      'a project of a folder that is no longer chosen is not cleared',
      () async {
        final home = tempHome();
        final path = projectIn(home, 'Projects/space-game');
        final service = await searching(home, ['Projects'], now: later);
        final project = projectOf(service, 'Projects/space-game');
        service.removeSearchFolder('Projects');
        final run = await finished(service.startUnityClear(project));
        expect(run.phase, ClearPhase.refused);
        expect(run.trouble, ClearTrouble.unsafePath);
        expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);
      },
    );

    test('deleting everything the app has recorded forgets the chosen '
        'folders, and no project is touched', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      final service = await searching(home, ['Projects']);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(storedFolders(home).existsSync(), isTrue);
      final before = around(path, '-');

      await service.deleteRecorded();
      expect(service.searchFolders, isEmpty);
      expect(service.unityProjects, isNull);
      expect(service.measurement, isNull);
      expect(storedFolders(home).existsSync(), isFalse);
      expect(
        File('${home.path}/.volume-store/volume.json').existsSync(),
        isFalse,
      );
      expect(around(path, '-'), before);

      final next = serviceOf(home);
      await measured(next);
      expect(next.searchFolders, isEmpty);
      expect(next.unityProjects, isNull);
    });

    test('of a stored file that somebody else wrote, only what has the '
        'shape of a chosen folder is taken', () async {
      final home = tempHome();
      projectIn(home, 'Projects/space-game');
      // The home folder made to look like a project, for whoever gets there.
      projectIn(home, '.', library: false);
      fileOf('${home.path}/Library/Preferences/keep.plist');
      storedFolders(home)
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            'unity': [
              'Projects',
              '',
              '.',
              '..',
              '/',
              home.path,
              '/etc',
              '../${home.path.split('/').last}',
              'Projects/..',
              'Projects//space-game',
              'Library',
              'Library/Caches',
              'library',
              '.Trash/old',
              7,
              null,
              ['Projects'],
              'Projects',
            ],
            'other': ['Documents'],
          }),
        );
      final service = serviceOf(home);
      await measured(service);
      expect(service.searchFolders, ['Projects']);
      expect(foundBy(service), ['Projects/space-game']);

      for (final damaged in ['', '{', '[]', '{"unity": "Projects"}', 'null']) {
        final other = tempHome();
        storedFolders(other)
          ..createSync(recursive: true)
          ..writeAsStringSync(damaged);
        final none = serviceOf(other);
        await measured(none);
        expect(none.searchFolders, isEmpty, reason: damaged);
      }
    });

    test('the shape of a chosen folder: a path below the home folder that '
        'begins in no protected one', () {
      for (final good in [
        'Projects',
        'a/b/c',
        '.config/worktrees',
        'Library2',
      ]) {
        expect(searchFolderShape(good), isNull, reason: good);
      }
      for (final bad in [
        '',
        '/',
        '/Users',
        '.',
        '..',
        'a/../b',
        'a//b',
        'a/',
      ]) {
        expect(searchFolderShape(bad), 'path', reason: bad);
      }
      for (final guarded in [
        'Library',
        'Library/Caches',
        'library/x',
        'LIBRARY',
        '.Trash',
        '.trash/x',
      ]) {
        expect(searchFolderShape(guarded), 'protected', reason: guarded);
      }
    });
  });

  group('what counts as a Unity project', () {
    test('a real folder with Assets, Packages and '
        'ProjectSettings/ProjectVersion.txt, and a real Library beside '
        'them', () async {
      final home = tempHome();
      final elsewhere = tempHome();
      final game = projectIn(home, 'Projects/space-game');
      // Each of these lacks one thing.
      for (final (name, missing) in [
        ('no-assets', 'Assets'),
        ('no-packages', 'Packages'),
        ('no-settings', 'ProjectSettings'),
        ('no-version', 'ProjectSettings/ProjectVersion.txt'),
      ]) {
        final path = projectIn(home, 'Projects/$name');
        FileSystemEntity.isDirectorySync('$path/$missing')
            ? Directory('$path/$missing').deleteSync(recursive: true)
            : File('$path/$missing').deleteSync();
      }
      // The right names on the wrong things.
      final asFile = projectIn(home, 'Projects/assets-is-a-file');
      Directory('$asFile/Assets').deleteSync(recursive: true);
      fileOf('$asFile/Assets');
      final asFolder = projectIn(home, 'Projects/version-is-a-folder');
      File('$asFolder/ProjectSettings/ProjectVersion.txt').deleteSync();
      fileOf('$asFolder/ProjectSettings/ProjectVersion.txt/inside');
      // Links in the place of what makes a project, as a copy of a project
      // for a second player has them.
      final real = projectIn(elsewhere, 'real');
      final clone = projectIn(home, 'Projects/clone');
      for (final name in ['Assets', 'Packages', 'ProjectSettings']) {
        Directory('$clone/$name').deleteSync(recursive: true);
        Link('$clone/$name').createSync('$real/$name');
      }
      final linkedVersion = projectIn(home, 'Projects/version-is-a-link');
      File('$linkedVersion/ProjectSettings/ProjectVersion.txt').deleteSync();
      Link(
        '$linkedVersion/ProjectSettings/ProjectVersion.txt',
      ).createSync('$real/ProjectSettings/ProjectVersion.txt');
      // A project without a Library was never opened here, and one whose
      // Library is a link keeps it somewhere else.
      projectIn(home, 'Projects/never-opened', library: false);
      final linkedLibrary = projectIn(home, 'Projects/library-is-a-link');
      Directory('$linkedLibrary/Library').deleteSync(recursive: true);
      Link('$linkedLibrary/Library').createSync('$real/Library');
      final libraryFile = projectIn(home, 'Projects/library-is-a-file');
      Directory('$libraryFile/Library').deleteSync(recursive: true);
      fileOf('$libraryFile/Library');
      // A Library that may not be read is found, but without a size: nobody
      // knows what it holds, and that is not the same as nothing.
      final closed = projectIn(home, 'Projects/library-is-closed');
      Process.runSync('/bin/chmod', ['000', '$closed/Library']);
      // A link to a whole project, and folders that are only called Library.
      Link('${home.path}/Projects/link-to-project').createSync(real);
      fileOf('${home.path}/Projects/Library/books.db', size: 1 << 20);
      fileOf('${home.path}/Projects/tool/Library/index.db', size: 1 << 20);

      final service = await searching(home, ['Projects'], now: later);
      expect(foundBy(service), [
        'Projects/library-is-closed',
        'Projects/space-game',
      ]);
      expect(service.searchTroubles, isEmpty);
      final unread = projectOf(service, 'Projects/library-is-closed');
      expect(unread.isUnreadable, isTrue);
      expect(unread.isShown, isTrue, reason: 'its row says why it has no size');
      expect(unread.bytes, 0);
      expect(unityBytes(service.unityProjects!), 0, reason: 'never counted');
      // And it stays closed: the app does not open it for itself to clear it.
      final refused = await finished(service.startUnityClear(unread));
      expect(refused.phase, ClearPhase.refused);
      expect(refused.trouble, ClearTrouble.unreadable);
      expect(lstatPath('$closed/Library')!.mode & 0x1FF, 0);

      final found = projectOf(service, 'Projects/space-game');
      expect(found.isUnreadable, isFalse);
      expect(found.folder, 'Projects');
      expect(found.library, 'Projects/space-game/Library');
      expect(found.bytes, allocatedIn('$game/Library'));
      expect(found.inode, lstatPath(game)!.inode);
      expect(found.libraryInode, lstatPath('$game/Library')!.inode);
      expect(found.device, lstatPath(home.path)!.device);
    });

    test('is looked for at most four folders down, in no hidden folder '
        'and in no photo library, and never inside a project', () async {
      final home = tempHome();
      expect(rules.depth, 4);
      projectIn(home, 'Deep/one');
      projectIn(home, 'Deep/a/two');
      projectIn(home, 'Deep/a/b/c/four');
      projectIn(home, 'Deep/a/b/c/d/five');
      projectIn(home, 'Deep/.hidden/secret');
      projectIn(home, 'Deep/a/.git/modules/odd');
      projectIn(home, 'Deep/Photos Library.photoslibrary/resources/odd');
      // Inside a project: a sample that came with a package, a second
      // project in a subfolder, and worktrees that a tool keeps in a hidden
      // folder of the repository.
      projectIn(home, 'Deep/one/Assets/Samples/demo');
      projectIn(home, 'Deep/one/tools/editor');
      projectIn(home, 'Deep/one/.worktrees/fix');
      // A project without a Library is a project all the same.
      projectIn(home, 'Deep/a/plain', library: false);
      projectIn(home, 'Deep/a/plain/inner');
      // The chosen folder may be the project itself.
      projectIn(home, 'Single');
      projectIn(home, 'Single/Assets/Samples/demo');

      final service = await searching(home, ['Deep', 'Single']);
      expect(foundBy(service), [
        'Deep/a/b/c/four',
        'Deep/a/two',
        'Deep/one',
        'Single',
      ]);
      expect(projectOf(service, 'Single').folder, 'Single');

      // Whoever wants the hidden ones chooses their folder.
      final other = tempHome();
      projectIn(other, 'repo');
      projectIn(other, 'repo/.worktrees/fix');
      final direct = await searching(other, ['repo/.worktrees']);
      expect(foundBy(direct), ['repo/.worktrees/fix']);
    });

    test('no link is followed on the way, and a folder chosen twice over '
        'counts its projects once', () async {
      final home = tempHome();
      final elsewhere = tempHome();
      projectIn(elsewhere, 'far/away');
      projectIn(home, 'Other/behind-a-link');
      projectIn(home, 'Projects/client/racing');
      Link('${home.path}/Projects/far').createSync('${elsewhere.path}/far');
      Link('${home.path}/Projects/other').createSync('${home.path}/Other');
      Link('${home.path}/Projects/home').createSync(home.path);
      final service = await searching(home, ['Projects', 'Projects/client']);
      expect(foundBy(service), ['Projects/client/racing']);
      expect(projectOf(service, 'Projects/client/racing').folder, 'Projects');
    });

    test('several git worktrees of one project are separate projects, and '
        'each is called by as much of its path as tells it apart', () async {
      final home = tempHome();
      for (final worktree in ['main', 'feature-menu', 'hotfix']) {
        projectIn(home, 'Work/maze-game/$worktree/unity');
        fileOf('${home.path}/Work/maze-game/$worktree/.git', size: 64);
      }
      projectIn(home, 'Work/puzzle');
      final service = await searching(home, ['Work']);
      expect(foundBy(service), [
        'Work/maze-game/feature-menu/unity',
        'Work/maze-game/hotfix/unity',
        'Work/maze-game/main/unity',
        'Work/puzzle',
      ]);
      final titles = unityTitles(service.unityProjects!);
      expect(
        {
          for (final MapEntry(key: project, value: title) in titles.entries)
            project.relative: title,
        },
        {
          'Work/puzzle': 'puzzle',
          'Work/maze-game/feature-menu/unity': 'feature-menu/unity',
          'Work/maze-game/main/unity': 'main/unity',
          'Work/maze-game/hotfix/unity': 'hotfix/unity',
        },
      );
      // Each has a Library of its own, and clearing one leaves the others.
      final cleared = await searching(home, ['Work'], now: later);
      final run = await finished(
        cleared.startUnityClear(
          projectOf(cleared, 'Work/maze-game/main/unity'),
        ),
      );
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(
        Directory('${home.path}/Work/maze-game/main/unity/Library').listSync(),
        isEmpty,
      );
      for (final other in ['feature-menu', 'hotfix']) {
        expect(
          File(
            '${home.path}/Work/maze-game/$other/unity/Library/ArtifactDB',
          ).existsSync(),
          isTrue,
        );
      }
    });

    test('titles: the whole path when nothing shorter tells two apart', () {
      UnityProject at(String relative) => UnityProject(
        folder: relative.split('/').first,
        relative: relative,
        device: 1,
        inode: relative.hashCode,
        libraryInode: relative.hashCode + 1,
        bytes: 1,
      );
      final projects = [
        at('a/x/unity'),
        at('b/x/unity'),
        at('unity'),
        at('c/solo'),
      ];
      expect(unityTitles(projects).values.toList(), [
        'a/x/unity',
        'b/x/unity',
        'unity',
        'solo',
      ]);
      expect(unityTitles(const []), isEmpty);
    });

    test('a chosen folder that is gone, may not be read or is no longer a '
        'real folder is said so, and the others are still searched', () async {
      final home = tempHome();
      projectIn(home, 'Projects/space-game');
      projectIn(home, 'Gone/old-game');
      projectIn(home, 'Closed/secret-game');
      projectIn(home, 'Moved/racing');
      final service = await searching(home, [
        'Projects',
        'Gone',
        'Closed',
        'Moved',
      ]);
      expect(foundBy(service), hasLength(4));
      expect(service.searchTroubles, isEmpty);

      Directory('${home.path}/Gone').deleteSync(recursive: true);
      Process.runSync('/bin/chmod', ['000', '${home.path}/Closed']);
      Directory('${home.path}/Moved').renameSync('${home.path}/Elsewhere');
      Link('${home.path}/Moved').createSync('${home.path}/Elsewhere');
      service.remeasure();
      await idle(service);
      expect(foundBy(service), ['Projects/space-game']);
      expect(service.searchTroubles, {
        'Gone': FolderTrouble.missing,
        'Closed': FolderTrouble.unreadable,
        'Moved': FolderTrouble.unsafe,
      });
      // They stay chosen: the folder may come back.
      expect(service.searchFolders, ['Projects', 'Gone', 'Closed', 'Moved']);
    });

    test('the home folder is no project, whatever lies in it, and '
        '~/Library is never the Library of one', () async {
      final home = tempHome();
      // A home folder that somebody made a Unity project in.
      projectIn(home, '.', library: false);
      final precious = fileOf(
        '${home.path}/Library/Application Support/Notes/notes.db',
      );
      projectIn(home, 'Projects/space-game');
      Link('${home.path}/Projects/home').createSync(home.path);
      Link('${home.path}/Projects/up').createSync('..');
      final homeFacts = lstatPath(home.path)!;
      final libraryFacts = lstatPath('${home.path}/Library')!;
      // It has everything a project has.
      expect(
        unityProjectAt(home.path, homeFacts, currentUid())?.library,
        isNotNull,
      );

      expect(await refusalFor(home, home.path), FolderRefusal.home);
      final service = await searching(home, ['Projects'], now: later);
      expect(foundBy(service), ['Projects/space-game']);

      // Whatever is made up as a chosen folder or as a project: no search
      // finds the home folder, and no check lets its Library through.
      for (final chosen in ['', '.', '..', 'Projects/..', 'Projects/home']) {
        final search = findUnityProjects(home.path, [chosen], rules);
        expect(search.projects, isEmpty, reason: chosen);
        expect(search.troubles, {chosen: FolderTrouble.unsafe}, reason: chosen);
      }
      for (final (folder, relative) in [
        ('', ''),
        ('.', '.'),
        ('Projects', 'Projects/..'),
        ('Projects', 'Projects/home'),
        ('Projects', 'Projects/up'),
        ('Projects', ''),
        ('Projects', 'Projects/../Projects/../.'),
        ('Library', 'Library'),
      ]) {
        final forged = UnityProject(
          folder: folder,
          relative: relative,
          device: homeFacts.device,
          inode: homeFacts.inode,
          libraryInode: libraryFacts.inode,
          bytes: 1,
        );
        for (final chosen in [
          ['Projects'],
          [folder],
          ['', '.', 'Projects', 'Library'],
        ]) {
          expect(
            verifyUnityProject(home.path, chosen, rules, forged),
            isNull,
            reason: '$folder, $relative, $chosen',
          );
        }
        final run = await finished(service.startUnityClear(forged));
        expect(run.phase, ClearPhase.refused, reason: '$folder, $relative');
        expect(run.trouble, ClearTrouble.unsafePath);
      }
      expect(precious.existsSync(), isTrue);
      expect(precious.lengthSync(), 4096);
    });
  });

  group('what is kept where', () {
    test(
      'names, paths and sizes of projects stay in memory: the stored '
      'measurement has their sum, and nothing is written to the log',
      () async {
        final logs = <String>[];
        final original = debugPrint;
        debugPrint = (String? message, {int? wrapWidth}) =>
            logs.add(message ?? '');
        addTearDown(() => debugPrint = original);

        final home = tempHome();
        final first = projectIn(home, 'Projects/secret-game');
        final second = projectIn(home, 'Projects/client/racing');
        bigFile('$first/Library/Artifacts/big.bin', 52);
        bigFile('$second/Library/Artifacts/big.bin', 51);
        projectIn(home, 'Projects/small-one');
        final service = await searching(
          home,
          ['Projects'],
          // Reading what runs fails with words that name the project.
          lsof: () async => throw StateError('no lsof for $first'),
        );
        expect(foundBy(service), [
          'Projects/client/racing',
          'Projects/secret-game',
          'Projects/small-one',
        ]);
        // Largest first, and only what is large enough for a row counts.
        expect(service.unityProjects!.first.relative, 'Projects/secret-game');
        final sum =
            allocatedIn('$first/Library') + allocatedIn('$second/Library');
        expect(service.measurement!.bytes[unity], sum);
        expect(unityBytes(service.unityProjects!), sum);
        expect(service.measurement!.clearableBytes, sum);
        // The entry itself has no row: its projects have theirs.
        expect(service.measurement!.shown(VolumeGroup.clearNow), isEmpty);

        final run = await finished(
          service.startUnityClear(projectOf(service, 'Projects/secret-game')),
        );
        expect(run.phase, ClearPhase.refused);
        expect(logs.join('\n'), contains('StateError'));

        await Future<void>.delayed(const Duration(milliseconds: 100));
        final stored = File(
          '${home.path}/.volume-store/volume.json',
        ).readAsStringSync();
        expect(jsonDecode(stored)['entries'], containsPair(unity, sum));
        for (final written in [
          stored,
          storedFolders(home).readAsStringSync(),
          logs.join('\n'),
        ]) {
          for (final name in ['secret-game', 'racing', 'client', 'small-one']) {
            expect(written, isNot(contains(name)));
          }
          expect(written, isNot(contains(home.path)));
        }
        // And nothing else was written beside these two files.
        expect(
          [
            for (final file in Directory(
              '${home.path}/.volume-store',
            ).listSync())
              file.path.split('/').last,
          ]..sort(),
          ['volume-folders.json', 'volume.json'],
        );
      },
    );

    test('a fresh stored measurement has no names, so the projects are '
        'looked for again when the tab opens', () async {
      final home = tempHome();
      final first = projectIn(home, 'Projects/space-game');
      bigFile('$first/Library/Artifacts/big.bin', 51);
      fileOf('${home.path}/Library/Caches/go-build/ab/a.bin');
      final now = DateTime(2026, 12, 23, 9, 0);
      final answers = ['${home.path}/Projects'];
      final before = serviceOf(
        home,
        now: () => now,
        chooseFolder: (_, _) async => answers.removeAt(0),
      );
      await measured(before);
      await before.addSearchFolder(message: 'Choose', button: 'Choose');
      await idle(before);
      expect(foundBy(before), ['Projects/space-game']);
      await Future<void>.delayed(const Duration(milliseconds: 100));

      // Another project arrives, and a cache grows; ten minutes later the
      // stored sizes still count as fresh.
      final second = projectIn(home, 'Projects/racing');
      bigFile('$second/Library/Artifacts/big.bin', 53);
      fileOf('${home.path}/Library/Caches/go-build/ab/b.bin', size: 1 << 20);
      final goBuild = before.measurement!.bytes['go-build'];
      final after = serviceOf(
        home,
        now: () => now.add(const Duration(minutes: 10)),
      );
      expect(after.unityProjects, isNull);
      await measured(after);
      expect(foundBy(after), ['Projects/racing', 'Projects/space-game']);
      expect(
        after.measurement!.bytes[unity],
        allocatedIn('$first/Library') + allocatedIn('$second/Library'),
      );
      expect(after.measurement!.at, now, reason: 'no new round');
      expect(after.measurement!.bytes['go-build'], goBuild);
    });

    test(
      'a sum from folders that are not chosen any more is dropped',
      () async {
        final home = tempHome();
        final first = projectIn(home, 'Projects/space-game');
        bigFile('$first/Library/Artifacts/big.bin', 51);
        final service = await searching(home, ['Projects']);
        expect(service.measurement!.bytes[unity], greaterThan(0));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        storedFolders(home).deleteSync();

        final next = serviceOf(home);
        await measured(next);
        expect(next.measurement!.bytes.containsKey(unity), isFalse);
        expect(next.measurement!.clearableBytes, 0);
      },
    );
  });

  group('clearing the Library of one project', () {
    test('only what is inside Library goes: Build, Assets, UserSettings and '
        'everything else stay, and so does the folder itself', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      final other = projectIn(home, 'Projects/racing');
      final library = '$path/Library';
      // What a Library holds besides plain files: folders that may not be
      // written, a link out of it, and a second name of a file outside.
      fileOf('$path/Assets/keep.bin', size: 1 << 16);
      Link('$library/link-to-assets').createSync('$path/Assets');
      Process.runSync('/bin/ln', ['$path/Assets/keep.bin', '$library/copy']);
      Process.runSync('/bin/chmod', ['-R', 'a-w', '$library/PackageCache']);
      // Neighbours with nearly the name, and a Library further in.
      fileOf('$path/Library2/keep');
      fileOf('$path/LibraryBackup/keep');
      fileOf('$path/Library.meta');
      fileOf('$path/Assets/Library/keep');
      fileOf('$path/Assets/Plugins/Library/keep');
      final before = {...around(path, library), ...around(other, '-')};
      final expected = allocatedIn(library);
      var free = 500;
      final service = await searching(
        home,
        ['Projects'],
        now: later,
        df: () async => (total: 1000, free: free += 250),
      );
      final project = projectOf(service, 'Projects/space-game');
      expect(project.bytes, expected);

      final run = await finished(service.startUnityClear(project));
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(run.entryId, unity);
      expect(run.expectedBytes, expected);
      expect(run.leftBehind, 0, reason: '${run.leftReasons}');
      expect(run.deletedFiles, greaterThan(5));
      expect(run.freedBytes, 250);
      expect(Directory(library).existsSync(), isTrue);
      expect(Directory(library).listSync(followLinks: false), isEmpty);
      expect({...around(path, library), ...around(other, '-')}, before);
      expect(File('$path/Assets/keep.bin').lengthSync(), 1 << 16);
      // No Temp folder was made, and none is needed.
      expect(Directory('$path/Temp').existsSync(), isFalse);

      // The row is measured again: this project has nothing left to clear.
      await idle(service);
      expect(
        projectOf(service, 'Projects/space-game').bytes,
        lessThan(shownThreshold),
      );
      expect(projectOf(service, 'Projects/racing').bytes, greaterThan(0));
    });

    test('is refused while Unity has the project open, however that '
        'shows', () async {
      const editor =
          '/Applications/Unity/Hub/Editor/6000.0.1f1/Unity.app/Contents'
          '/MacOS/Unity';
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      // A second project whose name only begins the same.
      projectIn(home, 'Projects/space-game-2');
      final cases = <(String, List<OpenFile>, List<ProcessLine>, List<String>)>[
        (
          'Unity holds the lock file',
          [
            OpenFile(
              pid: 41,
              command: 'Unity',
              path: '$path/Temp/UnityLockfile',
            ),
          ],
          const [],
          ['Unity'],
        ),
        (
          'Unity has a file of the Library mapped',
          [
            OpenFile(
              pid: 41,
              command: 'Unity',
              path: '$path/Library/ArtifactDB',
            ),
          ],
          const [],
          ['Unity'],
        ),
        (
          'a program works in the folder of the project',
          [OpenFile(pid: 42, command: 'Unity', path: path)],
          const [],
          ['Unity'],
        ),
        (
          'Unity in batch mode, without a window, named the project',
          const [OpenFile(pid: 43, command: 'Unity', path: '/dev/null')],
          [
            ProcessLine(
              pid: 43,
              line:
                  '$editor -batchmode -nographics -projectPath $path '
                  '-executeMethod Build.All -quit',
            ),
          ],
          ['Unity'],
        ),
        (
          'a helper of Unity that keeps nothing open',
          const [],
          [
            ProcessLine(
              pid: 44,
              line: 'UnityPackageManager -projectPath "$path"',
            ),
          ],
          ['pid 44'],
        ),
        (
          'another program has a file of the project open',
          [
            OpenFile(
              pid: 45,
              command: 'Code Helper',
              path: '$path/Assets/Scripts/Player.cs',
            ),
          ],
          const [],
          ['Code Helper'],
        ),
      ];
      for (final (why, open, processes, names) in cases) {
        lockIn(path);
        final service = await searching(
          home,
          ['Projects'],
          now: later,
          lsof: () async => open,
          processes: (_) async => processes,
        );
        final run = await finished(
          service.startUnityClear(projectOf(service, 'Projects/space-game')),
        );
        expect(run.phase, ClearPhase.inUse, reason: why);
        expect(run.trouble, ClearTrouble.inUse, reason: why);
        expect(run.usedBy, names, reason: why);
        expect(
          File('$path/Library/ArtifactDB').existsSync(),
          isTrue,
          reason: why,
        );
      }
    });

    test('is not held up by what uses something else: Unity Hub, a Unity '
        'with another project, and this app itself', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      final other = projectIn(home, 'Projects/space-game-2');
      final service = await searching(
        home,
        ['Projects'],
        now: later,
        lsof: () async => [
          const OpenFile(
            pid: 30,
            command: 'Unity Hub',
            path: '/Applications/Unity Hub.app/Contents/Resources/app.asar',
          ),
          OpenFile(
            pid: 41,
            command: 'Unity',
            path: '$other/Temp/UnityLockfile',
          ),
          OpenFile(pid: 41, command: 'Unity', path: other),
          // The folder the projects lie in is not a project.
          OpenFile(pid: 50, command: 'zsh', path: '${home.path}/Projects'),
          // This app may be measuring the project right now.
          OpenFile(pid: pid, command: 'brainrot', path: '$path/Library'),
        ],
        processes: (_) async => [
          const ProcessLine(
            pid: 30,
            line: '/Applications/Unity Hub.app/Contents/MacOS/Unity Hub',
          ),
          ProcessLine(pid: 41, line: 'Unity -projectPath $other -useHub'),
        ],
      );
      final run = await finished(
        service.startUnityClear(projectOf(service, 'Projects/space-game')),
      );
      expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
      expect(Directory('$path/Library').listSync(), isEmpty);
      // The one that Unity has open is refused, and nothing of it is gone.
      await idle(service);
      final busy = await finished(
        service.startUnityClear(projectOf(service, 'Projects/space-game-2')),
      );
      expect(busy.phase, ClearPhase.inUse);
      expect(busy.usedBy, ['Unity']);
      expect(File('$other/Library/ArtifactDB').existsSync(), isTrue);
    });

    test('the real lsof and ps find a program that holds the lock file open '
        'or was started with the project', () async {
      final home = tempHome();
      final held = projectIn(home, 'Projects/held-open');
      final named = projectIn(home, 'Projects/named');
      final free = projectIn(home, 'Projects/nobody');
      final holder = await Process.start('/usr/bin/tail', [
        '-f',
        lockIn(held).path,
      ]);
      addTearDown(holder.kill);
      // After "--" nothing is a switch of perl any more.
      final batch = await Process.start('/usr/bin/perl', [
        '-e',
        'sleep 60',
        '--',
        '-batchmode',
        '-projectPath',
        named,
      ]);
      addTearDown(batch.kill);
      // Until lsof can see the file in the hands of tail.
      await Future<void>.delayed(const Duration(milliseconds: 300));

      final service = await searching(
        home,
        ['Projects'],
        realTools: true,
        now: later,
      );
      for (final (relative, program) in [
        ('Projects/held-open', 'tail'),
        ('Projects/named', 'perl'),
      ]) {
        final run = await finished(
          service.startUnityClear(projectOf(service, relative)),
        );
        expect(run.phase, ClearPhase.inUse, reason: relative);
        expect(run.usedBy, contains(contains(program)), reason: relative);
      }
      expect(File('$held/Library/ArtifactDB').existsSync(), isTrue);
      expect(File('$named/Library/ArtifactDB').existsSync(), isTrue);
      final run = await finished(
        service.startUnityClear(projectOf(service, 'Projects/nobody')),
      );
      expect(run.phase, ClearPhase.done, reason: '${run.usedBy}');
      expect(Directory('$free/Library').listSync(), isEmpty);
    });

    test('a lock file that nobody holds was left by a crash, and stops '
        'blocking once it has stood for ten minutes', () async {
      expect(rules.quietFor, const Duration(minutes: 10));
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      final lock = lockIn(path);
      fileOf('$path/Temp/UnityTempFile-1a2b');

      // A moment after the crash, or while Unity is just starting.
      final early = await searching(home, ['Projects']);
      final refused = await finished(
        early.startUnityClear(projectOf(early, 'Projects/space-game')),
      );
      expect(refused.phase, ClearPhase.refused);
      expect(refused.trouble, ClearTrouble.unityLocked);
      expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);

      // The folder it lies in was written to since: Unity works there.
      final service = await searching(home, ['Projects'], now: later);
      writeAt(later(), '$path/Temp');
      final busy = await finished(
        service.startUnityClear(projectOf(service, 'Projects/space-game')),
      );
      expect(busy.trouble, ClearTrouble.unityLocked);
      expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);

      // An hour later, with nothing changed since.
      writeAt(DateTime.now(), '$path/Temp');
      final run = await finished(
        service.startUnityClear(projectOf(service, 'Projects/space-game')),
      );
      expect(run.phase, ClearPhase.done, reason: '${run.trouble}');
      expect(Directory('$path/Library').listSync(), isEmpty);
      // What the crash left stays where it is: Unity tidies it up itself.
      expect(lock.existsSync(), isTrue);
      expect(File('$path/Temp/UnityTempFile-1a2b').existsSync(), isTrue);
    });

    test('a lock that is not a plain file of the user in a real folder '
        'blocks, however old it is', () async {
      for (final (why, make) in <(String, void Function(String project))>[
        (
          'a folder with the name of the lock',
          (project) => fileOf('$project/Temp/UnityLockfile/inside'),
        ),
        (
          'a link with the name of the lock',
          (project) {
            fileOf('$project/elsewhere/lock');
            Link(
              '$project/Temp/UnityLockfile',
            ).createSync('$project/elsewhere/lock', recursive: true);
          },
        ),
        (
          'a Temp folder that is a link, as with a RAM disk',
          (project) {
            fileOf('$project/elsewhere/UnityLockfile');
            Link('$project/Temp').createSync('$project/elsewhere');
          },
        ),
      ]) {
        final home = tempHome();
        final path = projectIn(home, 'Projects/space-game');
        make(path);
        final service = await searching(home, ['Projects'], now: later);
        final run = await finished(
          service.startUnityClear(projectOf(service, 'Projects/space-game')),
        );
        expect(run.phase, ClearPhase.refused, reason: why);
        expect(run.trouble, ClearTrouble.unityLocked, reason: why);
        expect(
          File('$path/Library/ArtifactDB').existsSync(),
          isTrue,
          reason: why,
        );
      }
      // A Temp folder without a lock is what a closed project may have.
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      fileOf('$path/Temp/leftover.txt');
      final service = await searching(home, ['Projects']);
      final run = await finished(
        service.startUnityClear(projectOf(service, 'Projects/space-game')),
      );
      expect(run.phase, ClearPhase.done);
    });

    test('the lock rule itself', () {
      const plain = (device: 1, inode: 2, changedAt: 1000, isPlain: true);
      expect(isLeftBehind(plain, 1000), isTrue);
      expect(isLeftBehind(plain, 5000), isTrue);
      expect(isLeftBehind(plain, 999), isFalse);
      const odd = (device: 1, inode: 2, changedAt: 1000, isPlain: false);
      expect(isLeftBehind(odd, 5000), isFalse);

      final home = tempHome();
      final path = projectIn(home, 'game');
      expect(unityLockAt(path), isNull);
      Directory('$path/Temp').createSync();
      expect(unityLockAt(path), isNull);
      final lock = lockIn(path);
      final seen = unityLockAt(path)!;
      expect(seen.isPlain, isTrue);
      expect(seen.inode, lstatPath(lock.path)!.inode);
      // The later of the two: the file and the folder it lies in.
      writeAt(later(), '$path/Temp');
      expect(unityLockAt(path)!.changedAt, greaterThan(seen.changedAt));
    });

    test('Unity opens the project between the look and the deleting: '
        'nothing is deleted', () async {
      for (final hadLock in [false, true]) {
        final home = tempHome();
        final path = projectIn(home, 'Projects/space-game');
        if (hadLock) lockIn(path);
        final service = await searching(
          home,
          ['Projects'],
          now: later,
          // After the lock was looked at, right before the deleting. Unity
          // writes its lock anew, and nobody saw it start.
          lsof: () async {
            final lock = File('$path/Temp/UnityLockfile');
            if (lock.existsSync()) lock.deleteSync();
            lockIn(path);
            return const [];
          },
        );
        final run = await finished(
          service.startUnityClear(projectOf(service, 'Projects/space-game')),
        );
        expect(run.phase, ClearPhase.done, reason: '$hadLock');
        expect(run.deletedFiles, 0, reason: '$hadLock');
        expect(run.leftBehind, 1);
        expect(run.leftReasons, {'busy'});
        expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);
      }
    });

    test(
      'right before deleting everything is asked again: still in a '
      'chosen folder, still a Unity project, still the same folders',
      () async {
        final cases =
            <(String, void Function(String home, VolumeService service))>[
              (
                'its folder was taken off the list',
                (home, service) => service.removeSearchFolder('Projects'),
              ),
              (
                'another project took its name',
                (home, service) {
                  Directory(
                    '$home/Projects/space-game',
                  ).renameSync('$home/Projects/moved');
                  projectIn(Directory(home), 'Projects/space-game');
                },
              ),
              (
                'another folder took the name of its Library',
                (home, service) {
                  Directory(
                    '$home/Projects/space-game/Library',
                  ).renameSync('$home/Projects/space-game/Library.old');
                  fileOf('$home/Projects/space-game/Library/new.bin');
                },
              ),
              (
                'a link took the place of its Library',
                (home, service) {
                  Directory(
                    '$home/Projects/space-game/Library',
                  ).renameSync('$home/precious');
                  Link(
                    '$home/Projects/space-game/Library',
                  ).createSync('$home/precious');
                },
              ),
              (
                'it is no Unity project any more',
                (home, service) => File(
                  '$home/Projects/space-game/ProjectSettings/ProjectVersion.txt',
                ).deleteSync(),
              ),
              (
                'its Assets became a link',
                (home, service) {
                  Directory(
                    '$home/Projects/space-game/Assets',
                  ).renameSync('$home/assets');
                  Link(
                    '$home/Projects/space-game/Assets',
                  ).createSync('$home/assets');
                },
              ),
              (
                'a link stands on the way to it',
                (home, service) {
                  Directory('$home/Projects').renameSync('$home/Real');
                  Link('$home/Projects').createSync('$home/Real');
                },
              ),
              (
                'the folder it lies in became a project itself',
                (home, service) =>
                    projectIn(Directory(home), 'Projects', library: false),
              ),
            ];
        for (final (why, change) in cases) {
          final home = tempHome();
          projectIn(home, 'Projects/space-game');
          late VolumeService service;
          service = await searching(
            home,
            ['Projects'],
            now: later,
            lsof: () async {
              change(home.path, service);
              return const [];
            },
          );
          final project = projectOf(service, 'Projects/space-game');
          final before = [
            for (final entity in home.listSync(
              recursive: true,
              followLinks: false,
            ))
              if (entity is File) entity.path,
          ].length;
          final run = await finished(service.startUnityClear(project));
          expect(run.phase, ClearPhase.done, reason: why);
          expect(run.deletedFiles, 0, reason: why);
          expect(run.leftBehind, 1, reason: why);
          expect(run.leftReasons, {'unsafe'}, reason: why);
          // Not one file went, wherever it lies now. The changes above only
          // added some, and one took the file that says which Unity it is.
          final after = [
            for (final entity in home.listSync(
              recursive: true,
              followLinks: false,
            ))
              if (entity is File) entity.path,
          ].length;
          expect(after, greaterThanOrEqualTo(before - 1), reason: why);
          expect(
            [
              for (final entity in home.listSync(
                recursive: true,
                followLinks: false,
              ))
                if (entity.path.endsWith('/ArtifactDB')) entity.path,
            ],
            isNotEmpty,
            reason: why,
          );
        }
      },
    );

    test('what changed before the question is refused at once', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      final service = await searching(home, ['Projects'], now: later);
      final project = projectOf(service, 'Projects/space-game');
      Directory('$path/Library').renameSync('$path/Library.old');
      fileOf('$path/Library/new.bin');
      final run = await finished(service.startUnityClear(project));
      expect(run.phase, ClearPhase.refused);
      expect(run.trouble, ClearTrouble.unsafePath);
      expect(File('$path/Library/new.bin').existsSync(), isTrue);
      expect(File('$path/Library.old/ArtifactDB').existsSync(), isTrue);
    });

    test('a project is cleared by what the service found itself, never by '
        'what the interface names, and never by the id of the entry', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      final precious = fileOf('${home.path}/Documents/Library/thesis.doc');
      projectIn(home, 'Documents', library: false);
      final service = await searching(home, ['Projects'], now: later);
      final found = projectOf(service, 'Projects/space-game');
      final documents = lstatPath('${home.path}/Documents')!;
      final library = lstatPath('${home.path}/Documents/Library')!;
      // A project that looks real in every way, in a folder nobody chose.
      final forged = UnityProject(
        folder: 'Documents',
        relative: 'Documents',
        device: documents.device,
        inode: documents.inode,
        libraryInode: library.inode,
        bytes: 1 << 30,
      );
      final refused = await finished(service.startUnityClear(forged));
      expect(refused.phase, ClearPhase.refused);
      expect(refused.trouble, ClearTrouble.unsafePath);
      expect(precious.existsSync(), isTrue);
      // The one that was found, with another path put on it.
      final moved = UnityProject(
        folder: found.folder,
        relative: 'Documents',
        device: found.device,
        inode: found.inode,
        libraryInode: found.libraryInode,
        bytes: found.bytes,
      );
      expect(
        (await finished(service.startUnityClear(moved))).phase,
        ClearPhase.refused,
      );
      expect(precious.existsSync(), isTrue);
      expect(() => service.startClear(unity), throwsArgumentError);
      expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);

      // The same project, as another look of the tab found it again.
      final again = UnityProject(
        folder: found.folder,
        relative: found.relative,
        device: found.device,
        inode: found.inode,
        libraryInode: found.libraryInode,
        bytes: 7,
      );
      final run = await finished(service.startUnityClear(again));
      expect(run.phase, ClearPhase.done);
      expect(run.expectedBytes, found.bytes);
      expect(Directory('$path/Library').listSync(), isEmpty);
    });

    test('without knowing what runs nothing is cleared', () async {
      for (final failing in ['lsof', 'ps']) {
        final home = tempHome();
        final path = projectIn(home, 'Projects/space-game');
        final service = await searching(
          home,
          ['Projects'],
          now: later,
          lsof: failing == 'lsof' ? () async => null : null,
          processes: failing == 'ps' ? (_) async => null : null,
        );
        final run = await finished(
          service.startUnityClear(projectOf(service, 'Projects/space-game')),
        );
        expect(run.phase, ClearPhase.refused, reason: failing);
        expect(run.trouble, ClearTrouble.checkFailed, reason: failing);
        expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);
      }
    });

    test('a build that may only look clears no project, and one clearing '
        'runs at a time', () async {
      final home = tempHome();
      final path = projectIn(home, 'Projects/space-game');
      projectIn(home, 'Projects/racing');
      final looking = await searching(
        home,
        ['Projects'],
        now: later,
        clearingEnabled: false,
      );
      expect(
        () =>
            looking.startUnityClear(projectOf(looking, 'Projects/space-game')),
        throwsStateError,
      );
      expect(File('$path/Library/ArtifactDB').existsSync(), isTrue);

      final service = await searching(home, ['Projects'], now: later);
      final first = service.startUnityClear(
        projectOf(service, 'Projects/space-game'),
      );
      expect(
        () => service.startUnityClear(projectOf(service, 'Projects/racing')),
        throwsStateError,
      );
      await finished(first);
    });
  });
}
