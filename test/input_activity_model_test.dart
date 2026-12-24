import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/input_activity.dart';
import 'package:cuddly_waffle/ui/day_model.dart';

AppUsage record(String app, DateTime start, Duration length) => AppUsage(
  appName: app,
  executablePath: '/Applications/$app.app',
  startTime: start,
  endTime: start.add(length),
  duration: length,
  date: start,
);

void main() {
  final day = DateTime(2026, 12, 23);
  DateTime at(int hour, int minute) => DateTime(2026, 12, 23, hour, minute);

  group('DayInput', () {
    DayInput sample() => DayInput(day, {
      'Orca': {
        120: const InputTotals(
          keyPresses: 100,
          mouseClicks: 5,
          keyboardTime: Duration(minutes: 2),
          mouseTime: Duration(seconds: 30),
        ),
        121: const InputTotals(keyPresses: 50),
      },
      'Safari': {
        121: const InputTotals(mouseClicks: 9, mouseTime: Duration(minutes: 1)),
      },
    });

    test('adds up per app and over the day', () {
      final input = sample();
      expect(input.ofApp('Orca').keyPresses, 150);
      expect(input.ofApp('Safari').mouseClicks, 9);
      expect(input.ofApp('Unknown'), InputTotals.zero);
      expect(input.total.keyPresses, 150);
      expect(input.total.mouseClicks, 14);
      expect(input.total.keyboardTime, const Duration(minutes: 2));
    });

    test('within takes the blocks a span touches', () {
      final input = sample();
      // Block 120 is 10:00 to 10:05, block 121 is 10:05 to 10:10.
      expect(input.within(at(10, 0), at(10, 5)).keyPresses, 100);
      expect(input.within(at(10, 5), at(10, 10)).keyPresses, 50);
      expect(input.within(at(10, 5), at(10, 10)).mouseClicks, 9);
      expect(input.within(at(10, 0), at(10, 10), appName: 'Safari').mouseClicks,
          9);
      expect(input.within(at(11, 0), at(12, 0)), InputTotals.zero);
    });

    test('survives the trip through JSON', () {
      final input = sample();
      final back = DayInput.fromJson(day, input.toJson());
      expect(back.looksLike(input), isTrue);
      expect(back.blocksOf('Orca')[120], input.blocksOf('Orca')[120]);
    });

    test('refuses what is not a stored day', () {
      for (final damaged in [
        null,
        'text',
        [1, 2],
        {'apps': 'no'},
        {
          'apps': {
            'Orca': {'not a number': []},
          },
        },
        {
          'apps': {
            'Orca': {
              '120': [1, 2],
            },
          },
        },
      ]) {
        expect(
          () => DayInput.fromJson(day, damaged),
          throwsFormatException,
          reason: '$damaged',
        );
      }
    });

    test('looksLike sees a change in any app', () {
      final input = sample();
      expect(input.looksLike(sample()), isTrue);
      final grown = DayInput(day, {
        'Orca': {
          120: const InputTotals(keyPresses: 100),
        },
      });
      expect(input.looksLike(grown), isFalse);
    });
  });

  group('appOpens', () {
    test('consecutive records of the same app are one turn', () {
      final records = [
        record('Orca', at(9, 0), const Duration(minutes: 10)),
        // Split on refresh or after sleep: still the same turn.
        record('Orca', at(9, 10), const Duration(minutes: 5)),
        record('Safari', at(9, 20), const Duration(minutes: 2)),
        record('Orca', at(9, 22), const Duration(minutes: 30)),
      ];
      expect(appOpens(records), {'Orca': 2, 'Safari': 1});
    });

    test('with startingIn only turns that begin inside the span count', () {
      final records = [
        record('Orca', at(9, 58), const Duration(minutes: 4)),
        record('Safari', at(10, 2), const Duration(minutes: 2)),
        record('Orca', at(10, 4), const Duration(minutes: 3)),
      ];
      final block = TimeSpan(at(10, 0), at(10, 5));
      // Orca's first turn began before the block; only Safari and the
      // second Orca turn begin inside it.
      expect(appOpens(records, startingIn: block), {'Safari': 1, 'Orca': 1});
    });

    test('empty records open nothing', () {
      expect(appOpens(const []), isEmpty);
    });
  });
}
