import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/services/volume_stat.dart';
import 'package:cuddly_waffle/ui/docker_model.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';

void main() {
  group('the catalog itself', () {
    // Folders directly under home that only hold caches; an entry whose
    // path begins anywhere else has no business in the catalog.
    const allowedTops = {
      'Library',
      'go',
      '.gradle',
      '.npm',
      '.cache',
      '.bun',
      '.android',
    };

    // What macOS protects or what holds the owner's own files; reading any
    // of these would prompt or worse, so no entry may even point near them.
    const protected = [
      'Desktop',
      'Documents',
      'Downloads',
      'Pictures',
      'Movies',
      'Music',
      'Public',
      '.Trash',
      'Library/Containers',
      'Library/Group Containers',
      'Library/Mail',
      'Library/Messages',
      'Library/Safari',
      'Library/Mobile Documents',
      'Library/CloudStorage',
    ];

    // The one place in the container of another program, in full: the cache
    // of compiled models that the photo analysis of macOS keeps, which holds
    // no photos and no documents. macOS may ask the owner before the app
    // reads it. Whatever else points into a protected folder still fails.
    const allowedInProtected = {
      'photo-analysis':
          'Library/Containers/com.apple.mediaanalysisd/Data/Library/Caches'
          '/com.apple.mediaanalysisd/com.apple.e5rt.e5bundlecache',
    };

    // ~/.local holds the tools and the data of its owner, so it is no cache
    // place. The one folder in it that the catalog knows is named in full:
    // the versions of Claude Code, of which only single files ever go.
    const allowedElsewhere = {'claude-code': '.local/share/claude/versions'};

    // The places outside the home folder, in full. Nothing in them is ever
    // cleared; see the test below.
    const allowedOutside = {
      'tmp': ['/private/tmp'],
      'apple-intelligence': [
        '/System/Library/AssetsV2'
            '/com_apple_MobileAsset_UAF_FM_GenerativeModels',
        '/System/Library/AssetsV2/com_apple_MobileAsset_UAF_FM_Visual',
      ],
    };

    test('every path stays inside home, below a cache place, and never in '
        'a protected folder', () {
      for (final entry in volumeCatalog) {
        final paths = [
          ...entry.paths,
          if (entry.patternParent case final parent?) '$parent/x.ShipIt',
          if (entry.nested case final nested?) nested.root,
          if (entry.downloads case final downloads?)
            downloads.twoHexDigits
                ? '${downloads.parent}/00'
                : '${downloads.parent}/${downloads.kinds.first}-1',
          if (entry.versions case final versions?) versions.folder,
        ];
        if (entry.isDocker || entry.outside != null || entry.projects != null) {
          expect(
            paths,
            isEmpty,
            reason:
                '${entry.id}: Docker is numbers only, a place outside '
                'the home folder has nothing in it, and the projects of '
                'Unity lie where their owner says; see the tests below',
          );
          continue;
        }
        expect(paths, isNotEmpty, reason: '${entry.id} has nowhere to look');
        for (final path in paths) {
          final segments = path.split('/');
          expect(path.startsWith('/'), isFalse, reason: '${entry.id}: $path');
          expect(
            segments.any((s) => s.isEmpty || s == '.' || s == '..'),
            isFalse,
            reason: '${entry.id}: $path must not wander',
          );
          expect(
            segments.length,
            greaterThanOrEqualTo(2),
            reason:
                '${entry.id}: $path points at home itself or a whole '
                'folder directly under it',
          );
          if (path != allowedElsewhere[entry.id]) {
            expect(
              allowedTops,
              contains(segments.first),
              reason: '${entry.id}: $path begins outside every cache place',
            );
          }
          if (path == allowedInProtected[entry.id]) continue;
          for (final bad in protected) {
            expect(
              path == bad || path.startsWith('$bad/'),
              isFalse,
              reason: '${entry.id}: $path lies in protected $bad',
            );
          }
        }
      }
    });

    test('the one protected place belongs to the entry that names it, and '
        'only what was left unfinished there', () {
      for (final entry in volumeCatalog) {
        final nested = entry.nested;
        expect(
          nested?.root,
          allowedInProtected[entry.id],
          reason: '${entry.id}: only this entry may look below a fixed folder',
        );
        if (nested == null) continue;
        expect(entry.group, VolumeGroup.clearNow);
        expect(entry.paths, isEmpty, reason: 'never the folder as a whole');
        expect(entry.patternParent, isNull);
        expect(entry.perChild, isFalse);
        expect(
          nested.quietFor,
          greaterThanOrEqualTo(const Duration(minutes: 5)),
        );
        // Every step is a whole name, never a piece of one or a way out.
        expect(
          nested.steps,
          hasLength('/'.allMatches(nested.shown).length + 1),
        );
        for (final step in nested.steps) {
          expect(step, startsWith('^'));
          expect(step, endsWith(r'$'));
          for (final name in ['', '.', '..', 'a/b', '../x', 'a\nb', '*']) {
            expect(
              RegExp(step).hasMatch(name),
              isFalse,
              reason: '$step: $name',
            );
          }
        }
      }

      final steps = [
        for (final step in entryOf('photo-analysis')!.nested!.steps)
          RegExp(step),
      ];
      final hash = 'A1B2C3D4' * 8;
      for (final build in ['24D70', '23H124', '24A335', '25A5279m']) {
        expect(steps[0].hasMatch(build), isTrue, reason: build);
      }
      for (final build in ['24D70 ', 'Caches', '24d70', '.24D70', hash]) {
        expect(steps[0].hasMatch(build), isFalse, reason: build);
      }
      expect(steps[1].hasMatch(hash), isTrue);
      expect(steps[1].hasMatch(hash.toLowerCase()), isTrue);
      for (final folder in [
        '${hash}0',
        hash.substring(1),
        'G${hash.substring(1)}',
      ]) {
        expect(steps[1].hasMatch(folder), isFalse, reason: folder);
      }
      for (final copy in ['$hash.tmp.1.bundle', '$hash.tmp.90210.bundle']) {
        expect(steps[2].hasMatch(copy), isTrue, reason: copy);
      }
      for (final kept in [
        // The finished model, and the file beside it.
        '$hash.bundle',
        'model.milhash',
        // Near misses.
        '$hash.tmp.bundle',
        '$hash.tmp..bundle',
        '$hash.tmp.1.bundle.bak',
        '$hash.tmp.1.bundle ',
        '$hash.tmp.1.bundle\n',
        '$hash.tmp.1x.bundle',
        '$hash.tmp.-1.bundle',
        '$hash.TMP.1.bundle',
        '${hash.substring(1)}.tmp.1.bundle',
        'x$hash.tmp.1.bundle',
        '.tmp.1.bundle',
        '$hash.tmp.1',
        hash,
      ]) {
        expect(steps[2].hasMatch(kept), isFalse, reason: kept);
      }
    });

    test('single files go only from the folder of the versions of Claude '
        'Code, and only those with the name of a version', () {
      for (final entry in volumeCatalog) {
        final versions = entry.versions;
        expect(
          versions?.folder,
          allowedElsewhere[entry.id],
          reason: '${entry.id}: only this entry may delete single files',
        );
        if (versions == null) continue;
        expect(entry.group, VolumeGroup.clearNow);
        expect(entry.paths, isEmpty, reason: 'never the folder as a whole');
        expect(entry.patternParent, isNull);
        expect(entry.nested, isNull);
        expect(entry.perChild, isFalse);
        expect(entry.outside, isNull);
        // The link is only read; it says which version to keep.
        expect(versions.current, '.local/bin/claude');
        expect(
          versions.quietFor,
          greaterThanOrEqualTo(const Duration(minutes: 5)),
        );
        // A whole name, never a piece of one or a way out of the folder.
        expect(versions.name, startsWith('^'));
        expect(versions.name, endsWith(r'$'));
        final name = RegExp(versions.name);
        for (final version in ['2.1.356', '2.0.0', '10.20.3000', '0.2.9']) {
          expect(name.hasMatch(version), isTrue, reason: version);
        }
        for (final other in [
          '',
          '.',
          '..',
          '2.1',
          '2.1.',
          '2.1.356.',
          '2.1.356.bak',
          '2.1.356 ',
          ' 2.1.356',
          '2.1.356\n',
          '2.1.356-beta',
          'v2.1.356',
          '.2.1.356',
          '2.1.356/x',
          '../2.1.356',
          '2.1.x',
          '2-1-356',
          'latest',
          'claude',
          '*',
        ]) {
          expect(name.hasMatch(other), isFalse, reason: other);
        }
      }
    });

    test('what lies outside the home folder is named in full, only shown, '
        'and never part of what can be cleared', () {
      for (final entry in volumeCatalog) {
        final outside = entry.outside;
        expect(
          outside?.roots,
          allowedOutside[entry.id],
          reason: '${entry.id}: no other entry may leave the home folder',
        );
        if (outside == null) continue;
        expect(entry.isClearable, isFalse, reason: entry.id);
        expect(entry.group, isNot(VolumeGroup.clearNow), reason: entry.id);
        expect(entry.paths, isEmpty);
        expect(entry.patternParent, isNull);
        expect(entry.nested, isNull);
        expect(entry.versions, isNull);
        expect(entry.heldBy, isEmpty);
        for (final root in outside.roots) {
          expect(root, startsWith('/'));
          expect(
            root.split('/').any((s) => s == '.' || s == '..'),
            isFalse,
            reason: root,
          );
          expect(root, isNot(startsWith('/Users')));
          expect(root, isNot(endsWith('/')));
        }
        // Whatever the group: an entry like this one would be refused.
        final measurement = VolumeMeasurement(
          bytes: {entry.id: 90 * 1000 * 1000 * 1000},
        );
        expect(measurement.clearableBytes, 0, reason: entry.id);
        expect(measurement.shown(VolumeGroup.clearNow), isEmpty);
      }
      // Folder by folder only in /private/tmp; the models count as a whole.
      expect(entryOf('tmp')!.outside!.largeChildren, isTrue);
      expect(entryOf('tmp')!.group, VolumeGroup.reviewFirst);
      final models = entryOf(VolumeEntry.appleIntelligenceId)!;
      expect(models.outside!.largeChildren, isFalse);
      expect(models.group, VolumeGroup.advice);
      // And nothing else is advice: every other row has a button of its own.
      for (final entry in volumeCatalog) {
        expect(
          entry.group == VolumeGroup.advice,
          entry.id == VolumeEntry.appleIntelligenceId,
          reason: entry.id,
        );
        expect(
          entry.isClearable,
          entry.group == VolumeGroup.clearNow,
          reason: entry.id,
        );
      }
    });

    test('only the Library folders of Unity projects have no fixed place, '
        'and the folders to look in can never be the protected ones', () {
      for (final entry in volumeCatalog) {
        final unity = entry.projects;
        expect(
          unity != null,
          entry.id == VolumeEntry.unityId,
          reason: '${entry.id}: no other entry may take a path from its owner',
        );
        if (unity == null) continue;
        expect(entry.group, VolumeGroup.clearNow);
        expect(entry.paths, isEmpty, reason: 'no folder is fixed');
        expect(entry.patternParent, isNull);
        expect(entry.nested, isNull);
        expect(entry.versions, isNull);
        expect(entry.outside, isNull);
        expect(entry.perChild, isFalse);
        expect(entry.heldBy, isEmpty);
        // A limited depth: never the whole of what lies below a folder.
        expect(unity.depth, inInclusiveRange(1, 6));
        expect(
          unity.quietFor,
          greaterThanOrEqualTo(const Duration(minutes: 5)),
        );
      }
      // What makes a project, and the one folder of it that is cleared.
      expect(UnityLibraries.assets, 'Assets');
      expect(UnityLibraries.packages, 'Packages');
      expect(UnityLibraries.version, 'ProjectSettings/ProjectVersion.txt');
      expect(UnityLibraries.version, startsWith('${UnityLibraries.settings}/'));
      expect(UnityLibraries.library, 'Library');
      expect(UnityLibraries.lockFile, 'Temp/UnityLockfile');
      expect(UnityLibraries.lockFile, startsWith('${UnityLibraries.temp}/'));

      // The folder of every program's data is itself called Library, so it
      // is the first that may never be chosen; the Trash is the other.
      expect(protectedTops, containsAll(['Library', '.Trash']));
      for (final name in protectedTops) {
        for (final spelling in [name, name.toLowerCase(), name.toUpperCase()]) {
          expect(searchFolderShape(spelling), 'protected', reason: spelling);
          expect(searchFolderShape('$spelling/Caches'), 'protected');
        }
      }
      // The search enters no hidden folder and no photo library.
      for (final name in ['Projects', 'my.game', 'Library', 'node_modules']) {
        expect(isSearched(name), isTrue, reason: name);
      }
      for (final name in [
        '',
        '.',
        '..',
        '.git',
        '.Trash',
        '.config',
        'Photos Library.photoslibrary',
        'Old.PHOTOSLIBRARY',
      ]) {
        expect(isSearched(name), isFalse, reason: name);
      }
      // The entry has no row and cannot be cleared as a whole: its sum
      // counts as clearable, and each project has a row and a button.
      final measurement = VolumeMeasurement(
        bytes: {VolumeEntry.unityId: 9 * 1000 * 1000 * 1000},
      );
      expect(measurement.shown(VolumeGroup.clearNow), isEmpty);
      expect(measurement.clearableBytes, 9 * 1000 * 1000 * 1000);
    });

    test('ids are unique and findable', () {
      final ids = [for (final entry in volumeCatalog) entry.id];
      expect(ids.toSet().length, ids.length);
      for (final id in ids) {
        expect(entryOf(id)!.id, id);
      }
      expect(entryOf('nope'), isNull);
    });

    test('every entry has its words', () {
      for (final entry in volumeCatalog) {
        expect(
          VolumeStrings.name(entry.id),
          isNot(entry.id),
          reason: '${entry.id} needs a name in plain words',
        );
        expect(
          VolumeStrings.consequence(entry.id),
          isNotEmpty,
          reason: '${entry.id} needs its consequence spelled out',
        );
        // The projects of Unity lie where they were found, each for itself.
        if (entry.projects == null) {
          expect(VolumeStrings.place(entry), isNotEmpty);
        }
      }
      expect(
        VolumeStrings.unityPlace(
          const UnityProject(
            folder: 'Projects',
            relative: 'Projects/space-game',
            device: 1,
            inode: 2,
            libraryInode: 3,
            bytes: 4,
          ),
        ),
        '~/Projects/space-game/Library',
      );
      // The place says which folders go, not the whole cache.
      expect(
        VolumeStrings.place(entryOf('photo-analysis')!),
        allOf(
          startsWith('~/Library/Containers/com.apple.mediaanalysisd/'),
          endsWith('/com.apple.e5rt.e5bundlecache/*/*/*.tmp.*.bundle'),
        ),
      );
      expect(
        VolumeStrings.place(entryOf('claude-code')!),
        '~/.local/share/claude/versions',
      );
      // Outside the home folder there is no ~ to begin with.
      expect(VolumeStrings.place(entryOf('tmp')!), '/private/tmp');
      expect(
        VolumeStrings.place(entryOf(VolumeEntry.appleIntelligenceId)!),
        '/System/Library/AssetsV2'
        '/com_apple_MobileAsset_UAF_FM_GenerativeModels, '
        '/System/Library/AssetsV2/com_apple_MobileAsset_UAF_FM_Visual',
      );
    });

    test('the words about Apple Intelligence promise nothing that macOS '
        'does not do, in any language', () {
      addTearDown(() {
        // As flutter_test_config.dart sets it for every test.
        Language.languagesOfMacForTesting = ['vi-VN'];
        Language.instance.reset();
      });
      for (final language in UiLanguage.values) {
        Language.languagesOfMacForTesting = [language.name];
        Language.instance.reset(language);
        final advice = VolumeStrings.appleIntelligenceAdvice;
        final after = VolumeStrings.consequence(
          VolumeEntry.appleIntelligenceId,
        );
        // Where the switch is, by the names macOS itself gives its things,
        // and one feature that goes with it.
        expect(advice, contains('Apple Intelligence'));
        expect(advice, contains(UiStrings.ofMac.systemSettings));
        expect(advice, contains(UiStrings.ofMac.appleIntelligenceAndSiri));
        expect(advice, contains(UiStrings.ofMac.writingTools));
        expect(advice, contains('Image Playground'));
        expect(after, contains('macOS'), reason: language.name);
        // No sentence says that this app frees, clears or deletes them.
        for (final text in [advice, after]) {
          expect(text, isNot(contains('brainrot')), reason: language.name);
        }
      }
      // Said plainly where it can be read: the number may stay.
      Language.instance.reset(UiLanguage.en);
      expect(
        VolumeStrings.consequence(VolumeEntry.appleIntelligenceId),
        allOf(
          contains('when it needs the space'),
          contains('may stay the same for a while'),
          isNot(contains('at once')),
          isNot(contains('immediately')),
        ),
      );
      expect(
        VolumeStrings.groupMeaning(VolumeGroup.advice),
        allOf(contains('never deletes'), contains("doesn't count")),
      );
    });

    test(
      'inside a sentence a name has no capital, unless it is a real name',
      () {
        expect(
          VolumeStrings.clearButtonLabel('go-build'),
          startsWith('Dọn bộ '),
        );
        expect(
          VolumeStrings.openInFinderLabel('android-avd'),
          'Mở máy ảo Android trong Finder',
        );
        for (final entry in volumeCatalog) {
          final name = VolumeStrings.nameInSentence(entry.id);
          expect(
            name == name.substring(0, 1).toLowerCase() + name.substring(1),
            !entry.isDocker,
            reason: name,
          );
          // Only the first letter: "Go", "Claude" and "Codex" stay.
          expect(name.substring(1), VolumeStrings.name(entry.id).substring(1));
          expect(
            VolumeStrings.dialogTitle(entry.id, isAsking: true),
            matches(RegExp(entry.isDocker ? r'\?$' : r'^Dọn [^A-ZĐ].*\?$')),
          );
        }
      },
    );

    test('a pattern comes with its suffix', () {
      for (final entry in volumeCatalog) {
        expect(
          entry.patternParent == null,
          entry.patternSuffix == null,
          reason: entry.id,
        );
      }
    });

    test('the browsers of Puppeteer, Camoufox and Camoucat are clearable, '
        'and their words name the command that brings them back', () {
      for (final (id, command) in [
        ('puppeteer', 'npx puppeteer browsers install'),
        // Two packages keep their browser in this one folder: the one for
        // Python and camoufox-js of npm. Each has a command of its own.
        ('camoufox', 'python3 -m camoufox fetch'),
        ('camoufox', 'npx camoufox-js fetch'),
        // Camoufox under its new name, for Python and for npm.
        ('camoucat', 'python3 -m camoucat fetch'),
        ('camoucat', 'npx camoucat fetch'),
      ]) {
        expect(entryOf(id)!.group, VolumeGroup.clearNow);
        expect(VolumeStrings.consequence(id), contains(command));
      }
      addTearDown(() {
        // As flutter_test_config.dart sets it for every test.
        Language.languagesOfMacForTesting = ['vi-VN'];
        Language.instance.reset();
      });
      for (final language in UiLanguage.values) {
        Language.languagesOfMacForTesting = [language.name];
        Language.instance.reset(language);
        // The old folder keeps the commands of the packages that only know
        // it. The new packages go on using it while it is the only one, so
        // their commands stand there as well.
        expect(
          VolumeStrings.consequence('camoufox'),
          allOf(
            contains('python3 -m camoufox fetch'),
            contains('Python'),
            contains('npx camoufox-js fetch'),
            contains('npm'),
            contains('python3 -m camoucat fetch'),
            contains('npx camoucat fetch'),
          ),
          reason: language.name,
        );
        // The new folder is only ever filled by the new packages.
        expect(
          VolumeStrings.consequence('camoucat'),
          allOf(
            contains('python3 -m camoucat fetch'),
            contains('Python'),
            contains('npx camoucat fetch'),
            contains('npm'),
            isNot(contains('camoufox')),
          ),
          reason: language.name,
        );
        // Two rows that nobody can take for each other.
        expect(VolumeStrings.name('camoufox'), contains('Camoufox'));
        expect(VolumeStrings.name('camoucat'), contains('Camoucat'));
        expect(
          VolumeStrings.name('camoucat'),
          isNot(VolumeStrings.name('camoufox')),
        );
        expect(VolumeStrings.nameInSentence('camoucat'), contains('Camoucat'));
        // What the dialog says will go names one folder, its own: the whole
        // old folder, and of the new one only where the builds lie.
        for (final (id, place, other) in [
          ('camoufox', '~/Library/Caches/camoufox', 'camoucat'),
          ('camoucat', '~/Library/Caches/camoucat/browsers', 'camoufox'),
        ]) {
          final entry = entryOf(id)!;
          expect(VolumeStrings.place(entry), place);
          expect(
            VolumeStrings.confirmBody(entry, 670000000),
            allOf(contains(place), isNot(contains('~/Library/Caches/$other'))),
            reason: '${language.name}, $id',
          );
        }
      }
      // The cache of Chrome is not where Chrome keeps what matters.
      expect(entryOf('chrome')!.paths, ['Library/Caches/Google/Chrome']);
    });

    test('what may lie in a cache folder and is no cache is a plain path '
        'below one plain folder, and the refusal says what it is', () {
      for (final entry in volumeCatalog) {
        if (entry.dataInside.isEmpty) continue;
        // Only where the entry is one fixed folder that is cleared as a
        // whole: the clearing looks for these paths below that folder.
        expect(entry.isClearable, isTrue, reason: entry.id);
        expect(entry.paths, hasLength(1), reason: entry.id);
        expect(entry.patternParent, isNull, reason: entry.id);
        expect(entry.perChild, isFalse, reason: entry.id);
        expect(entry.nested, isNull, reason: entry.id);
        expect(entry.versions, isNull, reason: entry.id);
        expect(entry.projects, isNull, reason: entry.id);
        for (final inside in entry.dataInside) {
          final segments = inside.split('/');
          expect(inside.startsWith('/'), isFalse, reason: inside);
          expect(
            segments.any((s) => s.isEmpty || s == '.' || s == '..'),
            isFalse,
            reason: '${entry.id}: $inside must not wander',
          );
        }
      }
      expect(
        {
          for (final entry in volumeCatalog)
            if (entry.dataInside.isNotEmpty) entry.id: entry.dataInside,
        },
        {
          // The sessions that the paid mode of Camoucat keeps in the folder
          // it uses, which is the old one while there is no new one.
          'camoufox': ['pro/profiles'],
        },
      );
      addTearDown(() {
        // As flutter_test_config.dart sets it for every test.
        Language.languagesOfMacForTesting = ['vi-VN'];
        Language.instance.reset();
      });
      for (final language in UiLanguage.values) {
        Language.languagesOfMacForTesting = [language.name];
        Language.instance.reset(language);
        final words = VolumeStrings.holdsData('camoufox');
        expect(
          words,
          allOf(contains('Camoucat Pro'), contains('pro/profiles')),
          reason: language.name,
        );
        expect(words, isNot(VolumeStrings.unsafePath), reason: language.name);
        // An entry without words of its own says the general thing.
        expect(VolumeStrings.holdsData('go-build'), VolumeStrings.unsafePath);
      }
      Language.instance.reset(UiLanguage.en);
      expect(
        VolumeStrings.holdsData('camoufox'),
        'This folder may also hold browser sessions that Camoucat Pro has '
        "saved (in pro/profiles), which can't be downloaded again, so nothing "
        'was cleared.',
      );
    });

    test('playwright is clearable, and its words stay honest about the '
        'install step and about what stays', () {
      final entry = entryOf('playwright')!;
      expect(entry.group, VolumeGroup.clearNow);
      expect(
        VolumeStrings.consequence('playwright'),
        contains('npx playwright install'),
        reason: 'reinstalling is not always automatic, and the text says so',
      );
      addTearDown(() {
        // As flutter_test_config.dart sets it for every test.
        Language.languagesOfMacForTesting = ['vi-VN'];
        Language.instance.reset();
      });
      for (final language in UiLanguage.values) {
        Language.languagesOfMacForTesting = [language.name];
        Language.instance.reset(language);
        // The folder holds more than downloads, and the words say that the
        // rest stays, with the one thing its owner would miss most.
        expect(
          VolumeStrings.consequence('playwright'),
          allOf(contains('npx playwright install'), contains('Playwright MCP')),
          reason: language.name,
        );
        expect(VolumeStrings.place(entry), '~/Library/Caches/ms-playwright');
      }
      Language.instance.reset(UiLanguage.en);
      expect(
        VolumeStrings.consequence('playwright'),
        'Safe to delete, but before the next test run you have to download '
        'the browsers again with “npx playwright install”. Only the browsers '
        'and tools that Playwright downloaded are deleted; everything else in '
        'this folder stays, such as the browser profiles of Playwright MCP, '
        'which hold your logins.',
      );
    });

    test('the downloads of Playwright are known by the names Playwright '
        'gives them, each kind for itself, and nothing else is one', () {
      final downloads = entryOf('playwright')!.downloads!;
      expect(downloads.parent, 'Library/Caches/ms-playwright');
      expect(downloads.marker, 'INSTALLATION_COMPLETE');
      // Every name its list of browsers has had from version 1.0 to 1.66,
      // as the folder begins: with dashes written as underscores.
      expect(downloads.kinds.toSet(), {
        'android',
        'chromium',
        'chromium_headless_shell',
        'chromium_tip_of_tree',
        'chromium_tip_of_tree_headless_shell',
        'chromium_with_symbols',
        'ffmpeg',
        'firefox',
        'firefox_asan',
        'firefox_beta',
        'firefox_stable',
        'webkit',
        'webkit_technology_preview',
        'winldd',
      });
      expect(downloads.kinds.toSet(), hasLength(downloads.kinds.length));
      for (final kind in downloads.kinds) {
        // Letters and underscores only: a kind is a name, never a pattern,
        // and no dash, which ends the kind in the name of a folder.
        expect(RegExp(r'^[a-z]+(_[a-z]+)*$').hasMatch(kind), isTrue);
        expect(downloads.has('$kind-1260'), isTrue, reason: kind);
      }
      for (final name in [
        // As version 1.66 calls them, and versions before it.
        'chromium-1260',
        'chromium_headless_shell-1260',
        'firefox-1589',
        'webkit-2413',
        'ffmpeg-1013',
        'android-1001',
        'winldd-1007',
        'chromium_tip_of_tree-1427',
        'chromium_tip_of_tree_headless_shell-1427',
        'firefox_beta-1512',
        'firefox_asan-1429',
        'chromium_with_symbols-939194',
        // The numbers of the first years were those of the browser's source.
        'chromium-844399',
        'firefox-1225',
        'webkit-1423',
        // A build that is kept for one older macOS.
        'webkit_mac14_special-2251',
        'webkit_mac14_arm64_special-2251',
        'webkit_mac13_arm64_special-2140',
        'webkit_mac12_special-2009',
        'webkit_mac11_arm64_special-1816',
        'webkit_mac10.15_special-1616',
        'webkit_mac10.14_special-1446',
        'ffmpeg_mac12_arm64_special-1010',
      ]) {
        expect(downloads.has(name), isTrue, reason: name);
      }
      for (final name in [
        // The profiles of Playwright MCP, by every name it has given them.
        'mcp-chrome-profile',
        'mcp-chromium-profile',
        'mcp-firefox-profile',
        'mcp-msedge-profile',
        'mcp-chrome',
        'mcp-chrome-1a2b3c4',
        // Seven letters and digits of a checksum can be digits only.
        'mcp-chrome-1234567',
        'mcp-chromium-1234567',
        'mcp-firefox-1589',
        // Where playwright-cli keeps its profiles, and Playwright's own.
        'daemon',
        'b',
        '.links',
        '.settings',
        '__dirlock',
        // A kind without its number, or with something else in its place.
        'chromium',
        'chromium-',
        'chromium-profile',
        'chromium-1260-backup',
        'chromium-1260 copy',
        'chromium-12a4',
        'chromium-1260.zip',
        'chromium--1260',
        'chromium-+1260',
        'chromium-1260\n',
        '-1260',
        '1260',
        '',
        // Not a kind: another case, a part of one, more than one.
        'Chromium-1260',
        'CHROMIUM-1260',
        'chrom-1260',
        'chromium_-1260',
        'chromium_shell-1260',
        'my-chromium-1260',
        'xchromium-1260',
        'chrome-1260',
        'msedge-1260',
        'playwright-1260',
        // The mark of an older macOS in a form Playwright does not write.
        'webkit_mac14_special',
        'webkit_special-2251',
        'webkit_mac_special-2251',
        'webkit_mac14-2251',
        'webkit_linux_special-2251',
        'webkit_ubuntu20.04_x64_special-2092',
        'webkit_mac14_x64_special-2251',
        '_mac14_special-2251',
        'mcp_mac14_special-2251',
        // As version 1.10 alone wrote it, with dashes: not known, so it stays.
        'webkit-mac10.14-special-1443',
        // Anything else.
        'notes-2026',
        'profile-1',
        'Default',
        '..',
        '.',
      ]) {
        expect(downloads.has(name), isFalse, reason: '"$name"');
      }
    });

    test('the build cache of Go is known by the names that go clean -cache '
        'removes, two hexadecimal digits in small letters, and nothing else '
        'is one', () {
      final folders = entryOf('go-build')!.downloads!;
      expect(folders.parent, 'Library/Caches/go-build');
      expect(folders.twoHexDigits, isTrue);
      // Go has no file that says a folder of its cache is complete.
      expect(folders.marker, isNull);
      expect(folders.kinds, isEmpty);
      // All 256, as Go makes them: fmt.Sprintf("%02x", i).
      for (var number = 0; number < 256; number++) {
        final name = number.toRadixString(16).padLeft(2, '0');
        expect(folders.has(name), isTrue, reason: name);
      }
      for (final name in [
        // What Go itself keeps beside them, up to version 1.28.
        'fuzz',
        'README',
        'trim.txt',
        'testexpire.txt',
        'log.txt',
        'size.txt',
        'cache.log',
        'cache.1.log',
        'cache.2.log',
        // One digit, three digits, four.
        '0',
        'a',
        'f',
        '000',
        'abc',
        '0a1',
        '00ff',
        // Not hexadecimal, or not in small letters.
        '0g',
        'g0',
        'zz',
        'AB',
        'aB',
        'Ab',
        '0A',
        'FF',
        '0x',
        'x0',
        '-1',
        '+1',
        '1.',
        '.1',
        '..',
        '.',
        '',
        // With something before, behind or between.
        ' ab',
        'ab ',
        'a b',
        'ab\n',
        '\nab',
        'ab/',
        'ab/cd',
        'ab.bak',
        'ab-1',
        'ab~',
        // Digits and letters of other scripts that look the same.
        '\uFF10\uFF11',
        '\u0660\u0661',
        '\uFF41\uFF42',
        '\u0430\u0431',
        // A download of Playwright.
        'chromium-1260',
      ]) {
        expect(folders.has(name), isFalse, reason: '"$name"');
      }
      // And the rule of Go's cache is not that of Playwright's downloads.
      final downloads = entryOf('playwright')!.downloads!;
      expect(downloads.twoHexDigits, isFalse);
      for (final name in ['00', 'ab', 'ff']) {
        expect(downloads.has(name), isFalse, reason: name);
      }
    });

    test('only Playwright and the build cache of Go are folders in a folder '
        'that holds more, and such an entry names no folder to empty as a '
        'whole', () {
      for (final entry in volumeCatalog) {
        final downloads = entry.downloads;
        expect(
          downloads != null,
          const {'playwright', 'go-build'}.contains(entry.id),
          reason: entry.id,
        );
        if (downloads == null) continue;
        expect(entry.isClearable, isTrue);
        // Never the parent itself, in any way an entry can name a folder.
        expect(entry.paths, isEmpty);
        expect(entry.patternParent, isNull);
        expect(entry.perChild, isFalse);
        expect(entry.nested, isNull);
        expect(entry.versions, isNull);
        expect(entry.outside, isNull);
        expect(entry.projects, isNull);
        expect(entry.dataInside, isEmpty);
        // By a list of kinds or by two hexadecimal digits, never by both.
        expect(downloads.twoHexDigits, entry.id == 'go-build');
        expect(downloads.kinds.isEmpty, downloads.twoHexDigits);
        expect(downloads.marker == null, downloads.twoHexDigits);
        expect(downloads.marker ?? '', isNot(contains('/')));
      }
    });
  });

  group('df', () {
    test('reads total and free of the data volume', () {
      const output = '''
Filesystem    1024-blocks      Used Available Capacity iused ifree %iused  Mounted on
/dev/disk3s5    482797904 448000000  20000000    96%  600000 4294367295    0%   /System/Volumes/Data
''';
      final disk = parseDfOutput(output)!;
      expect(disk.total, 482797904 * 1024);
      expect(disk.free, 20000000 * 1024);
    });

    test('nonsense is null, not a guess', () {
      expect(parseDfOutput(''), isNull);
      expect(parseDfOutput('Filesystem\n/dev/disk3s5 what no'), isNull);
    });
  });

  group('lsof', () {
    const output = '''
p123
cgradle daemon
n/Users/x/.gradle/caches/a.jar
n/Users/x/.gradle/caches/b.jar
p456
cnode
ncwd-irrelevant
n/Users/x/.npm/_npx/abc/node_modules/.bin/thing
p789
c
n/Users/x/.gradle/caches
''';

    test('knows which programs hold what', () {
      final open = parseLsofOutput(output)!;
      expect(open, hasLength(5));
      expect(namesOf(pidsUsing(open, '/Users/x/.gradle/caches'), open), [
        'gradle daemon',
        'pid 789',
      ]);
      expect(namesOf(pidsUsing(open, '/Users/x/.npm/_npx/abc'), open), [
        'node',
      ]);
      expect(namesOf(pidsUsing(open, '/Users/x/.npm/_npx/zzz'), open), isEmpty);
      // A sibling whose name merely begins the same is another folder.
      expect(namesOf(pidsUsing(open, '/Users/x/.gradle/cach'), open), isEmpty);
    });

    // As `lsof +c 0 -n -P -F pcfDin` wrote it on a Mac, for a program that
    // works in a folder called "Dự án" and holds a lock file in it open:
    // once started by macOS, which gives an app no locale, and once with
    // LC_ALL=en_US.UTF-8.
    const withoutLocale = r'''
p5858
cperl
fcwd
D0x100000e
i51851124
n/private/tmp/work/D\xe1\xbb\xb1 \xc3\xa1n
ftxt
D0x100000e
i1152921500312497904
n/usr/bin/perl
f0
D0xc6de2c1
i339
n/dev/null
f3
D0x100000e
i51851126
n/private/tmp/work/D\xe1\xbb\xb1 \xc3\xa1n/Temp/UnityLockfile
f4
n->0xd3edf1deb1
''';
    // "Dự án" with each accented letter as one character, as in the bytes
    // above.
    const project = '/private/tmp/work/D\u1EF1 \u00E1n';
    const withLocale =
        '''
p5858
cperl
fcwd
D0x100000e
i51851124
n$project
f3
D0x100000e
i51851126
n$project/Temp/UnityLockfile
''';

    test('reads a name with letters outside ASCII the same with and without '
        'a locale, and device and inode beside it', () {
      for (final output in [withoutLocale, withLocale]) {
        final open = parseLsofOutput(output)!;
        expect(open.first.path, project);
        expect(open.first.identity, (0x100000e, 51851124));
        expect(open.last.pid, 5858);
        expect(pidsUsing(open, project), {5858});
        expect(pidsUsing(open, '/private/tmp/work/D\u1EF1'), isEmpty);
        final lock = open.singleWhere(
          (file) => file.path.endsWith('UnityLockfile'),
        );
        expect(lock.path, '$project/Temp/UnityLockfile');
        expect(lock.identity, (0x100000e, 51851126));
      }
      final open = parseLsofOutput(withoutLocale)!;
      // An inode of the system volume is larger than 2^60 and still a number.
      expect(open[1].inode, 1152921500312497904);
      // What has no device and inode has no identity: a pipe, a socket.
      expect(open.last.path, '->0xd3edf1deb1');
      expect(open.last.identity, isNull);
      // And each file has its own: the one before it does not carry over.
      expect(open[2].identity, (0xc6de2c1, 339));
    });

    test('knows a file again by device and inode, whatever its name was '
        'printed as', () {
      const open = [
        // The name that came out is of no use: another notation, another
        // case, a second name of the same file somewhere else.
        OpenFile(
          pid: 41,
          command: 'Unity',
          path: r'/somewhere/else/D??/Temp/UnityLockfile',
          device: 0x100000e,
          inode: 51851126,
        ),
        OpenFile(pid: 42, command: 'Unity', path: '/', device: 7, inode: 2),
        OpenFile(pid: 43, command: 'zsh', path: '/tmp', device: 7, inode: 9),
        // The same inode on another device is another file.
        OpenFile(pid: 44, command: 'cat', path: '/x', device: 8, inode: 2),
        OpenFile(pid: 45, command: 'node', path: 'no identity at all'),
      ];
      const project = '/Users/x/Projects/game';
      expect(pidsUsing(open, project), isEmpty);
      expect(
        pidsUsing(open, project, identities: {(0x100000e, 51851126), (7, 2)}),
        {41, 42},
      );
      expect(pidsUsing(open, project, identities: {(8, 9)}), isEmpty);
    });

    test('takes the notation of lsof out of a name, and nothing else', () {
      for (final (printed, name) in [
        (r'/a/plain name', '/a/plain name'),
        (r'/a/back\\slash', r'/a/back\slash'),
        (r'/a/lit\\x41eral', r'/a/lit\x41eral'),
        (r'/a/new\nline', '/a/new\nline'),
        (r'/a/tab\there', '/a/tab\there'),
        (r'/a/b\bf\fr\r', '/a/b\bf\fr\r'),
        (r'/a/del\x7fx', '/a/del\x7Fx'),
        (r'/a/D\xe1\xbb\xb1', '/a/D\u1EF1'),
        (r'/a/Du\xcc\x9b\xcc\xa3', '/a/Du\u031B\u0323'),
        (r'/a/\xe3\x82\xb2\xe3\x83\xbc\xe3\x83\xa0', '/a/\u30B2\u30FC\u30E0'),
        (r'/a/game\xf0\x9f\x8e\xae', '/a/game\u{1F3AE}'),
        (r'/a/\xE1\xBB\xB1', '/a/\u1EF1'),
        // Printed as it is, with a locale: nothing to take out.
        ('/a/Dự án/ゲーム🎮', '/a/Dự án/ゲーム🎮'),
        // Other control characters stay as lsof wrote them: ^K may be one,
        // or a caret and a K.
        (r'/a/vt^Kx', '/a/vt^Kx'),
      ]) {
        expect(decodeLsofName(printed), name, reason: printed);
      }
      // The path is written the same way before it is compared.
      expect(lsofSpelling('/a/vt\x0Bx/esc\x1Bx'), '/a/vt^Kx/esc^[x');
      expect(lsofSpelling('/a/new\nline\ttab'), '/a/new\nline\ttab');
      expect(lsofSpelling('/a/Dự án'), '/a/Dự án');
      final open = parseLsofOutput('p7\ncvim\nfcwd\nD0x1\ni2\nn/a/vt^Kx\n')!;
      expect(pidsUsing(open, '/a/vt\x0Bx'), {7});
    });

    test('a line that is not what lsof writes makes the whole table '
        'unreadable, so that nothing is concluded from it', () {
      for (final (why, output) in [
        ('a field nobody asked for', 'p1\ncx\nf3\nt REG\nn/a\n'),
        ('a process without a number', 'pabc\ncx\nn/a\n'),
        ('a process without anything', 'p\ncx\nn/a\n'),
        ('a device that is no hex number', 'p1\ncx\nf3\nD16777230\nn/a\n'),
        ('a device that is no number', 'p1\ncx\nf3\nD0xzz\nn/a\n'),
        ('an inode that is no number', 'p1\ncx\nf3\ni12x\nn/a\n'),
        ('an inode with a sign', 'p1\ncx\nf3\ni-12\nn/a\n'),
        ('a file before any process', 'n/a\n'),
        ('a notation lsof does not have', 'p1\ncx\nn/a\\q\n'),
        ('half a byte', 'p1\ncx\nn/a\\xe\n'),
        ('a byte that is no hex', 'p1\ncx\nn/a\\xzz\n'),
        ('a backslash at the end', 'p1\ncx\nn/a\\\n'),
        ('a line that continues a name', 'p1\ncx\nn/a\nb\n'),
      ]) {
        expect(parseLsofOutput(output), isNull, reason: why);
      }
      // Nothing at all is not a line that went wrong; the service takes an
      // empty table as a failure of its own.
      expect(parseLsofOutput(''), isEmpty);
      expect(parseLsofOutput('p1\ncx\n\n'), isEmpty);
      // An inode as large as 64 bits can say is the number stat gives too.
      expect(
        parseLsofOutput(
          'p1\ncx\nf3\nD0xffffffff\ni18446744073709551615\nn/a',
        )!.single.identity,
        (0xFFFFFFFF, -1),
      );
    });

    test('a program without a name is called by its number', () {
      expect(
        VolumeStrings.inUse(['node', 'pid 789']),
        contains('node, tiến trình 789 đang'),
      );
      expect(VolumeStrings.inUse(['pid x']), contains('pid x đang'));
    });
  });

  group('what macOS itself runs', () {
    test('is told by where its executable lies', () {
      for (final executable in [
        '/System/Library/CoreServices/NotificationCenter.app/Contents/MacOS'
            '/NotificationCenter',
        '/System/Library/Frameworks/CoreServices.framework/Frameworks'
            '/Metadata.framework/Support/mds',
        '/usr/libexec/lsd',
      ]) {
        expect(isServiceOfMacOS(executable), isTrue, reason: executable);
      }
      for (final executable in [
        null,
        'NotificationCenter',
        '/Applications/NotificationCenter.app/Contents/MacOS'
            '/NotificationCenter',
        '/Users/x/System/Library/tool',
        '/System/Applications/TextEdit.app/Contents/MacOS/TextEdit',
        '/System/Library/Frameworks/Ruby.framework/Versions/2.6/usr/bin/ruby',
        '/bin/zsh',
        '/usr/bin/tail',
        '/usr/libexecutable',
      ]) {
        expect(isServiceOfMacOS(executable), isFalse, reason: '$executable');
      }
    });
  });

  group('programs started from a folder', () {
    const npx = '/Users/x/.npm/_npx';
    const open = [
      OpenFile(pid: 42, command: 'node', path: '/Users/x/project'),
      OpenFile(pid: 43, command: 'python3.12', path: '/'),
    ];

    test('are found by their command line, however little they keep open', () {
      final processes = parsePsOutput('''
    1 /sbin/launchd
   42 node $npx/abc/node_modules/.bin/server --token=secret
   43 $npx/def/bin/python -m thing
   44 $npx/def
''')!;
      expect(processes, hasLength(4));
      expect(namesOf(pidsStartedFrom(processes, '$npx/abc'), open), ['node']);
      // One without a name keeps its number; its command line stays unsaid.
      expect(namesOf(pidsStartedFrom(processes, '$npx/def'), open), [
        'python3.12',
        'pid 44',
      ]);
    });

    test('are found by the PATH that npx gave them', () {
      final processes = parsePsOutput(
        '  42 my-server PWD=/ PATH=$npx/abc/node_modules/.bin:/usr/bin HOME=/',
      )!;
      expect(namesOf(pidsStartedFrom(processes, '$npx/abc'), open), ['node']);
    });

    test('are not those of a folder whose name only begins the same', () {
      final processes = parsePsOutput(
        '42 node $npx/abcdef/x.js\n43 du $npx-old',
      )!;
      expect(namesOf(pidsStartedFrom(processes, '$npx/abc'), open), isEmpty);
      expect(namesOf(pidsStartedFrom(processes, npx), open), ['node']);
    });

    test('are found when the path has letters outside ASCII, a tab or '
        'another control character, as ps writes those', () {
      // As `ps -axww -o pid=,command=` wrote them with LC_ALL=en_US.UTF-8:
      // letters as they are, tab and newline as three octal digits, other
      // control characters with a caret, a backslash as it is.
      final processes = parsePsOutput(r'''
   51 Unity -batchmode -projectPath /Users/x/Dự án/ゲーム🎮 -quit
   52 Unity -projectPath /Users/x/tab\011here/new\012line
   53 Unity -projectPath /Users/x/vt^Kx/del^?x
   54 Unity -projectPath /Users/x/back\slash
   55 Unity -projectPath /Users/x/lit\012eral
   56
''')!;
      expect(processes, hasLength(6));
      expect(processes.last.line, isEmpty);
      Set<int> at(String path) => pidsStartedFrom(processes, path);
      expect(at('/Users/x/Dự án/ゲーム🎮'), {51});
      expect(at('/Users/x/Dự án'), {51});
      // A command line does not say where a name ends: a folder called as
      // this one up to its first space counts too, which can only refuse
      // more. One whose name merely begins the same does not.
      expect(at('/Users/x/Dự'), {51});
      expect(at('/Users/x/D'), isEmpty);
      expect(at('/Users/x/Dự á'), isEmpty);
      expect(at('/USERS/x/Dự án'), {51}, reason: 'in any case of its letters');
      expect(at('/Users/x/tab\there/new\nline'), {52});
      expect(at('/Users/x/vt\x0Bx/del\x7Fx'), {53});
      expect(at(r'/Users/x/back\slash'), {54});
      // Three digits after a backslash may be just that: both are looked for.
      expect(at(r'/Users/x/lit\012eral'), {55});
      expect(at('/Users/x/lit\neral'), {55});
      expect(processes[1].unescaped, contains('tab\there/new\nline'));
      expect(processes[0].unescaped, isNull);
    });

    test(
      'a line that is not what ps writes makes the whole list unreadable',
      () {
        for (final output in [
          '  41 /sbin/launchd\nnot a process\n',
          'PID COMMAND\n  41 /sbin/launchd\n',
          '  4x1 /sbin/launchd\n',
        ]) {
          expect(parsePsOutput(output), isNull, reason: output);
        }
        expect(parsePsOutput(''), isEmpty);
        expect(parsePsOutput('\n  41 /sbin/launchd\n\n'), hasLength(1));
      },
    );

    // U+2028 and U+2029. `ps -axww -o pid=,command=` wrote each of them as it
    // is, with LC_ALL=en_US.UTF-8 on macOS 15.3.1, and with -E in a value of
    // the environment too. To a dot in a regular expression both end a line.
    const separators = [
      ('a line separator', '\u2028'),
      ('a paragraph separator', '\u2029'),
    ];

    test('a line separator or a paragraph separator on a command line does '
        'not make the list unreadable', () {
      for (final (name, mark) in separators) {
        for (final command in [
          'editor --title one${mark}two',
          // The last character of the line.
          'node $npx/abc/server.js --note$mark',
          // Right before a path and right after it.
          'tool note$mark$npx/def${mark}more',
          // In the environment, before the PATH that names the package.
          'my-server PWD=/ NOTE=a${mark}b PATH=$npx/ghi/node_modules/.bin',
          // In the name of the folder itself.
          'Unity -projectPath /Users/x/one${mark}two/game -quit',
          // What follows it is no line of its own, whatever it looks like.
          'editor one$mark   62 $npx/jkl/tool.js',
        ]) {
          final processes = parsePsOutput(
            '    1 /sbin/launchd\n   61 $command\n',
          );
          final why = '$name in "${command.replaceAll(mark, '<here>')}"';
          expect(processes, hasLength(2), reason: why);
          expect(processes!.last.pid, 61, reason: why);
          // The whole command line, with what stands after the character.
          expect(processes.last.line, command, reason: why);
        }

        final processes = parsePsOutput(
          '    1 /sbin/launchd\n'
          '   61 node $npx/abc/server.js --note$mark\n'
          '   62 tool note$mark$npx/def${mark}more\n'
          '   63 my-server NOTE=a${mark}b PATH=$npx/ghi/node_modules/.bin\n'
          '   64 Unity -projectPath /Users/x/one${mark}two/game -quit\n'
          // A command line that begins with it, and one that is nothing else.
          '   65 ${mark}renamed $npx/jkl/tool.js\n'
          '   66 $mark\n',
        )!;
        expect(
          [for (final process in processes) process.pid],
          [1, 61, 62, 63, 64, 65, 66],
          reason: name,
        );
        Set<int> at(String path) => pidsStartedFrom(processes, path);
        expect(at('$npx/abc'), {61}, reason: name);
        expect(at('$npx/def'), {62}, reason: name);
        expect(at('$npx/ghi'), {63}, reason: name);
        expect(at('$npx/jkl'), {65}, reason: name);
        expect(at(npx), {61, 62, 63, 65}, reason: name);
        expect(at('/Users/x/one${mark}two/game'), {64}, reason: name);
        expect(at('/Users/x/one${mark}two'), {64}, reason: name);
        // Like a space, it may be where a name ends: a folder called as this
        // one up to the character counts too, which can only refuse more. One
        // whose name merely begins the same does not.
        expect(at('/Users/x/one'), {64}, reason: name);
        expect(at('/Users/x/on'), isEmpty, reason: name);
        expect(at('$npx/de'), isEmpty, reason: name);
      }
    });

    test('and a list that is not what ps writes stays unreadable with such a '
        'character in it', () {
      for (final (name, mark) in separators) {
        final readable = '   61 editor --title one${mark}two';
        expect(parsePsOutput('$readable\n'), hasLength(1), reason: name);
        for (final (why, output) in [
          ('a line after it that is no process', '$readable\nwhat is this\n'),
          ('a line before it that is no process', 'PID COMMAND\n$readable\n'),
          ('a number that is none', '  6x1 editor --title one${mark}two\n'),
          ('no number at the beginning', 'editor${mark}61 /sbin/launchd\n'),
          ('the character and then no number', '${mark}editor 61\n'),
        ]) {
          expect(parsePsOutput(output), isNull, reason: '$name: $why');
        }
      }
    });
  });

  group('a measurement', () {
    VolumeMeasurement sample() => VolumeMeasurement(
      at: DateTime(2026, 12, 23, 15, 5),
      diskTotal: 1000 * 1000 * 1000 * 1000,
      diskFree: 180 * 1000 * 1000 * 1000,
      bytes: {
        'go-build': 21400000000,
        'gradle': 9800000000,
        'pnpm': 20000000, // below the threshold
        'claude-vm': 6200000000,
      },
      unreadable: {'photo-analysis'},
      docker: const DockerUsage(
        unusedImages: 7600000000,
        danglingImages: 900000000,
        buildCache: 400000000,
        unusedVolumes: 2200000000,
        volumeCount: 9,
      ),
    );

    test('survives its file', () {
      final json = jsonDecode(jsonEncode(sample().toJson()));
      final read = VolumeMeasurement.fromJson(json as Map<String, dynamic>);
      expect(read.at, sample().at);
      expect(read.diskTotal, sample().diskTotal);
      expect(read.diskFree, sample().diskFree);
      expect(read.bytes, sample().bytes);
      expect(read.unreadable, sample().unreadable);
      expect(read.docker!.toJson(), sample().docker!.toJson());
    });

    test('a file from before folders could be unreadable is still read', () {
      final json = sample().toJson()..remove('unreadable');
      final read = VolumeMeasurement.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
      );
      expect(read.unreadable, isEmpty);
      expect(read.bytes, sample().bytes);
      // And one that has nothing unreadable does not mention it.
      expect(
        (sample()..unreadable.clear()).toJson().containsKey('unreadable'),
        isFalse,
      );
    });

    test('an id of another version is dropped, not kept around', () {
      final json = sample().toJson();
      (json['entries'] as Map<String, dynamic>)['of-the-future'] = 12345;
      json['unreadable'] = ['of-the-future', 'photo-analysis', 7];
      json['unanswered'] = ['of-the-future', 'go-mod', 7];
      final read = VolumeMeasurement.fromJson(json);
      expect(read.bytes.containsKey('of-the-future'), isFalse);
      expect(read.unreadable, {'photo-analysis'});
      expect(read.unanswered, {'go-mod'});
    });

    // macOS was still asking about a folder when the measuring was stored:
    // the entry has no size and no refusal, and is not a folder that is
    // missing. Only this note tells it from one.
    test('what it has no answer for survives its file', () {
      final measurement = sample()
        ..unreadable.clear()
        ..unanswered.add('photo-analysis');
      final json = jsonDecode(jsonEncode(measurement.toJson()));
      expect((json as Map<String, dynamic>)['unanswered'], ['photo-analysis']);
      final read = VolumeMeasurement.fromJson(json);
      expect(read.unanswered, {'photo-analysis'});
      expect(read.unreadable, isEmpty);
      expect(read.bytes, sample().bytes);
      // No answer is no row and nothing to clear: the tab says what it is
      // waiting for from what it sees itself, not from the file.
      expect(
        [for (final entry in read.shown(VolumeGroup.clearNow)) entry.id],
        ['go-build', 'gradle'],
      );
      expect(read.clearableBytes, sample().clearableBytes);
    });

    test('a file from before that was noted is still read, and a file '
        'without any is what the version before wrote', () {
      final json = sample().toJson();
      expect(json.containsKey('unanswered'), isFalse);
      expect(json.keys, [
        'at',
        'diskTotal',
        'diskFree',
        'entries',
        'unreadable',
        'docker',
      ]);
      final read = VolumeMeasurement.fromJson(
        jsonDecode(jsonEncode(json)) as Map<String, dynamic>,
      );
      expect(read.unanswered, isEmpty);
      expect(read.bytes, sample().bytes);
      expect(read.unreadable, sample().unreadable);
    });

    test('clearable counts only what the buttons could free', () {
      // claude-vm needs a look first, pnpm is too small to show.
      expect(sample().clearableBytes, 21400000000 + 9800000000);
    });

    test('rows come largest first and small things stay away', () {
      final shown = (sample()..unreadable.clear()).shown(VolumeGroup.clearNow);
      expect([for (final entry in shown) entry.id], ['go-build', 'gradle']);
      final review = sample().shown(VolumeGroup.reviewFirst);
      expect([for (final entry in review) entry.id], ['docker', 'claude-vm']);
    });

    test('what could not be read has a row without a size, before the '
        'others', () {
      final measurement = sample();
      final shown = measurement.shown(VolumeGroup.clearNow);
      expect(
        [for (final entry in shown) entry.id],
        ['photo-analysis', 'go-build', 'gradle'],
        reason: 'nobody knows its size, so it may be the largest',
      );
      expect(measurement.sizeOf(shown.first), 0);
      expect(measurement.isUnreadable(shown.first), isTrue);
      expect(
        measurement.clearableBytes,
        21400000000 + 9800000000,
        reason: 'nothing is promised for it',
      );
      expect(
        VolumeStrings.rowLabel('photo-analysis', 0, isUnreadable: true),
        'Bản sao dở dang của phân tích ảnh macOS, macOS không cho đọc',
      );
      // Once it could be read it is a row like any other, by its size.
      measurement
        ..unreadable.clear()
        ..bytes['photo-analysis'] = 12000000000;
      expect(
        [for (final entry in measurement.shown(VolumeGroup.clearNow)) entry.id],
        ['go-build', 'photo-analysis', 'gradle'],
      );
      expect(
        measurement.clearableBytes,
        21400000000 + 12000000000 + 9800000000,
      );
    });

    test('the row of Docker counts what the tab can clear, never volumes', () {
      final measurement = sample();
      final docker = entryOf(VolumeEntry.dockerId)!;
      expect(measurement.sizeOf(docker), 7600000000 + 400000000);

      List<String> review(DockerUsage usage) {
        measurement.docker = usage;
        return [
          for (final entry in measurement.shown(VolumeGroup.reviewFirst))
            entry.id,
        ];
      }

      // Only volumes: worth a row in the place they give it, without a size.
      expect(
        review(
          const DockerUsage(
            unusedImages: 0,
            buildCache: 0,
            unusedVolumes: 9000000000,
            volumeCount: 4,
          ),
        ),
        ['docker', 'claude-vm'],
      );
      expect(measurement.sizeOf(docker), 0);
      expect(VolumeStrings.rowLabel(docker.id, 0), 'Docker');

      expect(
        review(
          const DockerUsage(
            unusedImages: 20000000,
            buildCache: 0,
            unusedVolumes: 20000000,
            volumeCount: 1,
          ),
        ),
        ['claude-vm'],
        reason: 'neither is worth a look',
      );
    });

    test('what only macOS can remove is shown from a gigabyte on, apart from '
        'the groups, and never counted as clearable', () {
      const id = VolumeEntry.appleIntelligenceId;
      final measurement = sample()..unreadable.clear();
      final clearable = measurement.clearableBytes;
      List<String> advice() => [
        for (final entry in measurement.shown(VolumeGroup.advice)) entry.id,
      ];
      expect(advice(), isEmpty);
      measurement.bytes[id] = adviceThreshold - 1;
      expect(advice(), isEmpty, reason: 'not worth turning a feature off');
      measurement.bytes[id] = 9700000000;
      expect(advice(), [id]);
      expect(measurement.clearableBytes, clearable);
      for (final group in [VolumeGroup.clearNow, VolumeGroup.reviewFirst]) {
        expect([
          for (final entry in measurement.shown(group)) entry.id,
        ], isNot(contains(id)));
      }
      // The folders of /private/tmp are looked at first, like a virtual
      // machine, and count as little.
      measurement.bytes['tmp'] = 4000000000;
      expect(
        [
          for (final entry in measurement.shown(VolumeGroup.reviewFirst))
            entry.id,
        ],
        ['docker', 'claude-vm', 'tmp'],
      );
      expect(measurement.clearableBytes, clearable);
      // The old versions of Claude Code and the browsers do count.
      measurement.bytes['claude-code'] = 680000000;
      measurement.bytes['chrome'] = 970000000;
      expect(measurement.clearableBytes, clearable + 680000000 + 970000000);
    });

    test('what only macOS can remove is shown without a size where macOS '
        'does not let the app measure it', () {
      const id = VolumeEntry.appleIntelligenceId;
      final entry = entryOf(id)!;
      final measurement = sample()..unreadable.clear();
      final clearable = measurement.clearableBytes;
      // A refusal is kept as what it is, never as a number.
      measurement.unreadable.add(id);
      expect(measurement.bytes.containsKey(id), isFalse);
      expect(measurement.shown(VolumeGroup.advice), [entry]);
      expect(measurement.isUnreadable(entry), isTrue);
      expect(measurement.sizeOf(entry), 0);
      expect(measurement.clearableBytes, clearable);
      for (final group in [VolumeGroup.clearNow, VolumeGroup.reviewFirst]) {
        expect(measurement.shown(group), isNot(contains(entry)));
      }
      final read = VolumeMeasurement.fromJson(
        jsonDecode(jsonEncode(measurement.toJson())) as Map<String, dynamic>,
      );
      expect(read.unreadable, {id});
      expect(read.bytes.containsKey(id), isFalse);
      expect(read.shown(VolumeGroup.advice), [entry]);

      // The words for it hold whether the models are still there or not,
      // and none of them asks for an access the app does not need.
      addTearDown(() {
        // As flutter_test_config.dart sets it for every test.
        Language.languagesOfMacForTesting = ['vi-VN'];
        Language.instance.reset();
      });
      for (final language in UiLanguage.values) {
        Language.languagesOfMacForTesting = [language.name];
        Language.instance.reset(language);
        for (final text in [
          VolumeStrings.appleIntelligenceUnmeasured,
          VolumeStrings.appleIntelligenceAdvice,
          VolumeStrings.unreadableFolder,
          VolumeStrings.groupMeaning(VolumeGroup.advice),
        ]) {
          expect(text, isNotEmpty, reason: language.name);
          for (final access in [
            'Full Disk Access',
            'Toàn quyền truy cập ổ đĩa',
            'フルディスクアクセス',
            'Доступ к диску',
            'доступ к диску',
          ]) {
            expect(text, isNot(contains(access)), reason: language.name);
          }
        }
        final unmeasured = VolumeStrings.appleIntelligenceUnmeasured;
        expect(unmeasured, contains('macOS'), reason: language.name);
        expect(unmeasured, contains('Apple Intelligence'));
      }
      Language.instance.reset(UiLanguage.en);
      expect(
        VolumeStrings.appleIntelligenceUnmeasured,
        allOf(
          contains("doesn't let brainrot look into these folders"),
          contains("can't tell how much"),
          // What holds while it is on, and what holds once it is off.
          contains('While Apple Intelligence is on'),
          contains('once it is off, macOS removes them by itself'),
        ),
      );
      expect(
        VolumeStrings.unreadableFolder,
        "brainrot couldn't read this folder, so its size is unknown.",
      );
    });

    test('advice that its owner hid is not shown and can be brought back, '
        'and nothing else is ever hidden', () {
      const id = VolumeEntry.appleIntelligenceId;
      final entry = entryOf(id)!;
      const groups = [VolumeGroup.clearNow, VolumeGroup.reviewFirst];
      // Without a size, as on nearly every Mac, and with one.
      for (final isMeasured in [false, true]) {
        final measurement = sample()..unreadable.clear();
        if (isMeasured) {
          measurement.bytes[id] = 9700000000;
        } else {
          measurement.unreadable.add(id);
        }
        final clearable = measurement.clearableBytes;
        final rows = [for (final group in groups) measurement.shown(group)];
        expect(measurement.shown(VolumeGroup.advice), [entry]);
        expect(measurement.hiddenAdvice, isEmpty);
        expect(measurement.isHidden(entry), isFalse);

        measurement.hidden.add(id);
        expect(measurement.isHidden(entry), isTrue);
        expect(measurement.shown(VolumeGroup.advice), isEmpty);
        expect(measurement.hiddenAdvice, [entry]);
        // Only what is shown changes. What was measured stays what it was.
        expect(measurement.isUnreadable(entry), !isMeasured);
        expect(measurement.sizeOf(entry), isMeasured ? 9700000000 : 0);
        expect(measurement.clearableBytes, clearable);
        expect([for (final group in groups) measurement.shown(group)], rows);

        measurement.hidden.remove(id);
        expect(measurement.shown(VolumeGroup.advice), [entry]);
        expect(measurement.hiddenAdvice, isEmpty);
      }

      // Hidden advice that there is no reason for is not offered either: no
      // models on this Mac, or too few to say a word about.
      final none = sample()..unreadable.clear();
      none.hidden.add(id);
      expect(none.shown(VolumeGroup.advice), isEmpty);
      expect(none.hiddenAdvice, isEmpty);
      none.bytes[id] = adviceThreshold - 1;
      expect(none.hiddenAdvice, isEmpty);
      none.bytes[id] = adviceThreshold;
      expect(none.hiddenAdvice, [entry]);
      expect(none.shown(VolumeGroup.advice), isEmpty);

      // A place that can be cleared, or that its owner should look at
      // first, is always shown, whatever somebody wrote into the list.
      final plain = sample();
      final all = sample();
      all.hidden.addAll([for (final entry in volumeCatalog) entry.id, 'nope']);
      for (final group in groups) {
        expect(all.shown(group), plain.shown(group));
        expect(all.shown(group), isNotEmpty);
        for (final entry in volumeCatalog) {
          if (entry.group == group) {
            expect(all.isHidden(entry), isFalse, reason: entry.id);
          }
        }
      }
      expect(all.clearableBytes, plain.clearableBytes);
    });

    test('what was hidden survives its file, a file from before has none, '
        'and a damaged value hides nothing', () {
      const id = VolumeEntry.appleIntelligenceId;
      final entry = entryOf(id)!;
      final measurement = sample();
      measurement.unreadable.add(id);
      measurement.hidden.add(id);
      final json =
          jsonDecode(jsonEncode(measurement.toJson())) as Map<String, dynamic>;
      expect(json['hidden'], [id]);
      final read = VolumeMeasurement.fromJson(json);
      expect(read.hidden, {id});
      expect(read.shown(VolumeGroup.advice), isEmpty);
      expect(read.hiddenAdvice, [entry]);
      // Nothing hidden: written as before there was such a choice.
      expect(sample().toJson().containsKey('hidden'), isFalse);

      // A file as the version before wrote it, letter for letter.
      const before =
          '{"at":1798013100000,"diskTotal":1000000000000,'
          '"diskFree":180000000000,"entries":{"go-build":21400000000},'
          '"unreadable":["apple-intelligence"]}';
      Map<String, dynamic> stored() =>
          jsonDecode(before) as Map<String, dynamic>;
      final old = VolumeMeasurement.fromJson(stored());
      expect(old.hidden, isEmpty);
      expect(old.shown(VolumeGroup.advice), [entry]);
      expect(old.hiddenAdvice, isEmpty);
      expect(old.bytes['go-build'], 21400000000);

      // Anything but a list with ids of advice: nothing is hidden, and the
      // rest of the file is read as it is.
      for (final damaged in <Object?>[
        null,
        true,
        1,
        '',
        id,
        '["$id"]',
        {id: true},
        {
          'ids': [id],
        },
        <Object?>[],
        [null],
        [1, true],
        [
          [id],
        ],
        [
          {id: true},
        ],
        ['nope'],
        // Never a place to clear or to look at first.
        ['go-build', 'claude-vm', 'docker', 'tmp', 'unity-library'],
        ['Apple-Intelligence', ' $id', '$id '],
      ]) {
        final withValue =
            jsonDecode(jsonEncode({...stored(), 'hidden': damaged}))
                as Map<String, dynamic>;
        final reason = jsonEncode(damaged);
        final read = VolumeMeasurement.fromJson(withValue);
        expect(read.hidden, isEmpty, reason: reason);
        expect(read.shown(VolumeGroup.advice), [entry], reason: reason);
        expect(read.hiddenAdvice, isEmpty, reason: reason);
        expect(read.unreadable, {id}, reason: reason);
        expect(read.bytes['go-build'], 21400000000, reason: reason);
        expect(read.at, old.at, reason: reason);
      }
      // What is right in a list counts, beside what is not.
      final mixed = VolumeMeasurement.fromJson({
        ...stored(),
        'hidden': [1, id, 'nope', id, null],
      });
      expect(mixed.hidden, {id});
      expect(mixed.hiddenAdvice, [entry]);
      expect(hiddenIn([id]), {id});
      expect(hiddenIn(null), isEmpty);
    });

    test('the words for hiding the advice say what is hidden, in every '
        'language', () {
      addTearDown(() {
        // As flutter_test_config.dart sets it for every test.
        Language.languagesOfMacForTesting = ['vi-VN'];
        Language.instance.reset();
      });
      for (final language in UiLanguage.values) {
        Language.languagesOfMacForTesting = [language.name];
        Language.instance.reset(language);
        final texts = [
          VolumeStrings.appleIntelligenceHide,
          VolumeStrings.appleIntelligenceHideLabel,
          VolumeStrings.appleIntelligenceHidden,
          VolumeStrings.appleIntelligenceShow,
          VolumeStrings.appleIntelligenceShowLabel,
        ];
        expect(texts.toSet(), hasLength(5), reason: language.name);
        for (final text in texts) {
          expect(text, isNotEmpty, reason: language.name);
        }
        // What a screen reader hears of each button, and the line that
        // stands for the hidden advice, name what it is about.
        for (final text in [texts[1], texts[2], texts[4]]) {
          expect(text, contains('Apple Intelligence'), reason: language.name);
        }
      }
      Language.instance.reset(UiLanguage.en);
      expect(VolumeStrings.appleIntelligenceHide, 'Hide this note');
      expect(
        VolumeStrings.appleIntelligenceHidden,
        'The note about Apple Intelligence is hidden.',
      );
      expect(VolumeStrings.appleIntelligenceShow, 'Show again');
    });

    test('the first number of the version of macOS, as the kernel says '
        'it', () {
      expect(macOSMajorOf('15.3.1'), 15);
      expect(macOSMajorOf('26.2'), 26);
      expect(macOSMajorOf('27.0'), 27);
      expect(macOSMajorOf('14.7.2\n'), 14);
      expect(macOSMajorOf('27'), 27);
      // Not the sentence that Dart has, which is in the language of the Mac.
      for (final other in [
        null,
        '',
        'Version 15.3.1 (Build 24D70)',
        'Phiên bản 15.3.1 (Bản dựng 24D70)',
        'x.3',
        '15.x',
        '15.',
        '.15',
        '-15.3',
      ]) {
        expect(macOSMajorOf(other), isNull, reason: '$other');
      }
      // The switch came with macOS 15, and macOS 27 has none any more.
      expect(
        [
          for (final major in [null, 12, 14, 15, 26, 27, 28])
            hasAppleIntelligenceSwitch(major),
        ],
        [false, false, false, true, true, false, false],
      );
    });

    test('docker hides when its socket said nothing', () {
      final without = sample()..docker = null;
      expect(
        [for (final entry in without.shown(VolumeGroup.reviewFirst)) entry.id],
        ['claude-vm'],
      );
    });
  });

  group('lstat through ffi', () {
    test('agrees with the system about a real file', () async {
      final dir = Directory.systemTemp.createTempSync('volume_stat');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/a.bin')
        ..writeAsBytesSync(List.filled(5000, 7));
      final facts = lstatPath(file.path)!;
      expect(facts.size, 5000);
      expect(facts.isRegularFile, isTrue);
      expect(facts.isDirectory, isFalse);
      expect(facts.isLink, isFalse);
      expect(facts.hardLinks, 1);
      // Allocation is whole blocks, at least the data.
      expect(facts.allocatedBytes, greaterThanOrEqualTo(4096));
      expect(facts.allocatedBytes % 512, 0);
      final uid = int.parse(
        (await Process.run('/usr/bin/id', ['-u'])).stdout.toString().trim(),
      );
      expect(facts.ownerUid, uid);
      expect(currentUid(), uid);

      final linked = Link('${dir.path}/a.link')..createSync(file.path);
      final linkFacts = lstatPath(linked.path)!;
      expect(linkFacts.isLink, isTrue, reason: 'lstat never follows');
      // The other call does, and says which file a link names.
      final through = statFollowing(linked.path)!;
      expect(through.isRegularFile, isTrue);
      expect(through.isSameFileAs(facts), isTrue);
      expect(through.isSameFileAs(linkFacts), isFalse);
      expect(statFollowing(file.path)!.isSameFileAs(facts), isTrue);
      Link('${dir.path}/nowhere').createSync('${dir.path}/nothing-here');
      expect(statFollowing('${dir.path}/nowhere'), isNull);
      expect(lstatPath('${dir.path}/nowhere')!.isLink, isTrue);
      expect(lstatPath('${dir.path}/nothing-here'), isNull);
      expect(lstatPath(dir.path)!.isDirectory, isTrue);
    });

    test('the kernel says which macOS this is, as sw_vers does', () async {
      final said = (await Process.run('/usr/bin/sw_vers', [
        '-productVersion',
      ])).stdout.toString().trim();
      expect(said, matches(RegExp(r'^\d+(\.\d+)+$')));
      expect(macOSVersion(), said);
      expect(macOSMajorOf(macOSVersion()), int.parse(said.split('.').first));
    });
  });
}
