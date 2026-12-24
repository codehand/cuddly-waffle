import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/input_activity.dart';
import 'package:cuddly_waffle/services/input_activity_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/recorded_data.dart';

import 'support/fake_input.dart';
import 'support/storage.dart';

const FrontApp orca = (name: 'Orca', path: '/Applications/Orca.app');
const FrontApp chrome = (
  name: 'Google Chrome',
  path: '/Applications/Google Chrome.app',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final storage = StorageService.instance;
  final day = DateTime(2026, 12, 23);
  final nextDay = DateTime(2026, 12, 24);

  late DateTime now;
  late FakeInputSampler sampler;
  late InputActivityService service;

  DateTime at(int hour, int minute, [int second = 0]) =>
      DateTime(2026, 12, 23, hour, minute, second);

  /// A sampler and service whose seconds begin at [base], with Orca in
  /// front, anchored by a first collect that takes the first baseline.
  Future<(FakeInputSampler, InputActivityService)> build(DateTime base) async {
    now = base;
    final sampler = FakeInputSampler(now: () => now);
    sampler.front(base, orca.path);
    final service = InputActivityService.forTesting(
      source: sampler.take,
      now: () => now,
    );
    await service.collect(front: orca);
    return (sampler, service);
  }

  Future<void> collectAt(
    DateTime time, {
    FrontApp? front = orca,
    InputActivityService? through,
  }) async {
    now = time;
    await (through ?? service).collect(front: front);
  }

  Future<DayInput?> readDay([DateTime? which]) async =>
      (await service.readAll())[which ?? day];

  /// The day as it is written in storage, unlike readAll, which also sees
  /// what is still in memory.
  Future<DayInput?> storedDay([DateTime? which]) async {
    final stored = await storage.getData(
      InputActivityService.keyOf(which ?? day),
    );
    return stored == null ? null : DayInput.fromJson(which ?? day, stored);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await clearStorage();
    (sampler, service) = await build(at(10, 0));
  });

  group('counting', () {
    test('key presses land on the app, the day and the block', () async {
      sampler.typing(at(10, 0, 30), const Duration(seconds: 10));
      await collectAt(at(10, 0, 41));

      final input = (await readDay())!;
      expect(input.ofApp('Orca').keyPresses, 10);
      expect(input.ofApp('Orca').keyboardTime, const Duration(seconds: 10));
      expect(input.ofApp('Orca').mouseClicks, 0);
      expect(input.ofApp('Orca').mouseTime, Duration.zero);
      // Block 120 is 10:00 to 10:05.
      expect(input.blocksOf('Orca').keys, [120]);
      expect(
        input.within(at(10, 0), at(10, 5)).keyPresses,
        10,
        reason: 'the block panel reads the same figures',
      );
    });

    test('clicks, movement, dragging and scrolling are mouse use', () async {
      sampler.clicks(at(10, 0, 30), left: 2, right: 1);
      sampler.moves(at(10, 0, 32), 40);
      sampler.scrolls(at(10, 0, 34), 12);
      sampler.drags(at(10, 0, 36), 5);
      await collectAt(at(10, 0, 40));

      final totals = (await readDay())!.ofApp('Orca');
      expect(totals.mouseClicks, 3);
      // Four seconds had mouse events; the pauses of one second between
      // them count as continuous.
      expect(totals.mouseTime, const Duration(seconds: 7));
      expect(totals.keyPresses, 0, reason: 'movement is never a key');
    });

    test('keyboard and mouse time overlap instead of adding up', () async {
      sampler.typing(at(10, 0, 30), const Duration(seconds: 5));
      sampler.mousing(at(10, 0, 30), const Duration(seconds: 5));
      await collectAt(at(10, 0, 37));

      final totals = (await readDay())!.ofApp('Orca');
      expect(totals.keyboardTime, const Duration(seconds: 5));
      expect(totals.mouseTime, const Duration(seconds: 5));
    });

    test('events go to the app that was in front when they happened',
        () async {
      sampler.keys(at(10, 0, 30));
      // Chrome comes forward between two tracker polls; the tracker still
      // says Orca when the samples are collected.
      sampler.front(at(10, 0, 31), chrome.path);
      sampler.keys(at(10, 0, 32));
      await collectAt(at(10, 0, 35), front: orca);

      final input = (await readDay())!;
      expect(input.ofApp('Orca').keyPresses, 1);
      expect(input.ofApp('Google Chrome').keyPresses, 1);
    });

    test('an app name learned from the tracker beats the file name',
        () async {
      const code = (
        name: 'Code',
        path: '/Applications/Visual Studio Code.app',
      );
      // While the tracker records Code, the pair path-and-name is learned.
      sampler.front(at(10, 0, 20), code.path);
      sampler.keys(at(10, 0, 22));
      await collectAt(at(10, 0, 25), front: code);
      // Later Code is typed in between polls while the tracker is on Orca.
      sampler.front(at(10, 0, 30), orca.path);
      sampler.front(at(10, 0, 40), code.path);
      sampler.keys(at(10, 0, 42));
      await collectAt(at(10, 0, 45), front: orca);

      final input = (await readDay())!;
      expect(input.ofApp('Code').keyPresses, 2);
      expect(input.ofApp('Visual Studio Code').keyPresses, 0);
    });
  });

  group('pauses', () {
    test('a pause of three seconds counts as continuous', () async {
      sampler.keys(at(10, 0, 30));
      sampler.keys(at(10, 0, 34));
      await collectAt(at(10, 0, 40));

      expect(
        (await readDay())!.ofApp('Orca').keyboardTime,
        const Duration(seconds: 5),
      );
    });

    test('a pause of four seconds does not', () async {
      sampler.keys(at(10, 0, 30));
      sampler.keys(at(10, 0, 35));
      await collectAt(at(10, 0, 40));

      expect(
        (await readDay())!.ofApp('Orca').keyboardTime,
        const Duration(seconds: 2),
      );
    });

    test('a pause is not bridged across another app, even an idle one',
        () async {
      sampler.keys(at(10, 0, 30));
      sampler.front(at(10, 0, 31), chrome.path);
      sampler.front(at(10, 0, 33), orca.path);
      sampler.keys(at(10, 0, 34));
      await collectAt(at(10, 0, 38));

      final totals = (await readDay())!.ofApp('Orca');
      expect(totals.keyPresses, 2);
      // One second each: Chrome in front in between ends the pause, even
      // though nothing was typed or clicked there.
      expect(totals.keyboardTime, const Duration(seconds: 2));
    });

    test('a pause is not bridged across an app switch', () async {
      sampler.keys(at(10, 0, 30));
      sampler.front(at(10, 0, 31), chrome.path);
      sampler.keys(at(10, 0, 33));
      await collectAt(at(10, 0, 36), front: chrome);

      final input = (await readDay())!;
      expect(input.ofApp('Orca').keyboardTime, const Duration(seconds: 1));
      expect(
        input.ofApp('Google Chrome').keyboardTime,
        const Duration(seconds: 1),
      );
    });
  });

  group('baselines', () {
    test('a counter restart takes a new baseline, never a huge difference',
        () async {
      sampler.keys(at(10, 0, 30), 5);
      sampler.restart(at(10, 0, 32));
      sampler.keys(at(10, 0, 33), 2);
      await collectAt(at(10, 0, 36));

      final totals = (await readDay())!.ofApp('Orca');
      expect(totals.keyPresses, 7);
    });

    test('counters that never move leave real zeros, not an unknown day',
        () async {
      await collectAt(at(10, 5));
      final input = await readDay();
      expect(input, isNotNull);
      expect(input!.total.isEmpty, isTrue);
    });

    test('a broken channel leaves no data at all', () async {
      await clearStorage();
      final broken = InputActivityService.forTesting(
        source: () async => throw MissingPluginException(),
        now: () => now,
      );
      await collectAt(at(10, 0, 30), through: broken);
      expect(await broken.readAll(), isEmpty);
    });
  });

  group('while nothing is recorded', () {
    test('nothing is counted while the screen is locked', () async {
      sampler.typing(at(10, 0, 30), const Duration(seconds: 4));
      await collectAt(at(10, 0, 36), front: null);

      expect((await readDay())!.ofApp('Orca').keyPresses, 0);
    });

    test('a password typed just before unlocking is never counted',
        () async {
      // The tracker still says Orca: its next poll only comes after the
      // unlock, but the samples themselves know the screen was locked.
      sampler.lock(at(10, 0, 30));
      sampler.typing(at(10, 0, 31), const Duration(seconds: 3));
      sampler.unlock(at(10, 0, 35));
      sampler.keys(at(10, 0, 36));
      await collectAt(at(10, 0, 38));

      final totals = (await readDay())!.ofApp('Orca');
      expect(totals.keyPresses, 1);
      expect(totals.keyboardTime, const Duration(seconds: 1));
    });

    test('the lock screen process itself never gets input', () async {
      sampler.front(
        at(10, 0, 30),
        '/System/Library/CoreServices/loginwindow.app',
      );
      sampler.keys(at(10, 0, 32), 4);
      sampler.front(at(10, 0, 34), orca.path);
      await collectAt(at(10, 0, 36));

      final input = (await readDay())!;
      expect(input.ofApp('loginwindow'), InputTotals.zero);
      expect(input.total.keyPresses, 0);
    });

    test('a pause is not bridged across a lock', () async {
      sampler.keys(at(10, 0, 30));
      await collectAt(at(10, 0, 32), front: null);
      sampler.keys(at(10, 0, 33));
      await collectAt(at(10, 0, 35));

      // Only the press after the lock counts, and only its own second.
      final totals = (await readDay())!.ofApp('Orca');
      expect(totals.keyPresses, 1);
      expect(totals.keyboardTime, const Duration(seconds: 1));
    });

    test('samples older than the poll gap are dropped, not misattributed',
        () async {
      sampler.typing(at(10, 0, 30), const Duration(seconds: 5));
      // No polls for over a minute, as across a sleep.
      await collectAt(at(10, 1, 50));
      expect((await readDay())!.ofApp('Orca').keyPresses, 0);

      // The baselines moved along: what follows counts normally.
      sampler.typing(at(10, 1, 55), const Duration(seconds: 3));
      await collectAt(at(10, 2, 0));
      expect((await readDay())!.ofApp('Orca').keyPresses, 3);
    });
  });

  group('storage', () {
    test('written about once a minute, so a crash loses little', () async {
      sampler.typing(at(10, 0, 10), const Duration(seconds: 5));
      await collectAt(at(10, 0, 20));

      // Seen when reading, not yet written.
      expect((await readDay())!.ofApp('Orca').keyPresses, 5);
      expect((await storedDay())!.ofApp('Orca').keyPresses, 0);

      await collectAt(at(10, 1, 5));
      expect((await storedDay())!.ofApp('Orca').keyPresses, 5);
    });

    test('quitting writes at once', () async {
      sampler.typing(at(10, 0, 10), const Duration(seconds: 5));
      await collectAt(at(10, 0, 20));
      await service.flushBeforeQuit();
      expect((await storedDay())!.ofApp('Orca').keyPresses, 5);
    });

    test('splits at midnight into two stored days', () async {
      final (lateSampler, lateService) =
          await build(DateTime(2026, 12, 23, 23, 59));
      lateSampler.typing(
        DateTime(2026, 12, 23, 23, 59, 55),
        const Duration(seconds: 10),
      );
      now = DateTime(2026, 12, 24, 0, 0, 6);
      await lateService.collect(front: orca);

      final days = await lateService.readAll();
      expect(days[day]!.ofApp('Orca').keyPresses, 5);
      expect(days[day]!.ofApp('Orca').keyboardTime,
          const Duration(seconds: 5));
      expect(days[nextDay]!.ofApp('Orca').keyPresses, 5);
      expect(days[nextDay]!.ofApp('Orca').keyboardTime,
          const Duration(seconds: 5));

      // The finished day is written right away, never held for a minute.
      expect(
        await storage.getData(InputActivityService.keyOf(day)),
        isNotNull,
      );
    });

    test('a restart in the middle of the day goes on from what is stored',
        () async {
      sampler.typing(at(10, 0, 10), const Duration(seconds: 5));
      await collectAt(at(10, 0, 20));
      await service.flushBeforeQuit();

      final (nextSampler, nextService) = await build(at(11, 0));
      nextSampler.typing(at(11, 0, 10), const Duration(seconds: 3));
      now = at(11, 0, 20);
      await nextService.collect(front: orca);

      final input = (await nextService.readAll())[day]!;
      expect(input.ofApp('Orca').keyPresses, 8);
      expect(input.blocksOf('Orca').keys, containsAll([120, 132]));
    });

    test('a damaged stored day is a day without data, and today starts over',
        () async {
      await storage.saveData('${InputActivityService.keyPrefix}2026-12-20',
          'not a day at all');
      await storage.saveData(InputActivityService.keyOf(day), [1, 2, 3]);

      final (freshSampler, freshService) = await build(at(12, 0));
      freshSampler.typing(at(12, 0, 10), const Duration(seconds: 2));
      now = at(12, 0, 15);
      await freshService.collect(front: orca);

      final days = await freshService.readAll();
      expect(days[DateTime(2026, 12, 20)], isNull);
      expect(days[day]!.ofApp('Orca').keyPresses, 2);
    });

    test('days older than 30 days are removed', () async {
      final old = DateTime(2026, 11, 20);
      final kept = DateTime(2026, 12, 1);
      for (final seeded in [old, kept]) {
        await storage.saveData(
          InputActivityService.keyOf(seeded),
          DayInput(seeded, {
            'Orca': {0: const InputTotals(keyPresses: 1)},
          }).toJson(),
        );
      }

      await build(at(12, 0));

      expect(
        await storage.getData(InputActivityService.keyOf(old)),
        isNull,
      );
      expect(
        await storage.getData(InputActivityService.keyOf(kept)),
        isNotNull,
      );
    });

    test('a delete in the middle of a slow collect wins', () async {
      // A stored day from earlier.
      sampler.typing(at(10, 0, 10), const Duration(seconds: 5));
      await collectAt(at(10, 0, 20));
      await service.flushBeforeQuit();

      // A collect that is still waiting for its samples when the delete
      // arrives: it reads the stored day back into memory and credits more,
      // and the delete must still win.
      final gate = Completer<List<InputSample>>();
      final slow = InputActivityService.forTesting(
        source: () => gate.future,
        now: () => now,
      );
      now = at(10, 0, 30);
      final collecting = slow.collect(front: orca);
      final deleting = slow.deleteAll();
      gate.complete([
        InputSample(time: at(10, 0, 28), appPath: orca.path, keyDown: 5),
        InputSample(time: at(10, 0, 29), appPath: orca.path, keyDown: 6),
      ]);
      await collecting;
      await deleting;
      await slow.flushBeforeQuit();

      expect(await storage.getData(InputActivityService.keyOf(day)), isNull);
      expect(await slow.readAll(), isEmpty);
    });

    test('deleting all recorded data covers stored days and memory',
        () async {
      sampler.typing(at(10, 0, 10), const Duration(seconds: 5));
      await collectAt(at(10, 0, 20));
      await service.flushBeforeQuit();
      sampler.typing(at(10, 0, 30), const Duration(seconds: 3));
      await collectAt(at(10, 0, 35));

      InputActivityService.useForTesting(service);
      addTearDown(() => InputActivityService.useForTesting(null));
      await RecordedData.delete(MacOSAppTracker.forTesting());

      expect(await service.readAll(), isEmpty);
      expect(await storage.getData(InputActivityService.keyOf(day)), isNull);

      // What comes afterwards is new data, counted from a fresh start.
      sampler.typing(at(10, 0, 40), const Duration(seconds: 2));
      await collectAt(at(10, 0, 44));
      expect((await readDay())!.ofApp('Orca').keyPresses, 2);
    });
  });
}
