import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/temperature_model.dart';

/// The sensors of a Mac mini M1 as it reported them when idle: the names are
/// those of the chip, the values the kind it gives, impossible ones included.
List<SensorReading> sensorsOfM1({
  double performance = 38,
  double efficiency = 35,
}) => [
  const SensorReading('ANE MTR Temp Sensor1', 30),
  const SensorReading('GPU MTR Temp Sensor1', 30),
  const SensorReading('GPU MTR Temp Sensor4', 30),
  const SensorReading('ISP MTR Temp Sensor5', 30),
  const SensorReading('NAND CH0 temp', 40),
  const SensorReading('PMGR SOC Die Temp Sensor0', 39.4),
  const SensorReading('PMU tcal', 51.85),
  const SensorReading('PMU tdev1', 40.9),
  const SensorReading('PMU tdev4', -21.88),
  const SensorReading('PMU tdev5', -22.01),
  const SensorReading('PMU tdie1', 48.6),
  const SensorReading('PMU2 tcal', 51.85),
  const SensorReading('PMU2 tdie1', 48.1),
  const SensorReading('SOC MTR Temp Sensor0', 39.5),
  SensorReading('eACC MTR Temp Sensor0', efficiency + 1),
  SensorReading('eACC MTR Temp Sensor3', efficiency - 1),
  SensorReading('pACC MTR Temp Sensor2', performance - 2),
  SensorReading('pACC MTR Temp Sensor3', performance + 2),
  SensorReading('pACC MTR Temp Sensor4', performance),
];

TemperatureSample at(
  int hour,
  int minute, {
  double? celsius,
  HeatLevel? level,
  int day = 23,
}) => TemperatureSample(
  time: DateTime(2026, 12, day, hour, minute, 7),
  celsius: celsius,
  level: level,
);

void main() {
  final day = DateTime(2026, 12, 23);

  group('which sensors say how hot the processor is', () {
    test('the performance cores, and nothing else is mixed in', () {
      expect(processorTemperature(sensorsOfM1(performance: 38)), 38);
      // Under load they rise far above everything else on the chip.
      expect(
        processorTemperature(sensorsOfM1(performance: 70, efficiency: 44)),
        70,
      );
      // The mean of all 19 would be 32.6, with the two at -22 °C, the
      // calibration values and the sensors stuck at 30.0 in it.
      final all = sensorsOfM1();
      final meanOfAll =
          all.fold(0.0, (sum, sensor) => sum + sensor.celsius) / all.length;
      expect(processorTemperature(all), isNot(closeTo(meanOfAll, 1)));
    });

    test('impossible values are dropped, the rest of the group counts', () {
      expect(
        processorTemperature(const [
          SensorReading('pACC MTR Temp Sensor0', -21.9),
          SensorReading('pACC MTR Temp Sensor1', 0),
          SensorReading('pACC MTR Temp Sensor2', 300),
          SensorReading('pACC MTR Temp Sensor3', double.nan),
          SensorReading('pACC MTR Temp Sensor4', double.infinity),
          SensorReading('pACC MTR Temp Sensor5', double.negativeInfinity),
          SensorReading('pACC MTR Temp Sensor6', 44),
          SensorReading('pACC MTR Temp Sensor7', 46),
        ]),
        45,
      );
    });

    test('the efficiency cores when no performance core has a possible '
        'value', () {
      expect(
        processorTemperature(const [
          SensorReading('pACC MTR Temp Sensor0', -22),
          SensorReading('pACC MTR Temp Sensor1', double.nan),
          SensorReading('eACC MTR Temp Sensor0', 36),
          SensorReading('eACC MTR Temp Sensor3', 38),
          SensorReading('PMU tdie1', 80),
        ]),
        37,
      );
    });

    test('no number when only impossible values are there', () {
      expect(
        processorTemperature(const [
          SensorReading('pACC MTR Temp Sensor0', -22),
          SensorReading('eACC MTR Temp Sensor0', 1000),
          SensorReading('PMU tdie1', 48),
        ]),
        isNull,
      );
    });

    test('no number from sensors with names the app does not know', () {
      // Whatever another chip calls its sensors, and however plausible
      // their values look: nothing is guessed from them.
      expect(
        processorTemperature(const [
          SensorReading('PMU tdie1', 48.6),
          SensorReading('PMU2 tdie3', 47),
          SensorReading('SOC MTR Temp Sensor0', 39.5),
          SensorReading('Core 0 Temp', 55),
          SensorReading('CPU Proximity', 52),
          SensorReading('', 40),
        ]),
        isNull,
      );
    });

    test('no number without sensors', () {
      expect(processorTemperature(const []), isNull);
    });

    test('what is possible: above freezing, up to 125 °C', () {
      expect(isPossibleTemperature(0.1), isTrue);
      expect(isPossibleTemperature(37.2), isTrue);
      expect(isPossibleTemperature(125), isTrue);
      expect(isPossibleTemperature(0), isFalse);
      expect(isPossibleTemperature(-21.88), isFalse);
      expect(isPossibleTemperature(125.1), isFalse);
      expect(isPossibleTemperature(double.nan), isFalse);
      expect(isPossibleTemperature(double.infinity), isFalse);
    });
  });

  group('what the native side answers', () {
    test('sensors and the level of macOS', () {
      final reading = TemperatureReading.fromChannel({
        'level': 1,
        'sensors': [
          {'name': 'pACC MTR Temp Sensor2', 'celsius': 40.5},
          {'name': 'PMU tdev4', 'celsius': -21.88},
          // A whole number arrives as an int.
          {'name': 'GPU MTR Temp Sensor1', 'celsius': 30},
        ],
      });
      expect(reading.level, HeatLevel.warm);
      expect(reading.sensors, hasLength(3));
      expect(reading.sensors.last.celsius, 30.0);
      expect(processorTemperature(reading.sensors), 40.5);
    });

    test('only the level, as when the sensors gave nothing or are still '
        'being read', () {
      final reading = TemperatureReading.fromChannel({'level': 0});
      expect(reading.level, HeatLevel.normal);
      expect(reading.sensors, isEmpty);
    });

    test('an answer in another shape is an answer without sensors', () {
      for (final answer in <Map<Object?, Object?>>[
        {},
        {'sensors': 'many', 'level': 'hot'},
        {'sensors': null, 'level': null},
        {
          'sensors': [
            null,
            'pACC',
            42,
            {'name': 'pACC MTR Temp Sensor0'},
            {'celsius': 41.0},
            {'name': 7, 'celsius': 41.0},
            {'name': 'pACC MTR Temp Sensor0', 'celsius': '41'},
          ],
          'level': 9,
        },
      ]) {
        final reading = TemperatureReading.fromChannel(answer);
        expect(reading.sensors, isEmpty, reason: '$answer');
        expect(reading.level, isNull, reason: '$answer');
      }
    });

    test('thermalState has four levels, and nothing else is one', () {
      expect(HeatLevel.ofThermalState(0), HeatLevel.normal);
      expect(HeatLevel.ofThermalState(1), HeatLevel.warm);
      expect(HeatLevel.ofThermalState(2), HeatLevel.hot);
      expect(HeatLevel.ofThermalState(3), HeatLevel.veryHot);
      for (final other in [-1, 4, 1.0, '1', null]) {
        expect(HeatLevel.ofThermalState(other), isNull, reason: '$other');
      }
    });
  });

  group('a day of samples', () {
    test('is stored and read back to a tenth of a degree', () {
      final stored = TemperatureDay(day: day)
        ..samples.addAll([
          at(9, 15, celsius: 37.24, level: HeatLevel.normal),
          at(9, 16, level: HeatLevel.warm),
          at(9, 17, celsius: 70.46),
        ]);
      final json = jsonDecode(jsonEncode(stored.toJson()));
      expect(json['day'], '2026-12-23');
      expect(json['samples'][0], [
        DateTime(2026, 12, 23, 9, 15, 7).millisecondsSinceEpoch,
        372,
        0,
      ]);

      final read = TemperatureDay.fromJson(json as Map<String, dynamic>);
      expect(read.day, day);
      expect(read.samples, hasLength(3));
      expect(read.samples[0].time, DateTime(2026, 12, 23, 9, 15, 7));
      expect(read.samples[0].celsius, 37.2);
      expect(read.samples[0].level, HeatLevel.normal);
      expect(read.samples[1].celsius, isNull);
      expect(read.samples[1].level, HeatLevel.warm);
      expect(read.samples[2].celsius, 70.5);
      expect(read.samples[2].level, isNull);
    });

    test('an entry that is no sample, or says nothing, is left out, and an '
        'impossible number is never read back as a temperature', () {
      final read = TemperatureDay.fromJson({
        'day': '2026-12-23',
        'samples': [
          [1000, 400, 0],
          'noise',
          [2000],
          ['early', 400, 0],
          [3000, null, null],
          // 3000 °C and -22 °C: the level stays, the number goes.
          [4000, 30000, 1],
          [5000, -220, 2],
          [6000, 9999, null],
          // What a later version may add to the end is ignored.
          [7000, 415, 0, 'more'],
        ],
      });
      expect(
        [
          for (final sample in read.samples)
            (sample.time.millisecondsSinceEpoch, sample.celsius, sample.level),
        ],
        [
          (1000, 40.0, HeatLevel.normal),
          (4000, null, HeatLevel.warm),
          (5000, null, HeatLevel.hot),
          (7000, 41.5, HeatLevel.normal),
        ],
      );
    });

    test('a damaged day throws, for the caller to count as no data', () {
      expect(() => TemperatureDay.fromJson({}), throwsA(anything));
      expect(
        () => TemperatureDay.fromJson({'day': 'tuesday', 'samples': []}),
        throwsA(anything),
      );
      expect(
        () => TemperatureDay.fromJson({'day': '2026-12-23', 'samples': 4}),
        throwsA(anything),
      );
    });
  });

  group('the highest of today', () {
    test('is the hottest sample that was measured, the first of equals', () {
      final hottest = hottestOf([
        at(9, 15, celsius: 38),
        at(14, 20, celsius: 71.3),
        at(14, 21, celsius: 71.3),
        at(15, 0, level: HeatLevel.veryHot),
        at(15, 20, celsius: 56),
      ]);
      expect(hottest!.time, DateTime(2026, 12, 23, 14, 20, 7));
      expect(hottest.celsius, 71.3);
    });

    test('is nothing without degrees', () {
      expect(hottestOf(const []), isNull);
      expect(hottestOf([at(9, 15, level: HeatLevel.hot)]), isNull);
    });

    test('in levels: the highest macOS said, the first of equals', () {
      final highest = highestLevelOf([
        at(9, 15, level: HeatLevel.normal),
        at(11, 2, level: HeatLevel.hot),
        at(11, 3, level: HeatLevel.hot),
        at(11, 4, celsius: 99),
        at(12, 0, level: HeatLevel.warm),
      ]);
      expect(highest!.time, DateTime(2026, 12, 23, 11, 2, 7));
      expect(highestLevelOf([at(9, 15, celsius: 40)]), isNull);
    });
  });

  group('the strip', () {
    test('a step has the hottest reading of its five minutes', () {
      final cells = temperatureCells([
        at(9, 15, celsius: 38, level: HeatLevel.normal),
        at(9, 16, celsius: 52, level: HeatLevel.warm),
        at(9, 19, celsius: 41, level: HeatLevel.normal),
        at(9, 20, celsius: 40),
      ], day: day);
      expect(cells, [
        TemperatureCell(
          DateTime(2026, 12, 23, 9, 15),
          DateTime(2026, 12, 23, 9, 20),
          celsius: 52,
          level: HeatLevel.warm,
        ),
        TemperatureCell(
          DateTime(2026, 12, 23, 9, 20),
          DateTime(2026, 12, 23, 9, 25),
          celsius: 40,
        ),
      ]);
    });

    test('hours in which nothing was measured have no step', () {
      // The app was closed from 10:02 to 13:30.
      final cells = temperatureCells([
        at(9, 58, celsius: 38),
        at(10, 2, celsius: 39),
        at(13, 30, celsius: 45),
        at(13, 31, celsius: 46),
      ], day: day);
      expect(
        [for (final cell in cells) (cell.start.hour, cell.start.minute)],
        [(9, 55), (10, 0), (13, 30)],
      );
      expect(
        cells.where(
          (cell) =>
              cell.start.isAfter(DateTime(2026, 12, 23, 10, 4)) &&
              cell.start.isBefore(DateTime(2026, 12, 23, 13, 30)),
        ),
        isEmpty,
      );

      final hours = temperatureByHour(
        [
          at(9, 58, celsius: 38),
          at(10, 2, celsius: 39),
          at(13, 30, celsius: 45),
          at(13, 31, celsius: 46.4),
        ],
        day: day,
        hours: const HourRange(9, 20),
        now: DateTime(2026, 12, 23, 13, 32),
      );
      expect(
        [for (final hour in hours) (hour.hour, hour.low, hour.high)],
        [
          (9, 38.0, 38.0),
          (10, 39.0, 39.0),
          (11, null, null),
          (12, null, null),
          (13, 45.0, 46.4),
        ],
        reason: 'up to the hour of now, and the hours of the gap say nothing',
      );
      expect(hours[2].isMeasured, isFalse);
      expect(hours[4].isMeasured, isTrue);
    });

    test('midnight: a sample belongs to the day it was taken on', () {
      final samples = [
        at(23, 58, celsius: 80, day: 22),
        at(23, 59, celsius: 81, level: HeatLevel.hot, day: 22),
        at(0, 0, celsius: 60, level: HeatLevel.warm),
        at(0, 1, celsius: 50),
      ];
      final today = temperatureCells(samples, day: day);
      expect(today, hasLength(1));
      expect(today.single.start, day);
      expect(today.single.celsius, 60);
      expect(today.single.level, HeatLevel.warm);

      final yesterday = temperatureCells(samples, day: DateTime(2026, 12, 22));
      expect(yesterday, hasLength(1));
      expect(yesterday.single.start, DateTime(2026, 12, 22, 23, 55));
      expect(yesterday.single.end, day, reason: 'ends at midnight');
      expect(yesterday.single.celsius, 81);

      // The same for the hours of the screen reader.
      final hours = temperatureByHour(
        samples,
        day: day,
        hours: const HourRange(0, 20),
        now: DateTime(2026, 12, 23, 0, 2),
      );
      expect(hours, hasLength(1));
      expect(hours.single.high, 60);
    });

    test('the hours are those of the Day view, and more where the Mac was '
        'measured outside them', () {
      expect(
        temperatureHours([at(9, 15, celsius: 38)], day: day),
        HourRange.standard,
      );
      expect(
        temperatureHours(
          [at(9, 15, celsius: 38)],
          day: day,
          base: const HourRange(6, 22),
        ),
        const HourRange(6, 22),
      );
      // At night, when nobody works and the Mac still gets hot.
      expect(
        temperatureHours([
          at(2, 10, celsius: 71),
          at(23, 59, level: HeatLevel.warm),
        ], day: day),
        const HourRange(2, 24),
      );
      expect(
        temperatureHours([at(2, 10, celsius: 71, day: 22)], day: day),
        HourRange.standard,
        reason: 'another day does not count',
      );
    });

    test('a step without degrees has the level of macOS', () {
      final cells = temperatureCells([
        at(9, 15, level: HeatLevel.normal),
        at(9, 17, level: HeatLevel.hot),
        at(9, 18, level: HeatLevel.warm),
      ], day: day);
      expect(cells.single.celsius, isNull);
      expect(cells.single.level, HeatLevel.hot);
    });

    test('its colours run over one scale for every Mac', () {
      expect(shareOfDegrees(coolestOnStrip), 0);
      expect(shareOfDegrees(hottestOnStrip), 1);
      expect(shareOfDegrees(65), 0.5);
      expect(shareOfDegrees(12), 0, reason: 'below the scale');
      expect(shareOfDegrees(118), 1, reason: 'above the scale');
      // The levels of macOS: four even steps, the lowest above the pale end.
      expect(
        [for (final level in HeatLevel.values) shareOfLevel(level)],
        [0.25, 0.5, 0.75, 1],
      );
    });
  });
}
